#!/usr/bin/env bash
# Bewaakt dat een merge een authority-bestand niet stil terugzet naar één kant.
#
# `git checkout --ours <bestand>` en `--theirs` nemen het HELE bestand, niet de
# conflicterende hunk. Bij een bestand waar beide takken aan hebben gewerkt wist dat
# de andere kant volledig uit, zonder dat git, de tests of de CI iets melden. Dat is
# op 4 september 2026 gebeurd met CLAUDE.md (128 regels weg, waaronder de stand dat
# PS-9 gesloten is) en met docs/RELEASES.md (14 releasenote-regels weg).
#
# De controle: voor elke merge in BASE..HEAD en elk authority-bestand dat in de
# mergecommit byte-identiek is aan één ouder en afwijkt van de andere, moet de
# versie van die andere, weggelaten ouder al in een merge-base van de twee ouders
# staan. Staat hij daar niet, dan bracht die kant iets nieuws en is dat weg: er is
# niet gemergd maar gekozen.
#
# De regel kijkt naar ALLE merge-bases (`git merge-base --all`). Bij een kruisende
# geschiedenis zijn het er meer dan één, bijvoorbeeld bij een gestapelde PR: branch
# B bouwt op branch A, A gaat naar main, daarna wordt main in B gemergd. Dan is het
# bestand op main gelijk aan de merge-base die A afsloot en bracht main niets nieuws,
# terwijl het tegenover de andere merge-base lijkt alsof beide kanten wijzigden.
#
# De regel vraagt bewust naar de WEGGELATEN ouder, niet naar "een van de ouders is
# gelijk aan een merge-base". Die ruimere regel laat een verlies door: een kant die
# het bestand terugzet naar een oude merge-base-versie, en een merge die daarna die
# kant kiest, gooit het nieuwe werk van de andere kant weg zonder alarm. Een versie
# die al in een merge-base staat is een voorouder van beide kanten; de gekozen kant
# heeft hem dus al in zijn geschiedenis en is ervan afgeweken in een eerdere stap,
# die deze poort zelf beoordeelde als het een merge was.
#
# Dit is geen stijlregel maar een feitencontrole, en hij geneest vanzelf: zodra de
# merge alsnog goed is opgelost, is het bestand van beide ouders verschillend.
#
# WAT DEZE CONTROLE BEWUST NIET DOET, en niet moet gaan doen: hij bewijst de
# vingerafdruk, niet de intentie. Wie `--ours` draait en daarna één regel met de
# hand wijzigt, komt er ongezien langs, want dan is het bestand niet meer
# byte-identiek aan die ouder. Dat is geen gat om met heuristiek te dichten.
# Een drempel op "hoeveel lijkt het op die ouder" levert vals alarm bij een merge
# die legitiem grotendeels één kant volgt, en vals vertrouwen zodra iemand de
# drempel leert kennen. De fout die werkelijk is opgetreden is exact deze, en
# daar is dit een scherpe en onderhoudbare poort voor. Laat hem zo.
#
# Wil je een kant écht in zijn geheel overnemen, zet het bestand dan in ALLOW
# hieronder met de reden erbij. Dat is een bewuste, zichtbare uitzondering.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

# Bestanden die projectwaarheid dragen: wie ze terugdraait, stuurt elke volgende
# sessie verkeerd. Aanvullen wanneer er een bijkomt.
FILES=(
  "CLAUDE.md"
  "AGENTS.md"
  "docs/ROADMAP.md"
  "docs/RELEASES.md"
  "docs/DECISIONS.md"
  "docs/CHANGELOG.md"
  "STATUS.md"
  "docs/PLEYA-SERVER-MASTERLIST.md"
)

# Bewuste uitzonderingen, als "pad # reden".
ALLOW=()

# Uitzonderingen voor één historische merge, als "<volledige merge-sha> <pad> # reden".
# Eén soort, geen andere: een merge die al fout was en waarvan het verlies later is
# hersteld. Vals alarm bij een gestapelde PR hoort hier niet meer: de controle kijkt
# naar alle merge-bases en keurt die merges zelf goed.
# De volledige sha zorgt dat een nieuwe merge met hetzelfde bestand nooit meelift.
ALLOW_MERGES=(
  "4e78b16003cf1e10e33c43dc6e76d442766be5a0 CLAUDE.md # --ours, driewegmerge hersteld in b020d648"
  "4e78b16003cf1e10e33c43dc6e76d442766be5a0 docs/RELEASES.md # --ours, opnieuw gegenereerd in b020d648"
  "0b9699ec0c6e174a9f03fe52ad633149d61addf8 docs/RELEASES.md # gegenereerd blok, daarna opnieuw gegenereerd met gen_release_notes.sh"
  "0b9699ec0c6e174a9f03fe52ad633149d61addf8 docs/CHANGELOG.md # entries uit d4af0122 hersteld in 778315dc"
  "0b9699ec0c6e174a9f03fe52ad633149d61addf8 STATUS.md # secties uit d4af0122 hersteld in 778315dc"
)

PASS=0
FAIL=0
pass() { printf '  PASS  %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL  %s\n' "$1"; FAIL=$((FAIL + 1)); }
skip() { printf '  ....  %s\n' "$1"; }

RANGE_BASE="${1:-}"
if [ -z "$RANGE_BASE" ]; then
  if git rev-parse --verify --quiet refs/remotes/origin/main >/dev/null; then
    RANGE_BASE="$(git merge-base HEAD refs/remotes/origin/main)"
  else
    echo "geen base opgegeven en origin/main ontbreekt; gebruik: $0 <base>" >&2
    exit 2
  fi
fi
if ! git rev-parse --verify --quiet "$RANGE_BASE^{commit}" >/dev/null; then
  echo "ongeldige authority-base: $RANGE_BASE" >&2
  exit 2
fi

# `git rev-parse <rev>:<pad>` echoot bij een onbekend pad zijn eigen argument naar
# stdout en faalt daarna met 128. In een commandosubstitutie levert `|| echo "-"`
# dan "<rev>:<pad>" plus "-" in plaats van alleen "-", en dat is voor deze controle
# geen herkenbare "bestaat niet": een bestand dat maar aan één kant bestaat viel
# daardoor niet in de skip maar in de vergelijking, en werd als FAIL gemeld.
# `--verify --quiet` zwijgt en faalt wel meteen.
blob() { git rev-parse --verify --quiet "$1:$2" || echo "-"; }

# Bracht een ouder niets nieuws? Dat is zo wanneer zijn versie van het bestand al in
# een merge-base staat, of wanneer hij het bestand niet heeft. Het tweede geval is een
# kant die de authority verwijderde: de merge die hem laat staan is juist wat de
# verwijderingscontrole hieronder eist.
base_blobs=()
niets_nieuws() {
  local x
  [ "$1" != "-" ] || return 0
  for x in ${base_blobs[@]+"${base_blobs[@]}"}; do
    [ "$x" != "$1" ] || return 0
  done
  return 1
}

MERGES=0
while IFS= read -r MERGE; do
  [ -n "$MERGE" ] || continue
  MERGES=$((MERGES + 1))
  P1="$(git rev-parse "$MERGE^1")"
  P2="$(git rev-parse "$MERGE^2" 2>/dev/null || true)"
  if [ -z "$P2" ]; then
    skip "$(git rev-parse --short "$MERGE") heeft minder dan twee ouders"
    continue
  fi
  # Alle merge-bases: bij een kruisende geschiedenis zijn het er meer dan één.
  BASES=()
  while IFS= read -r b; do
    [ -n "$b" ] && BASES+=("$b")
  done < <(git merge-base --all "$P1" "$P2" || true)

  echo "==> merge $(git rev-parse --short "$MERGE") ($(git rev-parse --short "$P1") + $(git rev-parse --short "$P2"))"

  for f in "${FILES[@]}"; do
    allowed_file=false
    for allowed in ${ALLOW[@]+"${ALLOW[@]}"}; do
      if [ "${allowed%% *}" = "$f" ]; then
        skip "$f (uitzondering: ${allowed#*# })"
        allowed_file=true
        break
      fi
    done
    for allowed in ${ALLOW_MERGES[@]+"${ALLOW_MERGES[@]}"}; do
      [ "$allowed_file" = false ] || break
      entry="${allowed%% # *}"
      if [ "$entry" = "$MERGE $f" ]; then
        skip "$f (uitzondering voor deze merge: ${allowed#*# })"
        allowed_file=true
      fi
    done
    [ "$allowed_file" = false ] || continue

    # De versies van dit bestand in de merge-bases. Ontbreekt het bestand in een
    # merge-base, dan telt "-" mee als versie.
    base_blobs=()
    in_base=false
    for b in ${BASES[@]+"${BASES[@]}"}; do
      bb="$(blob "$b" "$f")"
      base_blobs+=("$bb")
      [ "$bb" = "-" ] || in_base=true
    done
    b_p1="$(blob "$P1" "$f")"
    b_p2="$(blob "$P2" "$f")"
    b_now="$(blob "$MERGE" "$f")"

    # Een authority die bij deze geschiedenis hoorde mag niet stil uit het
    # merge-resultaat verdwijnen, ook niet wanneer één ouder hem al verwijderde.
    # Dat geldt zodra hij in minstens één merge-base stond.
    if [ "$in_base" = true ] && [ "$b_now" = "-" ]; then
      fail "$f is verwijderd, maar bestond in de merge-base"
      continue
    fi

    # Stond het bestand in geen enkele merge-base, dan is er geen gedeelde versie
    # om tegen te mergen: het bestaat maar aan één kant, of beide kanten voegden
    # het los van elkaar toe.
    if [ "$in_base" = false ]; then
      skip "$f (maar één kant wijzigde hem)"
      continue
    fi

    # Beide ouders gelijk: er valt niets te kiezen en er kan niets wegvallen.
    if [ "$b_p1" = "$b_p2" ]; then
      skip "$f (beide kanten hebben dezelfde versie)"
      continue
    fi

    # Het resultaat is één ouder in zijn geheel. Dat is alleen goed wanneer de
    # weggelaten ouder niets nieuws bracht: zijn versie staat al in een merge-base.
    if [ "$b_now" = "$b_p1" ]; then
      if niets_nieuws "$b_p2"; then
        skip "$f (maar één kant wijzigde hem)"
      else
        fail "$f is byte-identiek aan $(git rev-parse --short "$P1"), terwijl $(git rev-parse --short "$P2") hem ook wijzigde"
      fi
    elif [ "$b_now" = "$b_p2" ]; then
      if niets_nieuws "$b_p1"; then
        skip "$f (maar één kant wijzigde hem)"
      else
        fail "$f is byte-identiek aan $(git rev-parse --short "$P2"), terwijl $(git rev-parse --short "$P1") hem ook wijzigde"
      fi
    elif niets_nieuws "$b_p1" || niets_nieuws "$b_p2"; then
      skip "$f (maar één kant wijzigde hem)"
    else
      pass "$f draagt beide kanten"
    fi
  done
done < <(git rev-list --reverse --merges "$RANGE_BASE..HEAD")

if [ "$MERGES" -eq 0 ]; then
  echo "geen merges in $(git rev-parse --short "$RANGE_BASE")..HEAD; niets te controleren"
  exit 0
fi

echo
if [ "$FAIL" -gt 0 ]; then
  cat >&2 <<'EOF'
Een authority-bestand is gelijk aan één merge-ouder terwijl de andere ouder het
ook wijzigde (zijn versie staat in geen enkele merge-base). Dat is de vingerafdruk van `git checkout --ours/--theirs` op
bestandsniveau: het hele bestand van één kant, en de andere kant stil weg.

Los het op als echte driewegmerge:

  git show <merge-base>:<bestand> > /tmp/base   # bij meer merge-bases: git merge-base --all
  git show <ouder-1>:<bestand>    > /tmp/a
  git show <ouder-2>:<bestand>    > /tmp/b
  cp /tmp/a <bestand> && git merge-file <bestand> /tmp/base /tmp/b

Daarna staan alleen de werkelijke conflicten met markers in het bestand; die
los je met de hand op. Gegenereerde bestanden niet met de hand mergen maar
opnieuw laten genereren.

Wil je één kant écht in zijn geheel, zet het bestand dan in ALLOW in dit script
met de reden erbij.
EOF
  echo "$PASS pass, $FAIL fail"
  exit 1
fi
echo "$PASS pass, 0 fail"
