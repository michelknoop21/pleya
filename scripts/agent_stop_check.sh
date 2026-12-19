#!/usr/bin/env bash
# Stop-hook voor Claude Code: lichte controles op wat een agent in de
# werkboom heeft veranderd, voordat hij zijn beurt afsluit.
#
# Aangeroepen vanuit .claude/settings.json (hooks.Stop). Claude Code geeft
# JSON op stdin met onder meer session_id en stop_hook_active.
#
# Wat hij controleert, alleen op niet-gecommitte wijzigingen buiten docs/:
#   1. git diff --check (witruimte en achtergebleven conflictmarkeringen)
#   2. conflictmarkeringen in nieuwe, nog niet gevolgde bestanden
#   3. dart format op de gewijzigde Dart-bestanden (alleen als dart er is)
#   4. versheid van gegenereerde .g.dart/.freezed.dart naast gewijzigde bronnen
#
# Alleen lichte controles: dart format staat in scripts/pleya_command_route.py
# niet bij de zware commando's en komt dus niet in de wachtrij van
# docs/agents/heavy-work.md. Analyzer en tests blijven bij de commit-gate
# (scripts/ci_checks.sh) en CI.
#
# Faalt er iets, dan exit 2 met de bevindingen op stderr: Claude Code stuurt
# de agent dan terug. Na drie mislukte pogingen in dezelfde ronde geeft de
# hook op, laat de beurt eindigen en meldt wat er nog faalt. Een ronde begint
# opnieuw zodra stop_hook_active false is (een gewone stop, niet een stop na
# een eerdere terugzending).
#
# Omgevingsvariabelen, voor tests:
#   AGENT_STOP_STATE_DIR  map voor de tellers (standaard .build/agent-stop)
#   AGENT_STOP_MAX        aantal pogingen (standaard 3)
set -uo pipefail
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_PREFIX

input="$(cat)"
field() {
  printf '%s' "$input" | python3 -c '
import json, sys
try:
    value = json.load(sys.stdin).get(sys.argv[1], "")
except Exception:
    value = ""
print(str(value).lower() if isinstance(value, bool) else value)
' "$1"
}

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
cd "$ROOT" || exit 0

session="$(field session_id)"
session="${session//[^A-Za-z0-9_-]/_}"
[ -n "$session" ] || session="onbekend"
active="$(field stop_hook_active)"
state_dir="${AGENT_STOP_STATE_DIR:-$ROOT/.build/agent-stop}"
max="${AGENT_STOP_MAX:-3}"
counter="$state_dir/$session"

# Een gewone stop opent een nieuwe ronde; alleen een stop direct na een
# terugzending telt door.
if [ "$active" != "true" ]; then
  rm -f "$counter"
fi

# Gewijzigde en nieuwe paden in de werkboom, buiten docs/ en zonder Markdown.
changed=()
while IFS= read -r -d '' path; do
  case "$path" in
    docs/*|*.md) continue ;;
  esac
  [ -f "$path" ] && changed+=("$path")
done < <(
  {
    git -c core.quotePath=false diff -z --name-only HEAD 2>/dev/null
    git -c core.quotePath=false ls-files -z --others --exclude-standard 2>/dev/null
  } | sort -zu
)

if [ ${#changed[@]} -eq 0 ]; then
  rm -f "$counter"
  exit 0
fi

problems=()

# 1. Witruimte en conflictmarkeringen in gevolgde bestanden.
tracked=()
for path in "${changed[@]}"; do
  git ls-files --error-unmatch -- "$path" >/dev/null 2>&1 && tracked+=("$path")
done
if [ ${#tracked[@]} -gt 0 ]; then
  if ! out="$(git diff HEAD --check -- "${tracked[@]}" 2>&1)"; then
    problems+=("git diff --check:"$'\n'"$(printf '%s\n' "$out" | head -20)")
  fi
fi

# 2. Conflictmarkeringen in nieuwe bestanden (git diff --check ziet die niet).
markers=()
for path in "${changed[@]}"; do
  git ls-files --error-unmatch -- "$path" >/dev/null 2>&1 && continue
  if grep -Eqs '^(<<<<<<< |>>>>>>> )' -- "$path"; then
    markers+=("$path")
  fi
done
if [ ${#markers[@]} -gt 0 ]; then
  problems+=("conflictmarkering in nieuw bestand:"$'\n'"$(printf '  %s\n' "${markers[@]}")")
fi

# 3. dart format op de gewijzigde Dart-bestanden.
dart_files=()
for path in "${changed[@]}"; do
  case "$path" in
    *.g.dart|*.freezed.dart) ;;
    *.dart) dart_files+=("$path") ;;
  esac
done
format_note=""
if [ ${#dart_files[@]} -gt 0 ]; then
  if command -v dart >/dev/null 2>&1; then
    if ! out="$(dart format --output=none --set-exit-if-changed "${dart_files[@]}" 2>&1)"; then
      problems+=("dart format (draai: dart format <bestand>):"$'\n'"$(printf '%s\n' "$out" | head -20)")
    fi
  else
    format_note="dart ontbreekt: formattering niet gecontroleerd"
  fi
fi

# 4. Gegenereerde bestanden ouder dan hun gewijzigde bron (zelfde regel als
#    scripts/ci_checks.sh, maar alleen voor de bronnen die nu gewijzigd zijn).
stale=()
for path in "${dart_files[@]}"; do
  case "$path" in lib/*) ;; *) continue ;; esac
  for gen in "${path%.dart}.g.dart" "${path%.dart}.freezed.dart"; do
    if [ -f "$gen" ] && [ "$path" -nt "$gen" ]; then
      stale+=("$path")
      break
    fi
  done
done
if [ ${#stale[@]} -gt 0 ]; then
  problems+=("gegenereerde code ouder dan de bron (draai: scripts/codegen.sh):"$'\n'"$(printf '  %s\n' "${stale[@]}")")
fi

if [ ${#problems[@]} -eq 0 ]; then
  rm -f "$counter"
  [ -n "$format_note" ] && echo "agent_stop_check: $format_note"
  exit 0
fi

mkdir -p "$state_dir"
tries=$(( $(cat "$counter" 2>/dev/null || echo 0) + 1 ))
printf '%s\n' "$tries" >"$counter"

report="$(printf '%s\n\n' "${problems[@]}")"

if [ "$tries" -ge "$max" ]; then
  rm -f "$counter"
  # Opgeven: de beurt mag eindigen, de gebruiker ziet wat er nog faalt.
  python3 -c '
import json, sys
print(json.dumps({"systemMessage": "Stop-hook gaf op na %s pogingen. Nog open:\n%s" % (sys.argv[1], sys.argv[2])}))
' "$tries" "$report"
  exit 0
fi

{
  echo "Stop-hook (poging $tries van $max): deze controles falen op je wijzigingen."
  echo "Los ze op of zeg waarom het niet kan, en sluit daarna af."
  echo
  printf '%s\n' "$report"
} >&2
exit 2
