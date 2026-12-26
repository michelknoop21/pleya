# Go staat vast op een patchversie en een digest, net als in
# pleya_server/Dockerfile: een zwevende tag laat de NAS bouwen met wat daar
# toevallig in de cache zit. De versie is gelijk aan die in go.mod, waar CI zijn
# toolchain uit leest; de relayjob in server-web.yml bewaakt dat.
FROM golang:1.27.5-alpine@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY *.go .
RUN CGO_ENABLED=0 go build -ldflags="-s -w" -o /relay .

FROM scratch
COPY --from=build /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/
COPY --from=build /relay /relay
VOLUME /data
EXPOSE 8080
ENV GOMEMLIMIT=64MiB
ENTRYPOINT ["/relay"]
