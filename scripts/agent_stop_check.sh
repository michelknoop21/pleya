#!/usr/bin/env bash
# Stop-hook voor Claude Code: lichte controles op wat een agent in deze beurt
# heeft veranderd, voordat hij zijn beurt afsluit.
#
# Twee aanroepen vanuit .claude/settings.json, allebei met JSON op stdin
# (session_id, en bij Stop ook stop_hook_active):
#
#   agent_stop_check.sh --baseline   (UserPromptSubmit)
#       Legt per sessie vast welke bestanden op dat moment al gewijzigd zijn,
#       met hun inhoudshash. Controleert niets en meldt niets.
#   agent_stop_check.sh              (Stop)
#       Controleert alleen paden die sinds die momentopname nieuw of anders
#       zijn. Wijzigingen van de gebruiker of een andere sessie die er al
#       stonden, telt hij niet mee. Zonder momentopname (de hook kwam midden
#       in een sessie binnen) controleert hij alle niet-gecommitte paden.
#
# Wat hij controleert, alleen buiten docs/ en niet op Markdown:
#   1. git diff --check (witruimte en achtergebleven conflictmarkeringen),
#      niet op gegenereerde bestanden: generators als slang en freezed laten
#      zelf witruimte aan het eind staan, en die code wordt niet met de hand
#      bewerkt
#   2. conflictmarkeringen in nieuwe, nog niet gevolgde bestanden en in
#      gegenereerde bestanden
#   3. dart format op de gewijzigde Dart-bestanden (ontbreekt dart, dan laat
#      hij door met een systemMessage)
#   4. versheid van gegenereerde .g.dart/.freezed.dart naast gewijzigde bronnen
#      (ontbreekt dart, dan alleen een systemMessage: codegen kan dan niet)
#
# Alleen lichte controles: dart format staat in scripts/pleya_command_route.py
# niet bij de zware commando's en komt dus niet in de wachtrij van
# docs/agents/heavy-work.md. Analyzer en tests blijven bij de commit-gate
# (scripts/ci_checks.sh) en CI.
#
# Faalt er iets, dan exit 2 met de bevindingen op stderr: Claude Code stuurt
# de agent dan terug. Bij de derde mislukte poging in dezelfde ronde geeft de
# hook op, laat de beurt eindigen en meldt wat er nog faalt. Een ronde begint
# opnieuw zodra stop_hook_active false is (een gewone stop, niet een stop na
# een eerdere terugzending). Is de teller niet te schrijven (bijvoorbeeld een
# dode .build-symlink naar een ontkoppelde SSD), dan stuurt de hook hooguit
# één keer terug: bij stop_hook_active true laat hij door met een melding.
#
# De repo is die van $CLAUDE_PROJECT_DIR als die gezet is, anders die van de
# huidige map. Zo controleert een sessie die met cd in een andere worktree
# staat niet de bestanden van die worktree.
#
# Draait op de bash 3.2 van macOS: elke array-expansie die leeg kan zijn
# staat achter een lengtecontrole, en python3 is welkom maar niet nodig.
#
# Omgevingsvariabelen, voor tests:
#   AGENT_STOP_STATE_DIR  map voor tellers en momentopnamen (standaard .build/agent-stop)
#   AGENT_STOP_MAX        aantal pogingen (standaard 3)
set -uo pipefail
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_PREFIX

mode="stop"
[ "${1:-}" = "--baseline" ] && mode="baseline"

input="$(cat)"

# Leest een veld uit de JSON op stdin. Met python3 als dat er is, anders met
# een eenvoudig patroon dat volstaat voor de twee velden die hier nodig zijn.
field() {
  if command -v python3 >/dev/null 2>&1; then
    printf '%s' "$input" | python3 -c '
import json, sys
try:
    value = json.load(sys.stdin).get(sys.argv[1], "")
except Exception:
    value = ""
print(str(value).lower() if isinstance(value, bool) else value)
' "$1" 2>/dev/null && return 0
  fi
  printf '%s' "$input" \
    | tr -d '\n' \
    | sed -n 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"\{0,1\}\([A-Za-z0-9_-]*\).*/\1/p'
}

# Een melding voor de gebruiker bij exit 0. Claude Code toont alleen het veld
# systemMessage uit geldige JSON op stdout; platte tekst komt alleen in het
# debuglog.
emit_message() {
  local message="$1"
  if command -v python3 >/dev/null 2>&1 \
    && python3 -c 'import json, sys; print(json.dumps({"systemMessage": sys.argv[1]}))' "$message" 2>/dev/null; then
    return 0
  fi
  # Zonder python3 de JSON zelf escapen.
  message=${message//\\/\\\\}
  message=${message//\"/\\\"}
  message=${message//$'\t'/\\t}
  message=${message//$'\r'/}
  message=${message//$'\n'/\\n}
  printf '{"systemMessage": "%s"}\n' "$message"
}

if [ -n "${CLAUDE_PROJECT_DIR:-}" ]; then
  cd "$CLAUDE_PROJECT_DIR" 2>/dev/null || exit 0
fi
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
cd "$ROOT" || exit 0

session="$(field session_id)"
session="${session//[^A-Za-z0-9_-]/_}"
[ -n "$session" ] || session="onbekend"
state_dir="${AGENT_STOP_STATE_DIR:-$ROOT/.build/agent-stop}"
max="${AGENT_STOP_MAX:-3}"
counter="$state_dir/$session"
baseline="$state_dir/$session.base"

# Alle niet-gecommitte paden: gewijzigd, gestaged of nieuw, één per regel als
# "<hash><tab><pad>". De hash is de inhoud zoals hij nu op schijf staat.
snapshot() {
  {
    git -c core.quotePath=false diff -z --name-only HEAD 2>/dev/null
    git -c core.quotePath=false ls-files -z --others --exclude-standard 2>/dev/null
  } | sort -zu | while IFS= read -r -d '' path; do
    [ -f "$path" ] || continue
    printf '%s\t%s\n' "$(git hash-object -- "$path" 2>/dev/null)" "$path"
  done
}

# Gegenereerde bestanden: dezelfde patronen die scripts/ci_checks.sh en
# analysis_options.yaml uitsluiten, plus de Flutter-registranten en de
# API-types van pleya_web.
is_generated() {
  case "$1" in
    *.g.dart|*.freezed.dart) return 0 ;;
    */generated_plugin_registrant.*|*/generated_plugins.cmake) return 0 ;;
    */GeneratedPluginRegistrant.*) return 0 ;;
    pleya_web/src/lib/api/schema.d.ts) return 0 ;;
  esac
  return 1
}

if [ "$mode" = "baseline" ]; then
  # Lukt schrijven niet, dan geen momentopname: de stop controleert dan alle
  # niet-gecommitte paden. Geen fout naar Claude Code.
  { mkdir -p "$state_dir" && snapshot >"$baseline"; } 2>/dev/null
  exit 0
fi

# Een gewone stop opent een nieuwe ronde; alleen een stop direct na een
# terugzending telt door.
active="$(field stop_hook_active)"
if [ "$active" != "true" ]; then
  rm -f "$counter"
fi

# Paden die sinds de momentopname nieuw of anders zijn, buiten docs/ en
# zonder Markdown.
changed=()
while IFS= read -r line; do
  [ -n "$line" ] || continue
  path="${line#*$'\t'}"
  case "$path" in
    docs/*|*.md) continue ;;
  esac
  if [ -f "$baseline" ] && grep -Fxq -- "$line" "$baseline"; then
    continue
  fi
  changed+=("$path")
done < <(snapshot)

if [ ${#changed[@]} -eq 0 ]; then
  rm -f "$counter"
  exit 0
fi

problems=()

# 1. Witruimte en conflictmarkeringen in gevolgde bestanden.
tracked=()
for path in "${changed[@]}"; do
  is_generated "$path" && continue
  git ls-files --error-unmatch -- "$path" >/dev/null 2>&1 && tracked+=("$path")
done
if [ ${#tracked[@]} -gt 0 ]; then
  if ! out="$(git diff HEAD --check -- "${tracked[@]}" 2>&1)"; then
    problems+=("git diff --check:"$'\n'"$(printf '%s\n' "$out" | head -20)")
  fi
fi

# 2. Conflictmarkeringen in nieuwe bestanden (git diff --check ziet die niet)
#    en in gegenereerde bestanden (die stap 1 overslaat).
markers=()
for path in "${changed[@]}"; do
  if ! is_generated "$path"; then
    git ls-files --error-unmatch -- "$path" >/dev/null 2>&1 && continue
  fi
  if grep -Eqs '^(<<<<<<< |>>>>>>> )' -- "$path"; then
    markers+=("$path")
  fi
done
if [ ${#markers[@]} -gt 0 ]; then
  problems+=("conflictmarkering in nieuw of gegenereerd bestand:"$'\n'"$(printf '  %s\n' "${markers[@]}")")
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
stale=()
have_dart=0
command -v dart >/dev/null 2>&1 && have_dart=1
if [ ${#dart_files[@]} -gt 0 ]; then
  if [ "$have_dart" -eq 1 ]; then
    if ! out="$(dart format --output=none --set-exit-if-changed "${dart_files[@]}" 2>&1)"; then
      problems+=("dart format (draai: dart format <bestand>):"$'\n'"$(printf '%s\n' "$out" | head -20)")
    fi
  else
    format_note="dart ontbreekt: formattering niet gecontroleerd"
  fi

  # 4. Gegenereerde bestanden ouder dan hun gewijzigde bron (zelfde regel als
  #    scripts/ci_checks.sh, maar alleen voor de bronnen die nu gewijzigd zijn).
  for path in "${dart_files[@]}"; do
    case "$path" in lib/*) ;; *) continue ;; esac
    for gen in "${path%.dart}.g.dart" "${path%.dart}.freezed.dart"; do
      if [ -f "$gen" ] && [ "$path" -nt "$gen" ]; then
        stale+=("$path")
        break
      fi
    done
  done
fi
if [ ${#stale[@]} -gt 0 ] && [ "$have_dart" -eq 0 ]; then
  # Zonder dart kan de agent codegen niet draaien: alleen melden.
  format_note="$format_note; gegenereerde code ouder dan de bron, niet te herstellen zonder dart: $(printf '%s ' "${stale[@]}")"
elif [ ${#stale[@]} -gt 0 ]; then
  problems+=("gegenereerde code ouder dan de bron (draai: scripts/codegen.sh):"$'\n'"$(printf '  %s\n' "${stale[@]}")")
fi

if [ ${#problems[@]} -eq 0 ]; then
  rm -f "$counter"
  [ -n "$format_note" ] && emit_message "agent_stop_check: $format_note"
  exit 0
fi

tries=$(( $(cat "$counter" 2>/dev/null || echo 0) + 1 ))
report="$(printf '%s\n\n' "${problems[@]}")"

if ! { mkdir -p "$state_dir" && printf '%s\n' "$tries" >"$counter"; } 2>/dev/null; then
  # Zonder teller kan de hook niet tellen. Hij stuurt alleen terug bij een
  # gewone stop; een stop na een terugzending laat hij door.
  if [ "$active" = "true" ]; then
    emit_message "Stop-hook kon zijn teller niet schrijven ($state_dir) en gaf op. Nog open:"$'\n'"$report"
    exit 0
  fi
fi

if [ "$tries" -ge "$max" ]; then
  rm -f "$counter"
  # Opgeven: de beurt mag eindigen, de gebruiker ziet wat er nog faalt.
  emit_message "Stop-hook gaf op na $tries pogingen. Nog open:"$'\n'"$report"
  exit 0
fi

{
  echo "Stop-hook (poging $tries van $max): deze controles falen op bestanden die in deze beurt veranderden."
  echo "Een bestand telt als geheel: stond er al een fout in die niet van jou is, laat die staan en meld het."
  echo "Los ze op of zeg waarom het niet kan, en sluit daarna af."
  echo
  printf '%s\n' "$report"
} >&2
exit 2
