#!/usr/bin/env bash
# Bewijst dat een Android-release zonder bruikbare sleutel stopt, en dat al het
# andere geen sleutel nodig heeft (android/app/build.gradle.kts).
#
#   scripts/android_signing_gate_test.sh
#
# Draait in CI in `Android Release APK`, vóór de wegwerpsleutel er is. Bouwt
# niets: elke run stopt op de fout of is een `--dry-run`. Weigert te draaien als
# android/key.properties al bestaat, zodat een echte sleutel nooit geraakt wordt.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

props=android/key.properties
if [ -e "$props" ] || [ -L "$props" ]; then
  echo "$props bestaat al; deze test schrijft dat bestand zelf en stopt hier." >&2
  exit 64
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"; rm -f "$props"' EXIT
log="$work/log.txt"
failures=0

gradle() { (cd android && ./gradlew --console=plain "$@"); }

# must_stop <naam> <verwachte melding> <commando...>
must_stop() {
  local name="$1" want="$2"
  shift 2
  if "$@" >"$log" 2>&1; then
    echo "FOUT  $name: de build stopte niet"
  elif ! grep -qF "Release build stopped: $want" "$log"; then
    echo "FOUT  $name: gestopt, maar niet op '$want'"
  else
    echo "ok    $name: $(grep -m1 -oF "Release build stopped: $want" "$log")"
    return 0
  fi
  tail -40 "$log"
  failures=$((failures + 1))
}

must_pass() {
  local name="$1"
  shift
  if "$@" >"$log" 2>&1; then
    echo "ok    $name"
  else
    echo "FOUT  $name: vraagt om een sleutel of faalt anders"
    tail -40 "$log"
    failures=$((failures + 1))
  fi
}

# Eerst de echte route; die zet ook de Gradle-wrapper neer.
must_stop "flutter build apk, geen key.properties" "android/key.properties is missing" \
  flutter build apk --release
must_stop "app bundle, geen key.properties" "android/key.properties is missing" \
  gradle :app:bundleRelease --dry-run
must_pass "debug-APK zonder sleutel" gradle :app:assembleDebug --dry-run
must_pass "unittests zonder sleutel, ook de releasevariant" \
  gradle :app:testDebugUnitTest :app:testReleaseUnitTest --dry-run

# Wat build.yml schrijft als de secrets leeg zijn.
printf 'storePassword=\nkeyPassword=\nkeyAlias=\nstoreFile=upload-keystore.jks\n' >"$props"
must_stop "lege secrets" "android/key.properties has no value for storePassword, keyAlias, keyPassword" \
  gradle :app:assembleRelease --dry-run

printf 'storePassword=x\nkeyPassword=x\nkeyAlias=x\nstoreFile=%s\n' "$work/weg.jks" >"$props"
must_stop "keystore ontbreekt" "the keystore $work/weg.jks is missing or empty" \
  gradle :app:assembleRelease --dry-run

: >"$work/leeg.jks"
printf 'storePassword=x\nkeyPassword=x\nkeyAlias=x\nstoreFile=%s\n' "$work/leeg.jks" >"$props"
must_stop "keystore is leeg" "the keystore $work/leeg.jks is missing or empty" \
  gradle :app:assembleRelease --dry-run

if [ "$failures" -gt 0 ]; then
  echo "android_signing_gate_test: $failures afwijking(en)"
  exit 1
fi
echo "android_signing_gate_test: alles klopt"
