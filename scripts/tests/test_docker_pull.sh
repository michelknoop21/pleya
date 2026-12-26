#!/usr/bin/env bash
# Test scripts/docker_pull.sh met een nagebootste docker: geen netwerk nodig.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cat > "$work/docker" <<'STUB'
#!/usr/bin/env bash
# FAILS: zo vaak mislukt een pull. LOCAL: deze image staat er al.
echo "$*" >> "$WORK/calls"
case "$1" in
  image) [ "$3" = "${LOCAL:-}" ] ;;
  pull)
    n=$(($(cat "$WORK/pulls" 2> /dev/null || echo 0) + 1))
    echo "$n" > "$WORK/pulls"
    [ "$n" -gt "${FAILS:-0}" ] || { echo "403 Forbidden" >&2; exit 1; } ;;
  run) exit "${RUN_EXIT:-0}" ;;
esac
STUB
chmod +x "$work/docker"
export WORK="$work" PATH="$work:$PATH" DOCKER_PULL_WAITS="0 0 0"
unset GITHUB_ACTIONS

failed=0
# expect <naam> <exitcode> <aantal pulls> <aantal runs> <opdracht...>
expect() {
  local name="$1" want="$2" want_pulls="$3" want_runs="$4"; shift 4
  rm -f "$work/calls" "$work/pulls"; : > "$work/calls"
  "$@" > "$work/out" 2>&1; local rc=$?
  local pulls runs
  pulls="$(grep -c '^pull ' "$work/calls")"; runs="$(grep -c '^run ' "$work/calls")"
  if [ "$rc" = "$want" ] && [ "$pulls" = "$want_pulls" ] && [ "$runs" = "$want_runs" ]; then
    echo "OK    $name"
  else
    echo "FAIL  $name: exit $rc (verwacht $want), $pulls pulls ($want_pulls), $runs runs ($want_runs)"
    sed 's/^/      /' "$work/out"
    failed=1
  fi
}

expect "in een keer goed" 0 1 0 scripts/docker_pull.sh a:1
expect "staat er al" 0 0 0 env LOCAL=a:1 scripts/docker_pull.sh a:1
expect "twee keer mis, dan goed" 0 3 0 env FAILS=2 scripts/docker_pull.sh a:1
expect "blijft mislukken" 1 4 0 env FAILS=99 scripts/docker_pull.sh a:1
grep -q "Image a:1 is na 4 pogingen niet opgehaald" "$work/out" || { echo "FAIL  geen duidelijke fout"; failed=1; }
expect "tweede image ontbreekt" 1 4 0 env LOCAL=a:1 FAILS=99 scripts/docker_pull.sh a:1 b:1
expect "zonder image" 2 0 0 scripts/docker_pull.sh

# De controle zelf: draait een keer, en een rode uitkomst blijft rood.
expect "protocol: groen na een hapering" 0 2 1 env FAILS=1 scripts/check_protocol.sh
expect "protocol: image komt niet" 1 4 0 env FAILS=99 scripts/check_protocol.sh
expect "protocol: rode controle wordt niet herhaald" 7 1 1 env RUN_EXIT=7 scripts/check_protocol.sh
expect "mediaserverproef: image komt niet" 1 4 0 env FAILS=99 scripts/media_server_proof.sh jellyfin a:1
exit "$failed"
