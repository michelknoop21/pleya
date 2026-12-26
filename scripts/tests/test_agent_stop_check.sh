#!/usr/bin/env bash
# Zelftest voor scripts/agent_stop_check.sh in een wegwerprepo.
#
# Bewijst: een schone werkboom en een wijziging alleen onder docs/ laten de
# agent stoppen; een conflictmarkering en verouderde gegenereerde code sturen
# hem terug (exit 2); bij de derde poging geeft de hook op (exit 0 met een
# systemMessage); een gewone stop begint een nieuwe ronde. Wijzigingen die er
# bij de prompt al stonden tellen niet mee, wel wat daarna verandert. Een fout
# in een bestand zonder Dart wordt gevonden, en zonder werkende python3 werken
# de teller en het opgeven nog. Als dart er is, stuurt een fout geformatteerd
# bestand de agent ook terug. Witruimte in gegenereerde code telt niet, een
# conflictmarkering daarin wel. Is de teller niet te schrijven, dan stuurt de
# hook hooguit één keer terug. De repo komt uit $CLAUDE_PROJECT_DIR, niet uit
# de huidige map.
#
# AGENT_STOP_BASH kiest de bash waarmee de hook draait, bijvoorbeeld een
# bash 3.2 zoals op macOS. Standaard de bash uit PATH.
set -euo pipefail

# Los van de git-config van de gebruiker (gpgsign, globale hooks) en van de
# sessie waarin de test draait.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
unset CLAUDE_PROJECT_DIR GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE

script="$(cd "$(dirname "$0")/.." && pwd)/agent_stop_check.sh"
hook_bash="${AGENT_STOP_BASH:-bash}"
sandbox="$(mktemp -d)"
trap 'rm -rf "$sandbox"' EXIT
cd "$sandbox"

git init -q repo
cd repo
git config user.email test@example.invalid
git config user.name test
mkdir -p lib/model lib/i18n docs
printf 'class A {}\n' >lib/model/a.dart
printf 'part of a;\n' >lib/model/a.g.dart
printf 'const a = 1;\n' >lib/i18n/strings_en.g.dart
printf '# docs\n' >docs/readme.md
printf 'name: x\n' >pubspec.yaml
git add -A
git commit -qm init

state="$sandbox/state"
pass=0
fail=0
extra_path=""
run_hook() {
  PATH="${extra_path:+$extra_path:}$PATH" AGENT_STOP_STATE_DIR="${state_dir_override:-$state}" \
    "$hook_bash" "$script" "$@"
}
state_dir_override=""
check() {
  local name="$1" want="$2" active="$3" got
  set +e
  printf '{"session_id":"t-1","stop_hook_active":%s}' "$active" \
    | run_hook >"$sandbox/out" 2>"$sandbox/err"
  got=$?
  set -e
  if [ "$got" = "$want" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL $name: exit $got, verwacht $want"
    sed 's/^/  stderr: /' "$sandbox/err"
  fi
}
baseline() {
  printf '{"session_id":"t-1","prompt":"x"}' | run_hook --baseline
}
expect_in() {
  grep -q -- "$2" "$sandbox/$1" || { echo "FAIL $3"; fail=$((fail + 1)); }
}

check "schone werkboom" 0 false

printf '# andere docs\n\n<<<<<<< HEAD\n' >>docs/readme.md
check "alleen docs gewijzigd" 0 false
git checkout -q -- docs/readme.md

# Conflictmarkering in een nieuw bestand.
printf 'x\n<<<<<<< HEAD\ny\n' >lib/model/b.dart
check "conflictmarkering, poging 1" 2 false
expect_in err "conflictmarkering" "melding noemt de markering niet"
check "conflictmarkering, poging 2" 2 true
check "conflictmarkering, poging 3 geeft op" 0 true
expect_in out '"systemMessage"' "opgeven zonder systemMessage"

# Een gewone stop begint opnieuw te tellen.
check "nieuwe ronde na gewone stop" 2 false
rm lib/model/b.dart
check "opgelost" 0 true

# Bron nieuwer dan de gegenereerde code. Met dart (zo nodig een stub die
# alles goed geformatteerd vindt) stuurt dat terug, zonder dart alleen een
# melding: codegen kan dan niet.
mkdir -p "$sandbox/dartstub"
printf '#!/bin/sh\nexit 0\n' >"$sandbox/dartstub/dart"
chmod +x "$sandbox/dartstub/dart"
touch -t 202001010000 lib/model/a.g.dart
printf 'class A { int x = 1; }\n' >lib/model/a.dart
extra_path="$sandbox/dartstub"
check "verouderde codegen" 2 false
expect_in err "codegen.sh" "melding noemt codegen niet"
extra_path=""
if ! command -v dart >/dev/null 2>&1; then
  check "verouderde codegen zonder dart laat door" 0 false
  expect_in out "niet te herstellen zonder dart" "codegen zonder dart meldt niets"
fi
git checkout -q -- lib/model/a.dart
touch lib/model/a.g.dart
check "codegen weer vers" 0 false

# Gegenereerde code: witruimte aan het eind (zoals slang en freezed die
# maken) stuurt niet terug, een conflictmarkering wel.
printf 'const b = (1, );  \n  \n' >>lib/i18n/strings_en.g.dart
check "witruimte in gegenereerde code" 0 false
printf '<<<<<<< HEAD\n' >>lib/i18n/strings_en.g.dart
check "conflictmarkering in gegenereerde code" 2 false
expect_in err "strings_en.g.dart" "melding noemt het gegenereerde bestand niet"
git checkout -q -- lib/i18n/strings_en.g.dart

# Teller niet te schrijven (dode .build-symlink naar een ontkoppelde SSD):
# hooguit één keer terug, daarna door met een melding.
ln -s "$sandbox/bestaat-niet" "$sandbox/dood"
state_dir_override="$sandbox/dood"
printf 'x\n<<<<<<< HEAD\n' >lib/model/e.dart
check "dode statusmap, gewone stop" 2 false
check "dode statusmap, na terugzending geeft op" 0 true
expect_in out "teller niet schrijven" "dode statusmap meldt niets"
check "dode statusmap, nog een stop na terugzending" 0 true
rm lib/model/e.dart
state_dir_override=""

# Een sessie die met cd in een andere repo staat, controleert nog steeds de
# projectmap uit CLAUDE_PROJECT_DIR.
git init -q "$sandbox/ander"
printf 'x\n<<<<<<< HEAD\n' >"$sandbox/ander/f.txt"
set +e
(cd "$sandbox/ander" && printf '{"session_id":"t-2","stop_hook_active":false}' \
  | CLAUDE_PROJECT_DIR="$sandbox/repo" run_hook >"$sandbox/out" 2>"$sandbox/err")
got=$?
set -e
if [ "$got" = 0 ]; then pass=$((pass + 1)); else
  fail=$((fail + 1)); echo "FAIL andere cwd: exit $got, verwacht 0 (projectmap is schoon)"
fi

# Een fout in een bestand zonder Dart: op bash 3.2 crashte de hook hier op
# een lege lijst Dart-bestanden en ging de bevinding verloren.
printf 'name: x\n<<<<<<< HEAD\n' >pubspec.yaml
check "fout zonder Dart-bestand" 2 false
expect_in err "git diff --check" "melding noemt git diff --check niet"
git checkout -q -- pubspec.yaml

# Wat er bij de prompt al stond, is niet van deze beurt.
printf 'x\n<<<<<<< HEAD\n' >lib/model/van_gebruiker.dart
baseline
check "oude wijziging telt niet mee" 0 false
printf 'x\n>>>>>>> andere\n' >>lib/model/van_gebruiker.dart
check "maar een nieuwe wijziging in dat bestand wel" 2 false
rm lib/model/van_gebruiker.dart
printf 'x\n<<<<<<< HEAD\n' >lib/model/nieuw.dart
check "nieuw bestand na de prompt telt mee" 2 false
rm lib/model/nieuw.dart
rm -f "$state"/*.base

# Zonder werkende python3.
mkdir -p "$sandbox/shim"
printf '#!/bin/sh\nexit 127\n' >"$sandbox/shim/python3"
chmod +x "$sandbox/shim/python3"
extra_path="$sandbox/shim"
printf 'x\n<<<<<<< HEAD\n' >lib/model/c.dart
check "zonder python3, poging 1" 2 false
check "zonder python3, poging 2" 2 true
check "zonder python3, poging 3 geeft op" 0 true
expect_in out "gaf op" "opgeven zonder python3 meldt niets"
if command -v python3 >/dev/null 2>&1; then
  # Alleen geldige JSON met systemMessage bereikt de gebruiker.
  if python3 -c 'import json, sys; m = json.load(open(sys.argv[1]))["systemMessage"]; sys.exit(0 if "<<<<<<<" in m or "gaf op" in m else 1)' "$sandbox/out" 2>/dev/null; then
    pass=$((pass + 1))
  else
    echo "FAIL opgeven zonder python3 is geen geldige systemMessage-JSON"; fail=$((fail + 1))
  fi
fi
rm lib/model/c.dart
extra_path=""

if command -v dart >/dev/null 2>&1; then
  printf 'class   C{}\n' >lib/model/d.dart
  check "fout geformatteerd" 2 false
  rm lib/model/d.dart
else
  echo "SKIP formatteringsgeval: dart niet aanwezig"
  # Zonder dart (zoals in een cloudsessie) laat de hook door, met een
  # melding die de gebruiker ziet.
  printf 'class   C{}\n' >lib/model/d.dart
  check "zonder dart laat door" 0 false
  expect_in out '"systemMessage"' "zonder dart geen systemMessage"
  expect_in out "dart ontbreekt" "zonder dart meldt niet wat ontbreekt"
  rm lib/model/d.dart
fi

echo "$pass geslaagd, $fail mislukt ($("$hook_bash" -c 'echo $BASH_VERSION'))"
[ "$fail" -eq 0 ]
