#!/usr/bin/env bash
# Haal images op voordat een controle ze nodig heeft, met een paar pogingen.
#
#   scripts/docker_pull.sh python:3.12-slim [image ...]
#
# Docker Hub weigert soms even een token of een laag. Zonder dit script viel de
# controle daarop om, met een fout die op een kapot contract leek. Alleen het
# ophalen wordt herhaald; wat daarna met de image draait, draait een keer.
# Een image die er lokaal al staat wordt niet opnieuw opgehaald.
#
# DOCKER_PULL_WAITS: de pauzes in seconden tussen de pogingen.
set -uo pipefail

read -r -a waits <<< "${DOCKER_PULL_WAITS-5 15 30 60}"
attempts=$((${#waits[@]} + 1))
[ $# -gt 0 ] || { echo "gebruik: docker_pull.sh <image> [image ...]" >&2; exit 2; }

pull() {
  local image="$1" try
  if docker image inspect "$image" > /dev/null 2>&1; then
    echo "$image staat er al" >&2
    return 0
  fi
  for ((try = 1; try <= attempts; try++)); do
    if docker pull --quiet "$image" >&2; then return 0; fi
    if ((try < attempts)); then
      echo "Ophalen van $image mislukt (poging $try van $attempts); opnieuw over ${waits[try - 1]} s" >&2
      sleep "${waits[try - 1]}"
    fi
  done
  local message="Image $image is na $attempts pogingen niet opgehaald. De controle zelf heeft niet gedraaid."
  if [ -n "${GITHUB_ACTIONS:-}" ]; then echo "::error title=Image niet opgehaald::$message"; fi
  echo "$message De fout van Docker staat hierboven." >&2
  return 1
}

for image in "$@"; do
  pull "$image" || exit 1
done
