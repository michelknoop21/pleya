#!/usr/bin/env bash
# bouw.sh <uitmap> <json met extra CSP-bronnen>
set -euo pipefail
cd "$(dirname "$0")/app"
export PATH=/opt/node24/bin:$PATH
B2P_UIT="$1" B2P_CSP_EXTRA="${2:-{\}}" npx vite build > "../uit/bouw-$1.txt" 2>&1 || { tail -20 "../uit/bouw-$1.txt"; exit 1; }
printf '%s\n' "${2:-{\}}" > "../uit/csp-extra-$1.json"
grep -o 'http-equiv="content-security-policy" content="[^"]*"' "$1/index.html" | sed 's/&#39;/'"'"'/g' | tee "../uit/csp-$1.txt"
