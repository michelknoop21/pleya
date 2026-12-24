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
#   ssh synology 'sh -s -- terugzetten 470' < scripts/android_apk_publish.sh
#   ssh synology 'sh -s -- controleer'      < scripts/android_apk_publish.sh
#
# De eerste keer kent het script het nummer van de APK op de NAS nog niet:
#   openzetten 471 --huidig <versiecode van die APK>
#
# De regel die hier geldt: staat er een versiebestand, dan beschrijft het de APK
# die pleya-latest.apk heet. Daarom gaat het versiebestand altijd eerst weg, dan
# wisselt de APK, en pas als die gecontroleerd is komt er een nieuw bestand.
# Stopt het onderweg, dan is er geen versiebestand en meldt de app niets.
# Een kandidaat krijgt nooit een versiebestand op de plek waar de app kijkt.
#
# Elke APK die uitgedeeld is of wordt staat ook in het archief, buiten de map
# die de site uitdeelt. Daar wordt nooit iets overschreven of verwijderd.
#
# Het script zoekt de downloadmap zelf op en drukt hem nooit af.
set -eu

PACKAGE=nl.michelknoop.pleya
ROOT="${PLEYA_DOWNLOADS:-/volume1/docker/pleya/downloads}"
INBOX="${PLEYA_INBOX:-/volume1/docker/pleya/inbox}"
LIVE="$ROOT/android-version.json"
LATEST=pleya-latest.apk
ARCHIVE="${PLEYA_ARCHIVE:-/volume1/docker/pleya/archief}"

stop() { echo "STOP  $1" >&2; exit 1; }

sha() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}
size() { wc -c <"$1" | tr -d ' '; }

# Leest een versiebestand van dit script in code, name, bytes en digest. Een
# lege naam hoort bij een APK waarvan alleen het nummer is opgegeven.
read_version() {
  code="$(sed -n 's/^  "versionCode": \([0-9][0-9]*\),$/\1/p' "$1")"
  name="$(sed -n 's/^  "versionName": "\([0-9.]*\)",$/\1/p' "$1")"
  bytes="$(sed -n 's/^  "size": \([0-9][0-9]*\),$/\1/p' "$1")"
  digest="$(sed -n 's/^  "sha256": "\([0-9a-f]\{64\}\)",$/\1/p' "$1")"
  [ -n "$code" ] && [ -n "$bytes" ] && [ -n "$digest" ]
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
  read_version "$LIVE" && [ -n "$name" ] || stop "het versiebestand is niet te lezen"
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
  lock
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

# Een run schrijft eerst zijn eigen teken en kijkt dan naar de andere. Zo zien
# twee gelijktijdige runs elkaar altijd; dan stoppen ze desnoods allebei. Een
# teken van een afgebroken run telt niet, want dat proces is er niet meer.
running() {
  if [ -r "/proc/$$/cmdline" ]; then
    # Een hergebruikt procesnummer is iets anders dan dit script.
    { tr '\0' ' ' <"/proc/$1/cmdline"; } 2>/dev/null | grep -Eq '(klaar|open|terug)zetten'
  else
    kill -0 "$1" 2>/dev/null
  fi
}
lock() {
  mkdir -p "$ARCHIVE"
  trap 'rm -f "$ARCHIVE/bezig.$$"' EXIT
  trap 'exit 1' HUP INT TERM
  : >"$ARCHIVE/bezig.$$"
  for mark in "$ARCHIVE"/bezig.*; do
    pid="${mark##*.}"
    [ "$pid" != "$$" ] || continue
    if running "$pid"; then stop "er loopt al een andere run; probeer het straks opnieuw"; fi
  done
}

same_digest() { [ "$(sed -n 's/^  "sha256": "\([0-9a-f]*\)",$/\1/p' "$1")" = "$2" ]; }

# archive <apk> [basisnaam]: bewaart de APK die in code, name, bytes en digest
# staat. Zet label op de naam in het archief. Overschrijft nooit iets.
archive() {
  label="${2:-pleya-$code}"
  short="$(printf %.12s "$digest")"
  if [ -e "$ARCHIVE/$label.apk" ] && [ "$(sha "$ARCHIVE/$label.apk")" != "$digest" ]; then
    label="$label-$short"
  elif [ -e "$ARCHIVE/$label.json" ] && ! same_digest "$ARCHIVE/$label.json" "$digest"; then
    label="$label-$short"
  fi
  if [ -e "$ARCHIVE/$label.apk" ]; then
    matches "$ARCHIVE/$label.apk" || stop "$label.apk in het archief is beschadigd; er is niets gewisseld"
  else
    cp "$1" "$ARCHIVE/$label.nieuw"
    matches "$ARCHIVE/$label.nieuw" || stop "$label.apk kon niet goed bewaard worden; er is niets gewisseld"
    mv "$ARCHIVE/$label.nieuw" "$ARCHIVE/$label.apk"
  fi
  if [ -n "$code" ] && [ ! -e "$ARCHIVE/$label.json" ]; then write_version "$ARCHIVE/$label.json"; fi
}

# Het hoogste nummer dat ooit uitgedeeld is of zou worden, voor zover bekend.
highest() {
  top=""
  for file in "$ARCHIVE"/*.json "$LIVE"; do
    [ -f "$file" ] && read_version "$file" || continue
    if [ -z "$top" ] || [ "$code" -gt "$top" ]; then top="$code"; fi
  done
}

# Zorgt dat de APK die er nu staat in het archief zit voordat er iets wisselt.
# $1 is het nummer dat met --huidig is meegegeven; dat telt alleen als het
# script er zelf geen kent.
keep_current() {
  now_digest="$(sha "$LATEST")"
  for file in "$ARCHIVE"/*.json "$LIVE"; do
    if [ -f "$file" ] && read_version "$file" && [ "$digest" = "$now_digest" ]; then
      archive "$LATEST"
      return 0
    fi
  done
  highest
  bytes="$(size "$LATEST")"
  digest="$now_digest"
  name=""
  code=""
  if [ -z "$top" ]; then
    [ -n "$1" ] || stop "het nummer van de huidige $LATEST is niet bekend. Lees de versiecode uit die APK en geef hem mee: --huidig <nummer>"
    code="$1"
    archive "$LATEST"
  else
    archive "$LATEST" "pleya-onbekend-$(printf %.12s "$digest")"
    echo "let op: de APK die er stond is onbekend en is bewaard als $label.apk"
  fi
}

# serve <naam in het archief>: deelt die APK uit, met zijn versiebestand.
serve() {
  read_version "$ARCHIVE/$1.json" || stop "$1.json in het archief is niet te lezen"
  [ -f "$ARCHIVE/$1.apk" ] || stop "$1.apk is uit het archief opgeruimd"
  cp "$ARCHIVE/$1.apk" "$LATEST.nieuw"
  matches "$LATEST.nieuw" || stop "$1.apk in het archief is beschadigd; er is niets gewisseld"
  chmod 644 "$LATEST.nieuw"
  rm -f "$LIVE"
  mv -f "$LATEST.nieuw" "$LATEST"
  matches "$LATEST" || stop "$LATEST klopt niet na het wisselen; er is geen versiebestand, dus de app meldt niets"
  # Zonder versienaam zou de app het bestand weigeren; dan liever geen.
  if [ -n "$name" ]; then write_version "$LIVE"; fi
  check
}

publish() {
  build_number "${1:-}"
  want="$1"
  current=""
  if [ $# -gt 1 ]; then
    [ "$2" = --huidig ] || stop "onbekende optie: $2"
    current="${3:-}"
    build_number "$current"
    # Voor er iets bewaard wordt: een typefout zou later elke uitgave blokkeren.
    [ "$current" -lt "$want" ] || stop "de huidige APK ($current) moet een lager nummer hebben dan $want"
    candidate="pleya-kandidaat-$want"
  fi
  enter_downloads
  lock
  if [ -f "$candidate.apk" ]; then
    [ -f "$candidate.json" ] && read_version "$candidate.json" && [ -n "$name" ] || stop "$candidate.json ontbreekt of is niet te lezen"
    [ "$code" = "$want" ] || stop "$candidate.json gaat over $code"
    matches "$candidate.apk" || stop "$candidate.apk is niet het bestand dat $candidate.json beschrijft"
  elif [ ! -f "$ARCHIVE/pleya-$want.json" ]; then
    stop "$candidate.apk ontbreekt"
  fi

  keep_current "$current"
  highest
  if [ "$want" -lt "$top" ]; then
    stop "$top is al uitgedeeld, en Android installeert alleen een hoger nummer. Terug naar een oude versie kan met terugzetten"
  fi
  if [ -f "$candidate.apk" ]; then
    read_version "$candidate.json"
    if [ "$want" -eq "$top" ]; then
      # Alleen dezelfde APK nog eens, om een afgebroken run af te maken.
      [ -f "$ARCHIVE/pleya-$want.json" ] && same_digest "$ARCHIVE/pleya-$want.json" "$digest" ||
        stop "$want is al uitgedeeld met een andere inhoud; bouw opnieuw met een hoger nummer"
    fi
    archive "$candidate.apk"
  else
    label="pleya-$want"
  fi
  serve "$label"
  rm -f "$candidate.apk" "$candidate.json"
}

list_archive() {
  echo "in het archief:"
  for file in "$ARCHIVE"/pleya-*.json; do
    [ -f "$file" ] && read_version "$file" || continue
    label="${file##*/pleya-}"
    [ -f "${file%.json}.apk" ] && note="" || note=" (APK opgeruimd)"
    echo "  ${label%.json}  versie ${name:-onbekend}, sha256 $digest$note"
  done
}

# Een eerdere APK weer uitdelen. Wie al bijwerkte houdt de nieuwere versie.
restore() {
  wanted="${1:-}"
  case "$wanted" in
    '' | *[!0-9a-f-]*) list_archive; stop "geef de versie uit het archief die terug moet" ;;
  esac
  enter_downloads
  lock
  [ -f "$ARCHIVE/pleya-$wanted.json" ] || { list_archive; stop "versie $wanted staat niet in het archief"; }
  keep_current ""
  serve "pleya-$wanted"
}

command="${1:-}"
[ $# -eq 0 ] || shift
case "$command" in
  voorbereiden) prepare "$@" ;;
  klaarzetten) stage "$@" ;;
  openzetten) publish "$@" ;;
  terugzetten) restore "$@" ;;
  controleer) enter_downloads; check ;;
  *) sed -n '2,16p' "$0" 2>/dev/null >&2 || true; stop "onbekende opdracht: '$command'" ;;
esac
