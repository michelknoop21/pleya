#!/usr/bin/env bash
# Controleert een gebouwde universele release-APK zelf, niet de bouwinstellingen.
#
#   scripts/check_release_apk.sh <apk> [sha256-vingerafdruk van het certificaat]
#
# Pakket-id, geen debugbuild, geldige ondertekening (en niet met de
# debugsleutel), niets van de app in back-up of toesteloverdracht, en per
# processortype de Flutter-engine en de app-code. Met een vingerafdruk moet het certificaat precies dat zijn; dubbele punten en
# hoofdletters maken niet uit. Leest alleen; vraagt de Android build-tools
# (ANDROID_HOME), Java en python3.
set -euo pipefail

PACKAGE=nl.michelknoop.pleya
ABIS="arm64-v8a armeabi-v7a x86_64"

apk="${1:?gebruik: $0 <apk> [sha256-vingerafdruk]}"
want_cert="$(printf '%s' "${2:-}" | tr -d ':[:space:]' | tr 'A-F' 'a-f')"
[ -f "$apk" ] || { echo "geen bestand: $apk" >&2; exit 64; }

sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
[ -n "$sdk" ] || { echo "ANDROID_HOME is niet gezet" >&2; exit 64; }
tools="$(find "$sdk/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)"
[ -x "$tools/aapt2" ] && [ -x "$tools/apksigner" ] || { echo "geen aapt2 en apksigner in $sdk/build-tools" >&2; exit 64; }

failures=0
ok() { echo "ok    $1"; }
fail() { echo "FOUT  $1"; failures=$((failures + 1)); }

badging="$("$tools/aapt2" dump badging "$apk")"
name="$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<<"$badging")"
code="$(sed -n "s/^package:.* versionCode='\([^']*\)'.*/\1/p" <<<"$badging")"
if [ "$name" = "$PACKAGE" ]; then ok "pakket-id $name, versiecode $code"; else fail "pakket-id is '$name', verwacht $PACKAGE"; fi
if grep -q '^application-debuggable' <<<"$badging"; then fail "dit is een debugbuild"; else ok "geen debugbuild"; fi

if signing="$("$tools/apksigner" verify --print-certs "$apk" 2>&1)"; then
  cert="$(sed -n 's/.*certificate SHA-256 digest: \([0-9a-f]*\).*/\1/p' <<<"$signing" | sort -u)"
  if grep -q 'CN=Android Debug' <<<"$signing"; then
    fail "ondertekend met een debugsleutel"
  elif ! grep -qE '^[0-9a-f]{64}$' <<<"$cert" || [ "$(wc -l <<<"$cert")" -ne 1 ]; then
    fail "geen eenduidige vingerafdruk: $signing"
  elif [ -n "$want_cert" ] && [ "$cert" != "$want_cert" ]; then
    fail "certificaat is $cert, verwacht $want_cert"
  else
    ok "ondertekend, certificaat $cert"
  fi
else
  fail "niet geldig ondertekend: $signing"
fi

# Uit de APK zelf: een bibliotheek of buildvariant kan de regels uit de bronmap
# vervangen of er een variant naast zetten.
if backup="$("$(dirname "$0")/check_android_backup.py" --apk "$tools/aapt2" "$apk" 2>&1)"; then
  ok "niets van de app in back-up of toesteloverdracht"
else
  fail "back-upregels: $backup"
fi

files="$(unzip -Z1 "$apk")"
for abi in $ABIS; do
  missing=""
  for lib in libflutter.so libapp.so; do
    grep -qxF "lib/$abi/$lib" <<<"$files" || missing="$missing $lib"
  done
  if [ -z "$missing" ]; then ok "$abi"; else fail "$abi mist$missing"; fi
done

[ "$failures" -eq 0 ] || { echo "check_release_apk: $failures afwijking(en)"; exit 1; }
echo "check_release_apk: $(wc -c <"$apk" | tr -d ' ') bytes, alles klopt"
