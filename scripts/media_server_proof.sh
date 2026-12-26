#!/usr/bin/env bash
# Draait test/live/emby_live_test.dart tegen een echte, wegwerpbare Jellyfin of
# Emby met verzonnen media. Alles staat in een tijdelijke map en verdwijnt na
# afloop; er komt geen bestaande server, account of sleutel aan te pas.
#
#   scripts/media_server_proof.sh jellyfin jellyfin/jellyfin:10.10.7
#
# Alleen Linux. De server luistert alleen op deze machine (127.0.0.1:8096).
# Gebruikt door .github/workflows/media-server-proof.yml, die de versies kiest.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND="${1:?gebruik: media_server_proof.sh <jellyfin|emby> <image>}"
IMAGE="${2:?gebruik: media_server_proof.sh <jellyfin|emby> <image>}"
URL="http://127.0.0.1:8096"
NAME="pleya-media-server-proof"

# Nooit tegen iets dat hier al draaide: de test schrijft naar de server.
if curl -s -o /dev/null --max-time 5 "$URL"; then
  echo "Er luistert al iets op $URL; gestopt." >&2
  exit 1
fi

"$ROOT/scripts/docker_pull.sh" "$IMAGE"

WORK="$(mktemp -d)"
cleanup() {
  local rc=$?
  if [ "$rc" != 0 ]; then docker logs --tail 40 "$NAME" 2>&1 || true; fi
  docker rm -f "$NAME" > /dev/null 2>&1 || true
  # De server schrijft als root; zonder dit blijft de map op een runner staan.
  rm -rf "$WORK" 2> /dev/null || sudo rm -rf "$WORK" || true
}

trap cleanup EXIT

# Een opname van acht minuten (lang genoeg voor Verder kijken) met twee
# geluidssporen en een ingebouwde ondertitel; alle titels zijn hetzelfde
# bestand. Boven de laagste kwaliteit (320 kbit/s), anders hoeft er bij het
# omzetten niets te gebeuren.
printf '1\n00:00:01,000 --> 00:00:05,000\nProef voor Jellyfin en Emby\n' > "$WORK/sub.srt"
ffmpeg -v error -f lavfi -i "testsrc=size=320x180:rate=5:duration=480" \
  -f lavfi -i "sine=frequency=440:duration=480" -f lavfi -i "sine=frequency=660:duration=480" -i "$WORK/sub.srt" \
  -map 0:v -map 1:a -map 2:a -map 3:s -c:v libx264 -preset ultrafast -pix_fmt yuv420p -g 25 \
  -b:v 500k -minrate 500k -maxrate 500k -bufsize 1000k -x264-params nal-hrd=cbr -c:a aac -b:a 32k -c:s srt \
  -metadata:s:a:0 language=eng -metadata:s:a:1 language=nld -metadata:s:s:0 language=eng "$WORK/video.mkv"
for film in "Bunny Bos (2019)" "Citroen Straat (2020)" "Duin en Dal (2021)"; do
  mkdir -p "$WORK/media/films/$film"
  ln "$WORK/video.mkv" "$WORK/media/films/$film/$film.mkv"
  echo "<movie><title>${film% (*}</title><year>${film: -5:4}</year></movie>" > "$WORK/media/films/$film/movie.nfo"
done
cp "$WORK/sub.srt" "$WORK/media/films/Bunny Bos (2019)/Bunny Bos (2019).nl.srt"
for serie in 1 2 3; do
  dir="$WORK/media/series/Proefserie $serie (2020)/Season 01"
  mkdir -p "$dir"
  echo "<tvshow><title>Proefserie $serie</title><year>2020</year></tvshow>" > "$dir/../tvshow.nfo"
  for deel in 1 2; do ln "$WORK/video.mkv" "$dir/Proefserie $serie S01E0$deel.mkv"; done
done
mkdir -p "$WORK/config" "$WORK/cache"
chmod -R a+rwX "$WORK"

docker run -d --name "$NAME" -p 127.0.0.1:8096:8096 \
  -v "$WORK/config:/config" -v "$WORK/cache:/cache" -v "$WORK/media:/media:ro" "$IMAGE" > /dev/null
python3 "$ROOT/scripts/media_server_proof_setup.py" "$BACKEND" "$URL"

cd "$ROOT"
PLEYA_EMBY_URL="$URL" PLEYA_EMBY_USER=proef PLEYA_EMBY_PASSWORD=proef \
  PLEYA_LIVE_EXPECT="$BACKEND" PLEYA_LIVE_SEEDED=1 PLEYA_LIVE_MEDIA="$WORK/media" \
  flutter test --no-pub --reporter expanded test/live/emby_live_test.dart
