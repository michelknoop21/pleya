#!/usr/bin/env bash
# Bewijst dat scripts/check_release_apk.sh een APK afkeurt waarvan het manifest
# of de back-upregels niet kloppen, en een goede doorlaat.
#
#   scripts/android_backup_apk_test.sh
#
# Bouwt met aapt2 proef-APK's van een paar kB uit de echte regels: geen code,
# geen ondertekening, geen Gradle. Alleen het oordeel over back-up telt hier; de
# andere eisen haalt zo'n proef-APK niet. Vraagt ANDROID_HOME met build-tools en
# een platform, Java en python3.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
[ -n "$sdk" ] || { echo "ANDROID_HOME is niet gezet" >&2; exit 64; }
aapt2="$(find "$sdk/build-tools" -mindepth 2 -maxdepth 2 -name aapt2 | sort -V | tail -1)"
platform="$(find "$sdk/platforms" -mindepth 2 -maxdepth 2 -name android.jar | sort -V | tail -1)"
[ -x "$aapt2" ] && [ -f "$platform" ] || { echo "geen aapt2 of android.jar in $sdk" >&2; exit 64; }

rules="$(cat android/app/src/main/res/xml/data_extraction_rules.xml)"
good_attributes='android:allowBackup="false" android:dataExtractionRules="@xml/data_extraction_rules"'
work="$(mktemp -d)"
trap 'rm -rf "${work:?}"' EXIT
failures=0
number=0

# start: een nieuwe proef-app met de echte regels. Daarna past een geval hem aan.
start() {
  number=$((number + 1))
  app="$work/$number"
  mkdir -p "$app/res/xml"
  attributes="$good_attributes"
  printf '%s\n' "$rules" >"$app/res/xml/data_extraction_rules.xml"
}

# variant <map> <van> <naar>: een regelbestand waarin overal <van> vervangen is.
variant() {
  local changed="${rules//"$2"/"$3"}"
  [ "$changed" != "$rules" ] || { echo "de vervanging van '$2' raakt niets" >&2; exit 1; }
  mkdir -p "$app/res/$1"
  printf '%s\n' "$changed" >"$app/res/$1/data_extraction_rules.xml"
}

# verdict <naam> <verwachte tekst in de uitvoer>
# De paden worden ingekort en de namen weggehaald, zoals een releasebuild kan doen.
verdict() {
  printf '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="nl.example.proef"><application %s/></manifest>\n' \
    "$attributes" >"$app/AndroidManifest.xml"
  "$aapt2" compile --dir "$app/res" -o "$app/res.zip"
  "$aapt2" link -I "$platform" --manifest "$app/AndroidManifest.xml" \
    --min-sdk-version 23 --target-sdk-version 36 -o "$app/lang.apk" "$app/res.zip"
  "$aapt2" optimize --shorten-resource-paths --collapse-resource-names -o "$app/proef.apk" "$app/lang.apk" >/dev/null
  if scripts/check_release_apk.sh "$app/proef.apk" >"$app/log" 2>&1; then
    echo "FOUT  $1: een proef-APK zonder code hoort nooit helemaal goed te zijn"
  elif ! grep -qF -- "$2" "$app/log"; then
    echo "FOUT  $1: '$2' staat niet in de uitvoer"
  else
    echo "ok    $1"
    return 0
  fi
  cat "$app/log"
  failures=$((failures + 1))
}

GOOD="ok    niets van de app in back-up of toesteloverdracht"

start
verdict "de echte regels" "$GOOD"

start
cp -r "$app/res/xml" "$app/res/xml-v31"
verdict "goede variant voor Android 12+" "$GOOD"

start
attributes="${good_attributes/false/true}"
verdict "allowBackup aan" "allowBackup is true"

start
attributes='android:dataExtractionRules="@xml/data_extraction_rules"'
verdict "allowBackup niet gezet" "allowBackup is niet gezet"

start
attributes='android:allowBackup="false"'
verdict "geen regels" "dataExtractionRules is niet gezet"

start
attributes="$good_attributes android:backupAgent=\"nl.example.Agent\""
verdict "eigen backupAgent" "er is een backupAgent ingesteld"

start
printf '<data-extraction-rules/>\n' >"$app/res/xml/data_extraction_rules.xml"
verdict "leeg regelbestand" "<device-transfer> staat er 0 keer in"

for qualifier in v31 land-v33; do
  start
  variant "xml-$qualifier" '<exclude domain="file" path="." />' ''
  verdict "afwijkende variant xml-$qualifier" "<device-transfer> sluit niet uit: file"
done

start
variant xml '<device-transfer>' '<device-transfer><excludes domain="file" path="." />'
verdict "onbekend element" "<device-transfer> bevat een <excludes>"

start
variant xml '<exclude domain="file" path="." />' '<exclude domain="file" path="." requireFlags="x" />'
verdict "extra attribuut" "<exclude> moet precies domain en path hebben"

start
mv "$app/res/xml/data_extraction_rules.xml" "$app/res/xml/anders.xml"
mkdir "$app/res/values"
printf '<resources><item name="data_extraction_rules" type="xml">@xml/anders</item></resources>\n' \
  >"$app/res/values/alias.xml"
verdict "regels via een verwijzing" "geen gewoon XML-bestand"

[ "$failures" -eq 0 ] || { echo "android_backup_apk_test: $failures afwijking(en)"; exit 1; }
echo "android_backup_apk_test: alles klopt"
