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
# kant kiest, gooit het nieuwe werk van de andere kant weg zonder alarm.
#
# "Staat in een merge-base" is alleen op zichzelf genoeg wanneer alle merge-bases
# dezelfde versie van het bestand hebben. Hebben ze verschillende versies, dan kan
# de weggelaten kant bewust van de nieuwere naar de oudere zijn teruggegaan: main
# draait een gemergde PR terug met `git revert`, en de gestapelde branch haalt main
# binnen met `--ours`. Dat terugdraaien is een wijziging die git gewoon meemergt.
# In dat geval vraagt de controle git zelf wat de merge oplevert
# (`git merge-tree --write-tree`) en eist dat het resultaat daaraan gelijk is. Een
# conflict in het bestand telt als ongelijk. Kent de git-versie dat commando niet
# (ouder dan 2.38), dan stopt de controle met exit 2 in plaats van groen te geven.
#
# Vergeleken met de controle tegen één merge-base is deze regel op twee punten
# ruimer: de gestapelde PR hierboven, en twee ouders met dezelfde versie. Hij is op
# één punt strenger: een merge die de enige wijziging van de andere kant weglaat.
#
# De controle heeft de volledige geschiedenis nodig. Vindt git voor een merge geen
# merge-base in een ondiepe clone, of faalt git, dan stopt hij met exit 2.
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

# Staat deze versie van het bestand in een merge-base?
base_blobs=()
staat_in_base() {
  local x
  for x in ${base_blobs[@]+"${base_blobs[@]}"}; do
    [ "$x" != "$1" ] || return 0
  done
  return 1
}

# De tree die git zelf van de twee ouders maakt, één keer per merge berekend. Exit 1
# van merge-tree betekent conflicten; de tree staat dan nog steeds op de eerste regel
# en een bestand met een conflict heeft er markers in. Elke andere fout, of een eerste
# regel die geen object-id is, stopt de controle: liever geen uitslag dan een groene.
AUTO_TREE=""
automerge_tree() {
  local out rc
  [ -z "$AUTO_TREE" ] || return 0
  if out="$(git merge-tree --write-tree "$P1" "$P2" 2>/dev/null)"; then rc=0; else rc=$?; fi
  AUTO_TREE="${out%%$'\n'*}"
  if [ "$rc" -gt 1 ] || ! printf '%s' "$AUTO_TREE" | grep -Eq '^[0-9a-f]{40,64}$'; then
    echo "git merge-tree --write-tree faalde voor merge $MERGE (exit $rc)." >&2
    echo "De controle heeft git 2.38 of nieuwer nodig; zonder dit antwoord is er geen uitslag." >&2
    exit 2
  fi
}

# Bracht de weggelaten ouder niets nieuws?
# - Hij heeft het bestand niet: die kant verwijderde de authority, en de merge die
#   hem laat staan is juist wat de verwijderingscontrole hieronder eist.
# - Zijn versie staat in geen merge-base: hij bracht iets nieuws.
# - Zijn versie staat in een merge-base en alle merge-bases hebben dezelfde versie:
#   hij raakte het bestand niet aan.
# - Zijn versie staat in een merge-base maar de merge-bases verschillen: dan kan hij
#   bewust zijn teruggegaan naar de oudere. Alleen gits eigen merge beslist dat.
niets_nieuws() {
  [ "$1" != "-" ] || return 0
  staat_in_base "$1" || return 1
  [ "$bases_verschillen" = true ] || return 0
  automerge_tree
  [ "$(blob "$AUTO_TREE" "$f")" = "$b_now" ]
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
  # Exit 1 betekent: geen merge-base. In een ondiepe clone is dat afgekapte
  # geschiedenis en geen antwoord; in een volledige clone zijn het twee
  # geschiedenissen zonder gemeenschappelijke voorouder.
  if mb_out="$(git merge-base --all "$P1" "$P2")"; then mb_rc=0; else mb_rc=$?; fi
  if [ "$mb_rc" -gt 1 ]; then
    echo "git merge-base faalde voor merge $MERGE (exit $mb_rc); geen uitslag." >&2
    exit 2
  fi
  if [ -z "$mb_out" ] && [ "$(git rev-parse --is-shallow-repository)" = "true" ]; then
    echo "geen merge-base voor merge $MERGE in een ondiepe clone." >&2
    echo "Haal de volledige geschiedenis op (git fetch --unshallow) en draai opnieuw." >&2
    exit 2
  fi
  BASES=()
  while IFS= read -r b; do
    [ -n "$b" ] && BASES+=("$b")
  done <<<"$mb_out"
  AUTO_TREE=""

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
    bases_verschillen=false
    for b in ${BASES[@]+"${BASES[@]}"}; do
      bb="$(blob "$b" "$f")"
      [ "${#base_blobs[@]}" -eq 0 ] || [ "$bb" = "${base_blobs[0]}" ] || bases_verschillen=true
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

    # Twee geschiedenissen zonder gemeenschappelijke voorouder: er is geen gedeelde
    # versie om tegen te mergen. Zelfde behandeling als een bestand dat beide kanten
    # los van elkaar toevoegden, met een eigen tekst zodat het in een log opvalt.
    if [ "${#BASES[@]}" -eq 0 ]; then
      skip "$f (geen gemeenschappelijke voorouder)"
      continue
    fi

    # Stond het bestand in geen enkele merge-base, dan is er geen gedeelde versie
    # om tegen te mergen: het bestaat maar aan één kant, of beide kanten voegden
    # het los van elkaar toe.
    if [ "$in_base" = false ]; then
      skip "$f (stond in geen merge-base)"
      continue
    fi

    # Beide ouders gelijk: er valt niets te kiezen en er kan niets wegvallen.
    if [ "$b_p1" = "$b_p2" ]; then
      skip "$f (beide kanten hebben dezelfde versie)"
      continue
    fi

    # Het resultaat is één ouder in zijn geheel. Dat is alleen goed wanneer de
    # weggelaten ouder niets nieuws bracht.
    if [ "$b_now" = "$b_p1" ]; then
      gekozen="$P1"; weg="$P2"; b_weg="$b_p2"
    elif [ "$b_now" = "$b_p2" ]; then
      gekozen="$P2"; weg="$P1"; b_weg="$b_p1"
    else
      gekozen=""
    fi
    if [ -n "$gekozen" ]; then
      if niets_nieuws "$b_weg"; then
        if [ "$b_weg" = "-" ]; then
          skip "$f (de andere kant verwijderde hem, de merge laat hem staan)"
        else
          skip "$f (maar één kant wijzigde hem)"
        fi
      else
        fail "$f is byte-identiek aan $(git rev-parse --short "$gekozen"), terwijl $(git rev-parse --short "$weg") hem ook wijzigde"
      fi
    # Het resultaat is aan geen van beide ouders gelijk. Dat is geen vingerafdruk van
    # kiezen; de tekst zegt alleen of het een tweezijdige merge was. Bewust niet
    # gecontroleerd: een resultaat dat van beide afwijkt en toch een kant mist.
    elif [ "$b_p1" = "-" ] || [ "$b_p2" = "-" ] || staat_in_base "$b_p1" || staat_in_base "$b_p2"; then
      skip "$f (eigen versie in de merge, maar één kant wijzigde hem)"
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
ook wijzigde: zijn versie staat in geen enkele merge-base, of de merge-bases
verschillen en gits eigen merge levert iets anders op. Dat is de vingerafdruk
van `git checkout --ours/--theirs` op bestandsniveau: het hele bestand van één
kant, en de andere kant stil weg.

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
