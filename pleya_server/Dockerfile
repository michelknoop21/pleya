# syntax=docker/dockerfile:1

# Pleya Server.
#
# De runtime is Debian en niet Alpine. Dat was in PS-0 een keuze voor later, en
# die later is nu: hoofdstuk 22 van de architectuur vraagt om een gepinde ffmpeg
# in de image, en de Intel-mediastack die de DS920+ nodig heeft (libva,
# intel-media-driver) is op glibc een pakket en op musl een project.

FROM golang:1.26.12-trixie@sha256:b2c8c53becd3d01a624909c470eb30447fd04bbdd6785b24dfc6ec9842f73045 AS build

WORKDIR /src

# Afhankelijkheden apart, zodat een codewijziging de laag niet ongeldig maakt.
COPY go.mod go.sum ./
RUN go mod download

COPY cmd ./cmd
# internal/web/dist draagt de gebouwde Pleya Web-bundel. Die wordt hier niet
# gebouwd maar meegestuurd: de uitvoer is architectuurloos, dus een tweede
# toolchain in deze image zou hetzelfde resultaat opleveren voor meer tijd en
# meer geheugen, en op de NAS is dat een Celeron. Vullen doet
# pleya_web/scripts/build-into-server.sh, en deploy-nas.sh roept die zelf aan.
COPY internal ./internal

ARG VERSION=dev
ARG TARGETOS=linux
ARG TARGETARCH=amd64

# -tags release maakt de bundel verplicht. internal/web/release.go draagt een
# //go:embed naar dist/index.html, dus een release zonder gebouwde frontend
# faalt hier op de compiler in plaats van stil een lege pagina mee te nemen.
# Dat is acceptatiecriterium 2 van PS-3W, en dezelfde redenering als achter de
# harde ffmpeg-pin verderop.
RUN CGO_ENABLED=0 GOOS=${TARGETOS} GOARCH=${TARGETARCH} \
    go build -trimpath -tags release -ldflags="-s -w -X main.version=${VERSION}" \
    -o /out/pleya-server ./cmd/pleya-server


# pg_dump en psql voor de back-ups (S25). Dezelfde PostgreSQL-versie als de
# database in compose.yaml: een pg_dump moet minstens zo nieuw zijn als de
# server die hij dumpt, en Debian trixie levert versie 17 tegen een database op
# 18. Wel de trixie-variant van die image, want de binaries gebruiken de
# bibliotheken van de runtime hieronder. De database zelf blijft op bookworm:
# een andere glibc kan de sorteervolgorde van bestaande indexen veranderen.
# Verhoog de twee samen. Het PGDG-archief zou een tweede bron met een eigen
# sleutel en eigen pins zijn; deze laag is al gepind en al vertrouwd. Alleen de
# twee binaries en libpq gaan mee, de rest van de image niet.
FROM postgres:18.7-trixie@sha256:5bf055c7e002b432aea71501b03b09c53097f68e4456a87529efb48637fae579 AS pgclient


FROM debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979

# ffmpeg op een exacte versie, want een mediaserver waarvan het gedrag afhangt
# van de ffmpeg van het hostsysteem is niet reproduceerbaar. Dat is dezelfde
# redenering als achter de MPVKit-pin in de app: een tag is een specifieke
# binary, en een zwevende versie wisselt de decoder onder het product vandaan.
#
# De pin is bewust hard. Verdwijnt deze versie van de spiegel omdat er een
# beveiligingsupdate overheen is gegaan, dan faalt de build luid in plaats van
# stil een andere ffmpeg mee te nemen. Bijwerken is dan het bewuste werk dat het
# hoort te zijn: versie hier omhoog, image opnieuw bouwen, afspelen verifiëren.
#
# Alleen het pakket ffmpeg vastzetten is niet genoeg: het eist zijn bibliotheken
# met >=, en daar zitten de decoders in. Staan er twee versies in de bronnen,
# dan installeert apt ze door elkaar. De awk-regel telt daarom alles uit
# bronpakket ffmpeg na en breekt de build af bij een andere versie.
#
# Dit kost fors aan omvang: met alles erin is de image 564 MB, gemeten met
# du -sx / op amd64. Een groot deel daarvan is Mesa, LLVM en z3, die
# Pleya nergens voor gebruikt; ze komen mee via een keten van harde Depends
# (ffprobe -> libavdevice61 -> libgl1 -> ... -> libLLVM-19), dus
# --no-install-recommends verandert er niets aan. Zelf bouwen met
# --disable-avdevice haalt ze eruit; dat is niet gebeurd: PS-8 bleek geen eigen
# ffmpeg-bouw nodig te hebben, want de distributie-ffmpeg kent VAAPI. De
# drivers hieronder (iHD voor nieuwere, i965 voor oudere Intel-GPU's) en
# vainfo voor diagnose komen er alleen bij. Zie DEC-044 en DEC-158.
ARG FFMPEG_VERSION=7:7.1.6-0+deb13u1
RUN apt-get update \
 && apt-get install --no-install-recommends -y \
      ca-certificates \
      "ffmpeg=${FFMPEG_VERSION}" \
      intel-media-va-driver \
      i965-va-driver \
      vainfo \
      libldap2 libgssapi-krb5-2 libzstd1 liblz4-1 libreadline8t64 \
 && rm -rf /var/lib/apt/lists/* \
 && dpkg-query -W -f '${source:Package} ${Version} ${Package}\n' \
      | awk -v v="${FFMPEG_VERSION}" '$1 == "ffmpeg" { n++; if ($2 != v) { print "niet op " v ": " $3 " " $2; bad = 1 } } END { exit bad || n < 2 }' \
 && ffprobe -version | head -1

# De vijf bibliotheken hierboven zijn wat pg_dump, psql en libpq 18 vragen
# bovenop wat de ffmpeg-stack al meebrengt. Ontbreekt er een, dan faalt de
# versieregel hieronder de build in plaats van de eerste back-up op de NAS.
COPY --from=pgclient /usr/lib/postgresql/18/bin/pg_dump /usr/lib/postgresql/18/bin/psql /usr/local/bin/
COPY --from=pgclient /usr/lib/*-linux-gnu/libpq.so.5* /usr/local/lib/
RUN ldconfig && pg_dump --version && psql --version

# Een non-root gebruiker in de image zelf, zodat "docker run" zonder compose
# ook niet als root draait. Compose overschrijft de uid/gid met die van de
# host, want op een NAS bepaalt de eigenaar van de bind mount wie mag lezen.
RUN groupadd --system --gid 1000 pleya \
 && useradd --system --uid 1000 --gid 1000 --no-create-home --shell /usr/sbin/nologin pleya

COPY --from=build /out/pleya-server /usr/local/bin/pleya-server

# De schrijfbare mappen bestaan in de image, zodat een start zonder mounts
# ook werkt. Ze horen los van elkaar gemount te worden: /config is duurzaam en
# is de back-up-eenheid, /cache is herbouwbaar, /transcode is vluchtig, en
# /backups hoort het liefst op een andere schijf dan /config (S25).
RUN mkdir -p /config /cache /transcode /backups /media \
 && chown pleya:pleya /config /cache /transcode /backups

USER 1000:1000
EXPOSE 8080

# De runtime bevat geen curl. Een volledige toolset toevoegen om één GET te doen
# staat niet in verhouding, dus doet de binary het zelf.
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD ["/usr/local/bin/pleya-server", "healthcheck"]

# Exec-vorm, zodat SIGTERM rechtstreeks bij het Go-proces aankomt en niet bij
# een shell die hem opeet.
ENTRYPOINT ["/usr/local/bin/pleya-server"]
