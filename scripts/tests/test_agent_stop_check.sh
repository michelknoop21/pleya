#!/usr/bin/env bash
# Zelftest voor scripts/agent_stop_check.sh in een wegwerprepo.
#
# Bewijst: een schone werkboom en een wijziging alleen onder docs/ laten de
# agent stoppen; een conflictmarkering en verouderde gegenereerde code sturen
# hem terug (exit 2); na drie pogingen geeft de hook op (exit 0 met een
# systemMessage); een gewone stop begint een nieuwe ronde. Als dart er is,
# stuurt een fout geformatteerd bestand de agent ook terug.
set -euo pipefail

script="$(cd "$(dirname "$0")/.." && pwd)/agent_stop_check.sh"
sandbox="$(mktemp -d)"
trap 'rm -rf "$sandbox"' EXIT
cd "$sandbox"

git init -q repo
cd repo
git config user.email test@example.invalid
git config user.name test
mkdir -p lib/model docs
printf 'class A {}\n' >lib/model/a.dart
printf 'part of a;\n' >lib/model/a.g.dart
printf '# docs\n' >docs/readme.md
git add -A
git commit -qm init

state="$sandbox/state"
pass=0
fail=0
check() {
  local name="$1" want="$2" active="$3" got
  set +e
  printf '{"session_id":"t-1","stop_hook_active":%s}' "$active" \
    | AGENT_STOP_STATE_DIR="$state" "$script" >"$sandbox/out" 2>"$sandbox/err"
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

check "schone werkboom" 0 false

printf '# andere docs\n\n<<<<<<< HEAD\n' >>docs/readme.md
check "alleen docs gewijzigd" 0 false
git checkout -q -- docs/readme.md

# Conflictmarkering in een nieuw bestand.
printf 'x\n<<<<<<< HEAD\ny\n' >lib/model/b.dart
check "conflictmarkering, poging 1" 2 false
grep -q "conflictmarkering" "$sandbox/err" || { echo "FAIL melding noemt de markering niet"; fail=$((fail + 1)); }
check "conflictmarkering, poging 2" 2 true
check "conflictmarkering, poging 3 geeft op" 0 true
grep -q '"systemMessage"' "$sandbox/out" || { echo "FAIL opgeven zonder systemMessage"; fail=$((fail + 1)); }

# Een gewone stop begint opnieuw te tellen.
check "nieuwe ronde na gewone stop" 2 false
rm lib/model/b.dart
check "opgelost" 0 true

# Bron nieuwer dan de gegenereerde code.
touch -t 202001010000 lib/model/a.g.dart
printf 'class A { int x = 1; }\n' >lib/model/a.dart
check "verouderde codegen" 2 false
grep -q "codegen.sh" "$sandbox/err" || { echo "FAIL melding noemt codegen niet"; fail=$((fail + 1)); }
git checkout -q -- lib/model/a.dart
touch lib/model/a.g.dart
check "codegen weer vers" 0 false

if command -v dart >/dev/null 2>&1; then
  printf 'class   C{}\n' >lib/model/c.dart
  check "fout geformatteerd" 2 false
  rm lib/model/c.dart
else
  echo "SKIP formatteringsgeval: dart niet aanwezig"
fi

echo "$pass geslaagd, $fail mislukt"
[ "$fail" -eq 0 ]
