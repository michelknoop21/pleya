#!/usr/bin/env bash
# Negatieve controle op scripts/check_authority_merge.sh.
#
# De poort meldde op 4 september een merge fout af: docs/PLEYA-SERVER-MASTERLIST.md
# bestaat alleen op de integratiebranch, en een bestand dat maar aan één kant bestaat
# hoort in de skip te vallen. Het viel in de vergelijking, want de blob-helper gaf bij
# een onbekend pad niet "-" terug maar het argument zelf. Deze test bouwt precies dat
# geval na in een wegwerp-repo en eist dat de poort groen blijft. Hij eist daarnaast
# dat de poort de echte fout wél nog vindt, anders is groen niets waard.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GATE="$ROOT/scripts/check_authority_merge.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

FAILED=0
check() {
  if [ "$2" = "$3" ]; then printf '  PASS  %s\n' "$1"
  else printf '  FAIL  %s (verwacht %s, kreeg %s)\n' "$1" "$3" "$2"; FAILED=1; fi
}

setup() {
  rm -rf "$TMP/repo"; mkdir -p "$TMP/repo"; cd "$TMP/repo"
  git init -q -b main
  git config user.email t@t; git config user.name t
  mkdir -p scripts docs
  cp "$GATE" scripts/check_authority_merge.sh
  printf 'basis\n' > CLAUDE.md
  git add -A && git commit -qm base
  BASE_COMMIT="$(git rev-parse HEAD)"

  git checkout -q -b zijtak
  printf 'basis\nbranch\n' > CLAUDE.md
  printf 'alleen op de branch\n' > docs/PLEYA-SERVER-MASTERLIST.md
  git add -A && git commit -qm branch

  git checkout -q main
  printf 'basis\nmain\n' > CLAUDE.md
  git add -A && git commit -qm main
}

# Geval 1: een authority-bestand dat maar aan één kant bestaat, en een bestand dat
# beide kanten draagt. De poort hoort groen te zijn.
setup
git merge -q zijtak --no-commit 2>/dev/null || true
printf 'basis\nmain\nbranch\n' > CLAUDE.md
git add -A && git commit -qm merge
set +e; out="$(scripts/check_authority_merge.sh "$BASE_COMMIT" 2>&1)"; rc=$?; set -e
check "eenzijdig bestand valt in de skip" "$rc" "0"
check "en wordt als skip gemeld" "$(printf '%s' "$out" | grep -c 'MASTERLIST.md (stond in geen merge-base)')" "1"

# Geval 2: de fout die de poort moet vangen. CLAUDE.md komt in zijn geheel van één
# ouder, precies de vingerafdruk van `git checkout --ours`.
setup
git merge -q zijtak --no-commit 2>/dev/null || true
git checkout --theirs CLAUDE.md 2>/dev/null || git show zijtak:CLAUDE.md > CLAUDE.md
git add -A && git commit -qm merge
set +e; out="$(scripts/check_authority_merge.sh "$BASE_COMMIT" 2>&1)"; rc=$?; set -e
check "een --ours-merge wordt nog steeds gevangen" "$rc" "1"
check "en noemt het bestand" "$(printf '%s' "$out" | grep -c 'FAIL  CLAUDE.md')" "1"

# Geval 3: een authority-bestand bestond in de merge-base, maar de merge wist
# het. Dat is verlies van authority en hoort nooit als "bestaat niet" te worden
# overgeslagen.
setup
git merge -q zijtak --no-commit 2>/dev/null || true
git rm -q CLAUDE.md
git commit -qm 'merge met verwijderde authority'
set +e; out="$(scripts/check_authority_merge.sh "$BASE_COMMIT" 2>&1)"; rc=$?; set -e
check "een verwijderde authority wordt gevangen" "$rc" "1"
check "en wordt als verwijdering gemeld" "$(printf '%s' "$out" | grep -c 'FAIL  CLAUDE.md is verwijderd')" "1"

# Geval 4: de foute merge zit binnen de featurebranch. Een latere buitenste
# merge is zelf legitiem en maskeert de fout wanneer alleen de laatste merge
# wordt bekeken. De poort moet daarom elke merge in BASE..HEAD controleren.
setup
git checkout -q zijtak
git merge -q main --no-commit 2>/dev/null || true
git checkout --ours CLAUDE.md 2>/dev/null || git show HEAD:CLAUDE.md > CLAUDE.md
git add -A && git commit -qm 'foute innerlijke merge'
git checkout -q main
mkdir -p docs
printf 'buitenste merge\n' > docs/outer.txt
git add -A && git commit -qm 'main gaat verder'
git merge -q --no-ff zijtak -m 'buitenste merge'
set +e; out="$(scripts/check_authority_merge.sh "$BASE_COMMIT" 2>&1)"; rc=$?; set -e
check "een gemaskeerde innerlijke merge wordt gevangen" "$rc" "1"
check "en controleert meer dan alleen de laatste merge" "$(printf '%s' "$out" | grep -c '^==> merge ')" "2"

# Geval 5: een uitzondering in ALLOW_MERGES geldt voor precies één merge en één
# pad. Hetzelfde pad in een andere merge, en een ander pad in dezelfde merge,
# blijven gevangen.
setup_twee() {
  rm -rf "$TMP/repo"; mkdir -p "$TMP/repo/scripts"; cd "$TMP/repo"
  git init -q -b main
  git config user.email t@t; git config user.name t
  cp "$GATE" scripts/check_authority_merge.sh
  printf 'basis\n' > CLAUDE.md; printf 'basis\n' > STATUS.md
  git add -A && git commit -qm base
  BASE_COMMIT="$(git rev-parse HEAD)"
  git checkout -q -b zijtak
  printf 'basis\nbranch\n' > CLAUDE.md; printf 'basis\nbranch\n' > STATUS.md
  git add -A && git commit -qm branch
  git checkout -q main
  printf 'basis\nmain\n' > CLAUDE.md; printf 'basis\nmain\n' > STATUS.md
  git add -A && git commit -qm main
}
merge_van_een_kant() {
  git merge -q zijtak --no-commit 2>/dev/null || true
  git show zijtak:CLAUDE.md > CLAUDE.md; git show zijtak:STATUS.md > STATUS.md
  git add CLAUDE.md STATUS.md && git commit -qm "$1"
}
sta_toe() {
  awk -v e="$1" '{ print } /^ALLOW_MERGES=\($/ { print "  \"" e "\"" }' \
    scripts/check_authority_merge.sh > "$TMP/gate" && cat "$TMP/gate" > scripts/check_authority_merge.sh
}
setup_twee
merge_van_een_kant 'kwade merge'
KWAAD="$(git rev-parse HEAD)"
sta_toe "$KWAAD CLAUDE.md # test"
set +e; out="$(scripts/check_authority_merge.sh "$BASE_COMMIT" 2>&1)"; rc=$?; set -e
check "een ander pad in dezelfde merge valt niet onder de uitzondering" "$rc" "1"
check "STATUS.md blijft gevangen" "$(printf '%s' "$out" | grep -c 'FAIL  STATUS.md')" "1"
check "CLAUDE.md valt onder de uitzondering" "$(printf '%s' "$out" | grep -c 'CLAUDE.md (uitzondering voor deze merge')" "1"
sta_toe "$KWAAD STATUS.md # test"
set +e; scripts/check_authority_merge.sh "$BASE_COMMIT" >/dev/null 2>&1; rc=$?; set -e
check "met beide paden uitgezonderd is die ene merge groen" "$rc" "0"
git checkout -q zijtak
printf 'basis\nbranch\nnog een\n' > CLAUDE.md; printf 'basis\nbranch\nnog een\n' > STATUS.md
git commit -qam 'branch verder'
git checkout -q main
printf 'basis\nmain\nbranch\nmain verder\n' > CLAUDE.md; printf 'basis\nmain\nbranch\nmain verder\n' > STATUS.md
git commit -qam 'main verder'
merge_van_een_kant 'nieuwe kwade merge'
set +e; out="$(scripts/check_authority_merge.sh "$BASE_COMMIT" 2>&1)"; rc=$?; set -e
check "een nieuwe merge met hetzelfde pad valt niet onder de uitzondering" "$rc" "1"
check "en faalt op beide bestanden" "$(printf '%s' "$out" | grep -c 'FAIL  \(CLAUDE\|STATUS\).md is byte-identiek')" "2"

# Geval 6 tot en met 9: een kruisende geschiedenis met twee merge-bases, zoals bij
# een gestapelde PR. Branch `a` wijzigt CLAUDE.md, branch `b` bouwt op `a` en heeft
# daarnaast een commit van main in zich, en main mergt `a`. Daarna zijn de commit van
# `a` (CLAUDE.md met de regel van a) en de commit van main (CLAUDE.md nog de basis)
# allebei merge-base van main en `b`.
#
# `git merge-base` zonder `--all` geeft er één, en welke hangt van de commitdatums
# af. Daarom draait elk geval twee keer, met de datums van die twee commits
# omgewisseld: in een van de twee standen krijgt een controle die maar één
# merge-base bekijkt de verkeerde.
# De basis heeft vijf regels en `b` schrijft bovenaan, zodat een wijziging onderaan
# (de regel van `a`, of het terugdraaien ervan) zonder conflict mergt.
KB='basis\nr2\nr3\nr4\nr5\n'
commit_op() { GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git commit -qm "$2"; }
setup_kruis() {
  local d_main d_a
  if [ "$1" = "main-eerst" ]; then d_main='2026-01-02T00:00:00Z'; d_a='2026-01-03T00:00:00Z'
  else d_main='2026-01-03T00:00:00Z'; d_a='2026-01-02T00:00:00Z'; fi
  rm -rf "$TMP/repo"; mkdir -p "$TMP/repo/scripts"; cd "$TMP/repo"
  git init -q -b main
  git config user.email t@t; git config user.name t
  cp "$GATE" scripts/check_authority_merge.sh
  printf "${KB}" > CLAUDE.md
  git add -A && commit_op '2026-01-01T00:00:00Z' base
  BASE_COMMIT="$(git rev-parse HEAD)"

  git checkout -q -b a
  printf "${KB}van a\n" > CLAUDE.md
  git add -A && commit_op "$d_a" 'a wijzigt de authority'

  git checkout -q main
  printf 'los\n' > los.txt
  git add -A && commit_op "$d_main" 'main gaat verder'

  git checkout -q -b b a
  git merge -q --no-ff main -m 'b haalt main binnen'
  printf "van b\n${KB}van a\n" > CLAUDE.md
  git add -A && git commit -qm 'b bouwt op a'

  git checkout -q main
  git merge -q --no-ff a -m 'main mergt a'
}
gate_rc() {
  set +e; out="$(scripts/check_authority_merge.sh "$BASE_COMMIT" 2>&1)"; rc=$?; set -e
}
laatste_merge() { printf '%s\n' "$out" | awk '/^==> merge /{blok=""} {blok=blok $0 "\n"} END{printf "%s", blok}'; }

for stand in main-eerst a-eerst; do
  # Geval 6: de gestapelde PR zonder verlies. Main heeft CLAUDE.md precies zoals `a`
  # hem achterliet, en dat zit al in `b`. De merge van main in `b` houdt de versie
  # van `b`, en dat is goed: main bracht niets nieuws.
  setup_kruis "$stand"
  git checkout -q b
  git merge -q --no-ff main -m 'b haalt main opnieuw binnen'
  check "[$stand] de opzet heeft twee merge-bases" "$(git merge-base --all HEAD^1 HEAD^2 | wc -l | tr -d ' ')" "2"
  check "[$stand] het resultaat is de versie van b" "$(git rev-parse HEAD:CLAUDE.md)" "$(git rev-parse HEAD^1:CLAUDE.md)"
  gate_rc
  check "[$stand] een gestapelde PR zonder verlies is groen" "$rc" "0"
  check "[$stand] en valt in de skip" "$(laatste_merge | grep -c 'CLAUDE.md (maar één kant')" "1"

  # Geval 7: dezelfde kruising, maar main bracht daarna wél iets nieuws en de merge
  # kiest de versie van `b` in zijn geheel. Dat is de fout die de poort moet vangen.
  setup_kruis "$stand"
  printf "${KB}van a\nnieuw op main\n" > CLAUDE.md
  git commit -qam 'main brengt iets nieuws'
  git checkout -q b
  git merge -q main --no-commit 2>/dev/null || true
  git show b:CLAUDE.md > CLAUDE.md
  git add -A && git commit -qm 'b kiest zijn eigen versie'
  check "[$stand] de opzet heeft twee merge-bases" "$(git merge-base --all HEAD^1 HEAD^2 | wc -l | tr -d ' ')" "2"
  gate_rc
  check "[$stand] een weggegooide kant bij een kruising is rood" "$rc" "1"
  check "[$stand] en noemt het bestand" "$(laatste_merge | grep -c 'FAIL  CLAUDE.md is byte-identiek')" "1"

  # Geval 8: het gat in de ruimere regel "een ouder gelijk aan een merge-base is
  # genoeg". `b` zet CLAUDE.md terug naar de basis, en dat is de versie van een van de
  # twee merge-bases. Main bracht iets nieuws, de merge kiest `b`, het nieuwe is weg.
  # De ouder die gelijk is aan een merge-base is hier de GEKOZEN ouder, niet de
  # weggelaten ouder, en dus is dit rood.
  setup_kruis "$stand"
  printf "${KB}van a\nnieuw op main\n" > CLAUDE.md
  git commit -qam 'main brengt iets nieuws'
  git checkout -q b
  printf "${KB}" > CLAUDE.md
  git commit -qam 'b zet de authority terug'
  git merge -q main --no-commit 2>/dev/null || true
  git show b:CLAUDE.md > CLAUDE.md
  git add -A && git commit -qm 'b kiest zijn teruggezette versie'
  check "[$stand] de gekozen versie is die van een merge-base" "$(git rev-parse HEAD:CLAUDE.md)" "$(git rev-parse "$BASE_COMMIT":CLAUDE.md)"
  gate_rc
  check "[$stand] terugzetten naar een merge-base en dan kiezen is rood" "$rc" "1"
  check "[$stand] en noemt het bestand" "$(laatste_merge | grep -c 'FAIL  CLAUDE.md is byte-identiek')" "1"
done

# Geval 9: hetzelfde gat met één merge-base. Alleen de zijtak wijzigde CLAUDE.md, en
# de merge houdt toch de ongewijzigde versie van main: het werk van de zijtak is weg.
setup
git checkout -q -b alleen-zijtak "$BASE_COMMIT"
printf 'basis\nalleen de zijtak\n' > CLAUDE.md
git commit -qam 'zijtak wijzigt'
git checkout -q -b doel "$BASE_COMMIT"
printf 'los\n' > los.txt
git add -A && git commit -qm 'doel gaat verder zonder de authority te raken'
git merge -q alleen-zijtak --no-commit 2>/dev/null || true
git show "$BASE_COMMIT":CLAUDE.md > CLAUDE.md
git add -A && git commit -qm 'merge die het werk van de zijtak weglaat'
gate_rc
check "een merge die de enige wijziging weglaat is rood" "$rc" "1"
check "en noemt het bestand" "$(printf '%s' "$out" | grep -c 'FAIL  CLAUDE.md is byte-identiek')" "1"

# Geval 10: beide kanten maakten byte-voor-byte dezelfde wijziging. Er valt niets
# te kiezen en er kan niets wegvallen, dus dit is geen alarm.
setup
git checkout -q zijtak
git show main:CLAUDE.md > CLAUDE.md
git commit -qam 'zijtak maakt dezelfde wijziging als main'
git checkout -q main
git merge -q --no-ff zijtak -m 'merge van twee gelijke kanten'
gate_rc
check "twee kanten met dezelfde versie zijn groen" "$rc" "0"
check "en vallen in de skip" "$(printf '%s' "$out" | grep -c 'CLAUDE.md (beide kanten hebben dezelfde versie)')" "1"

# Geval 11: de zijtak verwijderde de authority en de merge laat hem staan. Dat is
# precies wat geval 3 eist, en mag dus niet als "de andere kant is weggegooid" tellen.
setup
git checkout -q -b verwijderaar "$BASE_COMMIT"
git rm -q CLAUDE.md
git commit -qm 'zijtak verwijdert de authority'
git checkout -q -b behouder "$BASE_COMMIT"
printf 'los\n' > los.txt
git add -A && git commit -qm 'behouder gaat verder zonder de authority te raken'
git merge -q verwijderaar --no-commit 2>/dev/null || true
git show "$BASE_COMMIT":CLAUDE.md > CLAUDE.md
git add -A && git commit -qm 'merge die de authority laat staan'
gate_rc
check "een merge die een verwijderde authority laat staan is groen" "$rc" "0"

# Geval 12: het gat dat "staat in een merge-base" openlaat zodra de merge-bases
# verschillende versies hebben. Main mergt `a` en draait hem daarna terug; CLAUDE.md
# op main is weer de basis, en dat is de versie van een van de twee merge-bases. `b`
# haalt main binnen en kiest zijn eigen versie: de regel van `a` staat er weer en het
# terugdraaien is weg. Git zelf mergt dit schoon naar een versie zonder die regel.
for stand in main-eerst a-eerst; do
  setup_kruis "$stand"
  git revert --no-edit -m 1 HEAD >/dev/null
  check "[$stand] main staat na de revert weer op de basis" "$(git rev-parse HEAD:CLAUDE.md)" "$(git rev-parse "$BASE_COMMIT":CLAUDE.md)"
  git checkout -q b
  git merge -q main --no-commit 2>/dev/null || true
  check "[$stand] gits eigen merge neemt de revert over" "$(grep -c 'van a' CLAUDE.md)" "0"
  git show b:CLAUDE.md > CLAUDE.md
  git add -A && git commit -qm 'b kiest zijn eigen versie en negeert de revert'
  check "[$stand] de opzet heeft twee merge-bases" "$(git merge-base --all HEAD^1 HEAD^2 | wc -l | tr -d ' ')" "2"
  gate_rc
  check "[$stand] een genegeerde revert bij een kruising is rood" "$rc" "1"
  check "[$stand] en noemt het bestand" "$(laatste_merge | grep -c 'FAIL  CLAUDE.md is byte-identiek')" "1"
done

# Geval 13: drie merge-bases. `x` wijzigt CLAUDE.md, `y` en `z` niet; `p1` en `p2`
# mergen alle drie, elk in een andere volgorde. Zonder verlies groen. Zet `p2` het
# bestand terug naar de basis (de versie van `y` en `z`) en kiest de merge `p1`, dan
# is dat terugzetten weg: rood.
setup_drie() {
  rm -rf "$TMP/repo"; mkdir -p "$TMP/repo/scripts"; cd "$TMP/repo"
  git init -q -b main
  git config user.email t@t; git config user.name t
  cp "$GATE" scripts/check_authority_merge.sh
  printf 'basis\n' > CLAUDE.md
  git add -A && commit_op '2026-01-01T00:00:00Z' base
  BASE_COMMIT="$(git rev-parse HEAD)"
  local n dag=2
  for n in x y z; do
    git checkout -q -b "$n" "$BASE_COMMIT"
    printf '%s\n' "$n" > "$n.txt"
    [ "$n" != x ] || printf 'basis\nvan x\n' > CLAUDE.md
    git add -A && commit_op "2026-01-0${dag}T00:00:00Z" "$n"
    dag=$((dag + 1))
  done
  git checkout -q -b p1 x; git merge -q --no-ff y -m m; git merge -q --no-ff z -m m
  git checkout -q -b p2 y; git merge -q --no-ff z -m m; git merge -q --no-ff x -m m
}
setup_drie
git checkout -q p1
printf 'van p1\nbasis\nvan x\n' > CLAUDE.md
git commit -qam 'p1 bouwt verder'
git merge -q --no-ff p2 -m 'p1 haalt p2 binnen'
check "de opzet heeft drie merge-bases" "$(git merge-base --all HEAD^1 HEAD^2 | wc -l | tr -d ' ')" "3"
gate_rc
check "drie merge-bases zonder verlies is groen" "$rc" "0"
check "en valt in de skip" "$(laatste_merge | grep -c 'CLAUDE.md (maar één kant')" "1"
setup_drie
git checkout -q p2
printf 'basis\n' > CLAUDE.md
git commit -qam 'p2 zet de authority terug'
git checkout -q p1
printf 'van p1\nbasis\nvan x\n' > CLAUDE.md
git commit -qam 'p1 bouwt verder'
git merge -q p2 --no-commit 2>/dev/null || true
git show p1:CLAUDE.md > CLAUDE.md
git add -A && git commit -qm 'p1 kiest zijn eigen versie'
check "de opzet heeft drie merge-bases" "$(git merge-base --all HEAD^1 HEAD^2 | wc -l | tr -d ' ')" "3"
gate_rc
check "een genegeerde terugzetting bij drie merge-bases is rood" "$rc" "1"
check "en noemt het bestand" "$(laatste_merge | grep -c 'FAIL  CLAUDE.md is byte-identiek')" "1"

# Geval 14: wijzigen tegenover verwijderen. De ene kant verwijdert de authority, de
# andere wijzigt hem, de merge houdt de gewijzigde versie. Dat is de goede uitkomst.
# Verdwijnt het bestand, dan is het rood.
for keuze in houd verwijder; do
  setup
  git checkout -q -b verwijderaar "$BASE_COMMIT"
  git rm -q CLAUDE.md
  git commit -qm 'verwijderaar haalt de authority weg'
  git checkout -q zijtak
  git merge -q verwijderaar --no-commit 2>/dev/null || true
  if [ "$keuze" = houd ]; then
    git show zijtak:CLAUDE.md > CLAUDE.md; git add -A
  else
    git rm -q -f CLAUDE.md 2>/dev/null || true
  fi
  git commit -qm "merge: $keuze"
  gate_rc
  if [ "$keuze" = houd ]; then
    check "wijzigen tegenover verwijderen, gewijzigde versie blijft: groen" "$rc" "0"
    check "en zegt waarom" "$(printf '%s' "$out" | grep -c 'CLAUDE.md (de andere kant verwijderde hem')" "1"
  else
    check "wijzigen tegenover verwijderen, bestand verdwijnt: rood" "$rc" "1"
  fi
done

# Geval 15: geen merge-base. In een ondiepe clone is dat afgekapte geschiedenis: de
# controle mag dan niet groen geven maar stopt met exit 2. In een volledige clone
# zijn het twee losse geschiedenissen; dat wordt met een eigen tekst overgeslagen.
setup
git checkout -q zijtak
printf 'meer\n' > meer.txt
git add -A && git commit -qm 'zijtak gaat verder'
git checkout -q main
printf 'los\n' > los.txt
git add -A && git commit -qm 'main gaat verder'
git merge -q zijtak --no-commit 2>/dev/null || true
git show main:CLAUDE.md > CLAUDE.md
git add -A && git commit -qm 'merge die de zijtak weggooit'
gate_rc
check "volledige clone: de weggegooide kant is rood" "$rc" "1"
rm -rf "$TMP/ondiep"
git clone -q --depth 2 "file://$TMP/repo" "$TMP/ondiep"
cd "$TMP/ondiep"
check "de clone is ondiep" "$(git rev-parse --is-shallow-repository)" "true"
check "en heeft geen merge-base voor de merge" "$(git merge-base --all HEAD^1 HEAD^2 | wc -l | tr -d ' ')" "0"
set +e; out="$(scripts/check_authority_merge.sh HEAD~1 2>&1)"; rc=$?; set -e
check "ondiepe clone zonder merge-base stopt met exit 2" "$rc" "2"
check "en zegt dat de clone ondiep is" "$(printf '%s' "$out" | grep -c 'ondiepe clone')" "1"

setup
git checkout -q --orphan los
git rm -rq --cached . && rm -f CLAUDE.md
printf 'andere geschiedenis\n' > CLAUDE.md
git add CLAUDE.md && git commit -qm 'losse geschiedenis'
git checkout -q -f main
git merge -q --allow-unrelated-histories los --no-commit 2>/dev/null || true
git show main:CLAUDE.md > CLAUDE.md
git add -A && git commit -qm 'merge van een losse geschiedenis'
check "de opzet heeft geen merge-base" "$(git merge-base --all HEAD^1 HEAD^2 | wc -l | tr -d ' ')" "0"
gate_rc
check "losse geschiedenissen in een volledige clone: geen alarm" "$rc" "0"
check "met een eigen tekst" "$(printf '%s' "$out" | grep -c 'CLAUDE.md (geen gemeenschappelijke voorouder)')" "1"

# Geval 16: een git zonder `merge-tree --write-tree` (ouder dan 2.38). Waar de
# controle dat antwoord nodig heeft, geval 6, stopt hij met exit 2 in plaats van
# groen of rood te gokken. Een nep-git vooraan in PATH weigert alleen dat commando.
setup_kruis a-eerst
git checkout -q b
git merge -q --no-ff main -m 'b haalt main opnieuw binnen'
ECHTE_GIT="$(command -v git)"
mkdir -p "$TMP/nepgit"
cat > "$TMP/nepgit/git" <<NEP
#!/usr/bin/env bash
if [ "\${1:-}" = "merge-tree" ]; then echo "usage: git merge-tree <base-tree> <branch1> <branch2>" >&2; exit 129; fi
exec "$ECHTE_GIT" "\$@"
NEP
chmod +x "$TMP/nepgit/git"
set +e; out="$(PATH="$TMP/nepgit:$PATH" scripts/check_authority_merge.sh "$BASE_COMMIT" 2>&1)"; rc=$?; set -e
check "zonder merge-tree --write-tree stopt de controle met exit 2" "$rc" "2"
check "en zegt welke git nodig is" "$(printf '%s' "$out" | grep -c 'git 2.38')" "1"

echo
[ "$FAILED" = 0 ] && { echo "alle controles groen"; exit 0; }
echo "er faalde een controle"; exit 1
