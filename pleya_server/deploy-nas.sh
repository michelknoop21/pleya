#!/usr/bin/env sh
# Deploy de Pleya Server-fundering (PS-0) naar de Synology NAS.
#
# Eenmalig vooraf, zie README.md: /volume1/docker/pleya-server/.env met een
# POSTGRES_PASSWORD uit `openssl rand -hex 32`, en de drie schrijfbare mappen.
#
# De NAS bouwt de image zelf. Dat is geen omweg maar de kortste route: hij is
# amd64 en de ontwikkelmachine niet, en emuleren duurt langer dan bouwen.
set -e
cd "$(dirname "$0")"

# PLEYA_INSTANCE=test deployt naar een volledig geïsoleerde tweede instance
# (eigen map, compose-project, containers, netwerk, poort, database, .env en
# signing key). Productie is de standaard en verandert niet. Zie README.md.
INSTANCE=${PLEYA_INSTANCE:-prod}
SSH_HOST=synology
DEPLOY_ROOT=${PLEYA_DEPLOY_ROOT-/volume1/docker}
case "$DEPLOY_ROOT" in
  /volume1/docker|/volume1/pleya-private) ;;
  *) echo "✗ onbekende PLEYA_DEPLOY_ROOT (alleen /volume1/docker of /volume1/pleya-private)" >&2; exit 1 ;;
esac
case "$INSTANCE" in
  prod) REMOTE_DIR=$DEPLOY_ROOT/pleya-server ;;
  test) REMOTE_DIR=$DEPLOY_ROOT/pleya-server-test ;;
  *) echo "✗ onbekende PLEYA_INSTANCE '$INSTANCE' (prod of test)" >&2; exit 1 ;;
esac

if [ "$INSTANCE" = test ]; then
  # Een testinstance die per ongeluk productiewaarden erft zou naast productie
  # dezelfde containernaam, poort of netwerk claimen. Weiger dat vooraf.
  if ! ssh "$SSH_HOST" "grep -q '^PLEYA_SERVER_CONTAINER=pleya-server-test$' $REMOTE_DIR/.env \
    && grep -q '^PLEYA_SERVER_DB_CONTAINER=pleya-server-test-db$' $REMOTE_DIR/.env \
    && grep -q '^PLEYA_SERVER_NETWORK=pleya-server-test_default$' $REMOTE_DIR/.env \
    && ! grep -q '^PLEYA_SERVER_HOST_PORT=8832$' $REMOTE_DIR/.env" 2>/dev/null; then
    echo "✗ $REMOTE_DIR/.env mist de geïsoleerde namen (container, db-container, netwerk, andere poort) — zie README.md" >&2
    exit 1
  fi
fi

if ! ssh "$SSH_HOST" "grep -q '^POSTGRES_PASSWORD=.\{16,\}' $REMOTE_DIR/.env" 2>/dev/null; then
  echo "✗ $REMOTE_DIR/.env mist een POSTGRES_PASSWORD — zie README.md" >&2
  exit 1
fi

# De upgrade-guard (S25.4) maakt vóór elke migratie een back-up en start niet
# als dat mislukt. Zonder back-upmap op de NAS zou de eerste deploy met een
# migratie dus een server opleveren die niet opkomt; dat hoort hier te stoppen
# en niet pas bij readyz.
BACKUP_HOST=$(ssh "$SSH_HOST" "grep -E '^PLEYA_SERVER_BACKUP_HOST=' $REMOTE_DIR/.env | tail -n 1 | cut -d= -f2-" 2>/dev/null)
BACKUP_HOST=${BACKUP_HOST:-./data/backups}
if ! ssh "$SSH_HOST" "cd $REMOTE_DIR && test -d '$BACKUP_HOST'" 2>/dev/null; then
  echo "✗ de back-upmap $BACKUP_HOST bestaat niet op de NAS — zie docs/pleya-server-operator-backup.md" >&2
  exit 1
fi

echo "→ Pleya Web bouwen"
# De frontend wordt hier gebouwd en gaat als bundel mee in de tar. De NAS bouwt
# wel de Go-binary zelf, want hij is amd64 en de ontwikkelmachine meestal niet;
# de webbundel is architectuurloos, dus daar zou een Bun-toolchain op een
# Celeron niets aan toevoegen behalve tijd. Zonder deze stap faalt de
# containerbuild luid op de ontbrekende bundel, en dat is opzet.
../pleya_web/scripts/build-into-server.sh

echo "→ bronnen versturen naar $SSH_HOST:$REMOTE_DIR"
COPYFILE_DISABLE=1 tar czf - Dockerfile compose.yaml compose.test.yaml compose.hwaccel.yaml .dockerignore go.mod go.sum cmd internal \
  | ssh "$SSH_HOST" "set -e
    mkdir -p $REMOTE_DIR
    incoming=\$(mktemp -d $REMOTE_DIR/.deploy-sources.XXXXXX)
    trap 'if [ ! -d \"\$incoming/previous-dist\" ]; then rm -rf \"\$incoming\"; fi' EXIT
    cat > \"\$incoming/sources.tar.gz\"
    tar tzf \"\$incoming/sources.tar.gz\" > /dev/null
    tar tzf \"\$incoming/sources.tar.gz\" | grep -qx 'internal/web/dist/index.html'
    # Tar verwijdert geen oude chunks; bewaar de vorige bundel tot extractie slaagt.
    if [ -d $REMOTE_DIR/internal/web/dist ]; then
      mv $REMOTE_DIR/internal/web/dist \"\$incoming/previous-dist\"
    fi
    if tar xzf \"\$incoming/sources.tar.gz\" -C $REMOTE_DIR; then
      rm -rf \"\$incoming/previous-dist\"
      exit 0
    fi
    rm -rf $REMOTE_DIR/internal/web/dist
    if [ -d \"\$incoming/previous-dist\" ]; then
      mv \"\$incoming/previous-dist\" $REMOTE_DIR/internal/web/dist
    fi
    exit 1"

COMPOSE_FILES="-f compose.yaml"
[ "$INSTANCE" = test ] && COMPOSE_FILES="-f compose.yaml -f compose.test.yaml"
# Het render-device gaat alleen mee als de NAS er een heeft (S18.7). Of de server
# het ook kan gebruiken, zegt hij zelf na het opstarten; zie verderop.
RENDER_DEVICE=
if ssh "$SSH_HOST" "test -e /dev/dri/renderD128"; then
  COMPOSE_FILES="$COMPOSE_FILES -f compose.hwaccel.yaml"
  RENDER_DEVICE=1
  echo "→ /dev/dri/renderD128 gevonden: het device gaat mee naar de container"
else
  echo "→ geen /dev/dri/renderD128 op de NAS"
fi

echo "→ containers bouwen en starten"
ssh "$SSH_HOST" "export PATH=\$PATH:/usr/local/bin; cd $REMOTE_DIR && docker compose $COMPOSE_FILES up -d --build --remove-orphans"

echo "→ wachten tot de server gereed is"
ssh "$SSH_HOST" "export PATH=\$PATH:/usr/local/bin; \
  port=\$(grep -E '^PLEYA_SERVER_HOST_PORT=' $REMOTE_DIR/.env | tail -n 1 | cut -d= -f2-); \
  port=\${port:-8832}; \
  for i in \$(seq 1 30); do \
    if curl -fsS -m 5 http://127.0.0.1:\$port/readyz >/dev/null 2>&1; then \
      echo \"  readyz groen op poort \$port\"; exit 0; \
    fi; \
    sleep 2; \
  done; \
  echo '  readyz werd niet groen' >&2; \
  docker compose -f $REMOTE_DIR/compose.yaml logs --tail 40 >&2; \
  exit 1"

echo "→ hardwareversnelling controleren"
# De server doet bij elke start een echte proefcodering en logt de uitkomst vóór
# hij gaat luisteren. Dat het device bestaat zegt dus niets, deze regel wel. Alleen
# lezen en niet fataal: omzetten werkt ook in software, alleen trager.
TRANSCODE_LOG=$(ssh "$SSH_HOST" "export PATH=\$PATH:/usr/local/bin; cd $REMOTE_DIR && \
  docker compose $COMPOSE_FILES logs --no-color pleya-server 2>/dev/null \
    | grep -E '\"msg\":\"omzetten (met hardwareversnelling|in software|staat uit)' | tail -n 1" 2>/dev/null) || TRANSCODE_LOG=
REASON=$(printf '%s\n' "$TRANSCODE_LOG" | sed -n 's/.*"reason":"\(.*\)"}.*/\1/p')
case "$TRANSCODE_LOG" in
  *'"msg":"omzetten met hardwareversnelling"'*)
    echo "  de server zet om met hardwareversnelling (proefcodering geslaagd)" ;;
  *'"msg":"omzetten in software"'*)
    if [ -n "$RENDER_DEVICE" ]; then
      echo "  ! de server zet om in SOFTWARE, terwijl de NAS een render-device heeft: ${REASON:-geen reden in het log}" >&2
    else
      echo "  de server zet om in software: ${REASON:-geen reden in het log}"
    fi ;;
  *'"msg":"omzetten staat uit'*)
    echo "  ! omzetten staat uit${REASON:+: $REASON}" >&2 ;;
  *)
    echo "  ! onbekend of de server hardwareversnelling gebruikt: zijn log zegt er niets over. Kijk in Beheer." >&2 ;;
esac

if [ "$INSTANCE" = test ]; then
  echo "→ klaar (testinstance). Geen tunnel en niet op productie; bereikbaar op de poort uit $REMOTE_DIR/.env."
  exit 0
fi

echo "→ tunnelkoppeling controleren"
# Alleen lezen. web.pleya.app loopt via pleya-tunnel uit de relay-stack, die
# pleya-server_default als extern netwerk aanhangt. Hangt hij er niet aan, dan
# geeft web.pleya.app 502 terwijl readyz hierboven groen is. Herstellen gaat in
# de relay-stack (README.md, bij `docker compose down`), niet met `docker network connect`.
# Niet fataal: de deploy is hierboven al groen, dus een haperende ssh mag het
# script onder `set -e` niet alsnog laten falen.
if ! ssh "$SSH_HOST" "export PATH=\$PATH:/usr/local/bin; \
  if docker network inspect -f '{{range .Containers}}{{println .Name}}{{end}}' pleya-server_default 2>/dev/null \
    | grep -qx pleya-tunnel; then \
    echo '  pleya-tunnel hangt aan pleya-server_default'; \
  else \
    echo '  ! pleya-tunnel hangt niet aan pleya-server_default; web.pleya.app geeft 502, zie README.md' >&2; \
  fi"; then
  echo "  ! tunnelkoppeling niet te controleren (ssh faalde); de deploy zelf is gelukt" >&2
fi

echo "→ klaar. Alleen bereikbaar op 127.0.0.1 van de NAS zelf, en dat is opzet."
