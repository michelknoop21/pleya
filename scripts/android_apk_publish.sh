#!/bin/sh
# Zet een Android-APK klaar voor pleya.app/install en houdt het versiebestand
# dat de app leest gelijk met de APK die de pagina uitdeelt.
#
# Op de Mac:
#   scripts/android_apk_publish.sh voorbereiden <apk> <uitvoermap>
#
# Op de NAS. Het script gaat via stdin mee, zodat er niets hoeft te staan:
#   ssh synology 'sh -s -- klaarzetten 471' < scripts/android_apk_publish.sh
#   ssh synology 'sh -s -- openzetten 471'  < scripts/android_apk_publish.sh
#   ssh synology 'sh -s -- terugzetten'     < scripts/android_apk_publish.sh
#   ssh synology 'sh -s -- controleer'      < scripts/android_apk_publish.sh
#
# De regel die hier geldt: staat er een versiebestand, dan beschrijft het de APK
# die pleya-latest.apk heet. Daarom gaat het versiebestand altijd eerst weg, dan
# wisselt de APK, en pas als die gecontroleerd is komt er een nieuw bestand.
# Stopt het onderweg, dan is er geen versiebestand en meldt de app niets.
# Een kandidaat krijgt nooit een versiebestand op de plek waar de app kijkt.
#
# Het script zoekt de downloadmap zelf op en drukt hem nooit af.
set -eu

PACKAGE=nl.michelknoop.pleya
ROOT="${PLEYA_DOWNLOADS:-/volume1/docker/pleya/downloads}"
INBOX="${PLEYA_INBOX:-/volume1/docker/pleya/inbox}"
LIVE="$ROOT/android-version.json"
LATEST=pleya-latest.apk
PREVIOUS=pleya-vorige

stop() { echo "STOP  $1" >&2; exit 1; }

sha() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}
size() { wc -c <"$1" | tr -d ' '; }

# Leest een versiebestand van dit script in code, name, bytes en digest.
read_version() {
  code="$(sed -n 's/^  "versionCode": \([0-9][0-9]*\),$/\1/p' "$1")"
  name="$(sed -n 's/^  "versionName": "\([0-9.][0-9.]*\)",$/\1/p' "$1")"
  bytes="$(sed -n 's/^  "size": \([0-9][0-9]*\),$/\1/p' "$1")"
  digest="$(sed -n 's/^  "sha256": "\([0-9a-f]\{64\}\)",$/\1/p' "$1")"
  [ -n "$code" ] && [ -n "$name" ] && [ -n "$bytes" ] && [ -n "$digest" ]
}

# write_version <doel>: in een keer op zijn plek, nooit half geschreven.
write_version() {
  now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf '{\n  "versionCode": %s,\n  "versionName": "%s",\n  "size": %s,\n  "sha256": "%s",\n  "published": "%s"\n}\n' \
    "$code" "$name" "$bytes" "$digest" "$now" >"$1.nieuw"
  chmod 644 "$1.nieuw"
  mv -f "$1.nieuw" "$1"
}

# Of <apk> het bestand is dat read_version net las.
matches() { [ "$(size "$1")" = "$bytes" ] && [ "$(sha "$1")" = "$digest" ]; }

# Naar de ene map met de huidige APK. Daarna zijn alle namen kaal, zodat ook
# een foutmelding van mv of ln de map niet noemt.
enter_downloads() {
  found=""
  for file in "$ROOT"/*/"$LATEST"; do
    [ -f "$file" ] || continue
    [ -z "$found" ] || stop "er staat meer dan een $LATEST op de NAS"
    found="$file"
  done
  [ -n "$found" ] || stop "er staat geen $LATEST op de NAS"
  cd "${found%/*}" 2>/dev/null || stop "de downloadmap is niet te openen"
}

build_number() {
  case "${1:-}" in '' | *[!0-9]* | 0*) stop "geef een buildnummer" ;; esac
  candidate="pleya-kandidaat-$1"
}

check() {
  if [ ! -e "$LIVE" ]; then
    echo "geen versiebestand: de app meldt niets"
    return 0
  fi
  read_version "$LIVE" || stop "het versiebestand is niet te lezen"
  matches "$LATEST" || stop "het versiebestand noemt $code, maar dat is niet de APK die er staat"
  echo "ok    versie $name ($code), $bytes bytes, sha256 $digest"
}

prepare() {
  apk="${1:-}"
  out="${2:-}"
  [ -f "$apk" ] && [ -d "$out" ] || stop "gebruik: voorbereiden <apk> <uitvoermap>"
  sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
  [ -n "$sdk" ] || stop "ANDROID_HOME is niet gezet"
  aapt2=""
  for tool in "$sdk"/build-tools/*/aapt2; do [ -x "$tool" ] && aapt2="$tool"; done
  [ -n "$aapt2" ] || stop "geen aapt2 in $sdk/build-tools"
  package="$("$aapt2" dump badging "$apk" | sed -n '/^package: /p')"
  id="$(printf '%s\n' "$package" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")"
  code="$(printf '%s\n' "$package" | sed -n "s/.* versionCode='\([0-9]*\)'.*/\1/p")"
  name="$(printf '%s\n' "$package" | sed -n "s/.* versionName='\([^']*\)'.*/\1/p")"
  [ "$id" = "$PACKAGE" ] || stop "pakket-id is '$id', verwacht $PACKAGE"
  build_number "$code"
  # Zo streng leest de app de naam ook.
  printf '%s\n' "$name" | grep -Eq '^[0-9]{1,4}(\.[0-9]{1,4}){1,3}$' || stop "versienaam '$name' leest de app niet"
  cp "$apk" "$out/$candidate.apk"
  bytes="$(size "$out/$candidate.apk")"
  digest="$(sha "$out/$candidate.apk")"
  write_version "$out/$candidate.json"
  echo "ok    $candidate.apk en .json, versie $name ($code), sha256 $digest"
}

# Van de map waar geupload is naar naast de huidige APK. Geen versiebestand.
stage() {
  build_number "${1:-}"
  enter_downloads
  [ -f "$INBOX/$candidate.apk" ] && [ -f "$INBOX/$candidate.json" ] || stop "$candidate.apk en .json staan niet in de inbox"
  read_version "$INBOX/$candidate.json" || stop "$candidate.json is niet te lezen"
  [ "$code" = "$1" ] || stop "$candidate.json gaat over $code"
  matches "$INBOX/$candidate.apk" || stop "$candidate.apk is niet het bestand dat $candidate.json beschrijft"
  chmod 644 "$INBOX/$candidate.apk" "$INBOX/$candidate.json"
  cp "$INBOX/$candidate.json" "$candidate.json"
  mv -f "$INBOX/$candidate.apk" "$candidate.apk"
  rm -f "$INBOX/$candidate.json"
  echo "ok    $candidate.apk staat klaar; $LATEST en het versiebestand zijn niet aangeraakt"
}

publish() {
  build_number "${1:-}"
  enter_downloads
  if [ -e "$LIVE" ]; then
    read_version "$LIVE" || stop "het huidige versiebestand is niet te lezen"
    [ "$code" -lt "$1" ] || { [ "$code" -eq "$1" ] && [ ! -e "$candidate.apk" ]; } ||
      stop "er staat al $code, en Android installeert alleen een hoger nummer"
  fi
  [ -f "$candidate.json" ] && read_version "$candidate.json" || stop "$candidate.json ontbreekt of is niet te lezen"
  [ "$code" = "$1" ] || stop "$candidate.json gaat over $code"

  if [ -f "$candidate.apk" ]; then
    matches "$candidate.apk" || stop "$candidate.apk is niet het bestand dat $candidate.json beschrijft"
    if [ -e "$LIVE" ]; then cp "$LIVE" "$PREVIOUS.json"; fi
    ln -f "$LATEST" "$PREVIOUS.apk"
    rm -f "$LIVE"
    mv -f "$candidate.apk" "$LATEST"
  else
    # Opnieuw gestart nadat de APK al gewisseld was.
    matches "$LATEST" || stop "$candidate.apk ontbreekt"
    rm -f "$LIVE"
  fi
  matches "$LATEST" || stop "$LATEST klopt niet na het wisselen; er is geen versiebestand, dus de app meldt niets"
  write_version "$LIVE"
  check
}

# De vorige APK weer uitdelen. Wie al bijwerkte houdt de nieuwere versie.
restore() {
  enter_downloads
  [ -f "$PREVIOUS.apk" ] || stop "er is geen $PREVIOUS.apk"
  rm -f "$LIVE"
  ln -f "$LATEST" pleya-teruggetrokken.apk
  mv -f "$PREVIOUS.apk" "$LATEST"
  # Van de eerste APK is nooit een versiebestand gemaakt; dan blijft het weg.
  if [ -f "$PREVIOUS.json" ] && read_version "$PREVIOUS.json" && matches "$LATEST"; then
    write_version "$LIVE"
  fi
  check
}

command="${1:-}"
[ $# -eq 0 ] || shift
case "$command" in
  voorbereiden) prepare "$@" ;;
  klaarzetten) stage "$@" ;;
  openzetten) publish "$@" ;;
  terugzetten) restore ;;
  controleer) enter_downloads; check ;;
  *) sed -n '2,14p' "$0" 2>/dev/null >&2 || true; stop "onbekende opdracht: '$command'" ;;
esac
