#!/usr/bin/env bash
# Bouwt elke bundel van de proef. De extra CSP per bundel staat hier en nergens anders.
set -euo pipefail
cd "$(dirname "$0")"
V=http://127.0.0.1:8871
B='"frame-src":["blob:"]'
./bouw.sh build-a  '{}'
./bouw.sh build-c  '{'$B',"base-uri!":["self"],"script-src":["blob:"],"style-src":["blob:"],"style-src-attr":["unsafe-inline"],"style-src-elem":["self","blob:","unsafe-inline"]}'
./bouw.sh build-m1 '{'$B',"base-uri!":["self"],"style-src":["blob:"],"style-src-attr":["unsafe-inline"],"style-src-elem":["self","blob:","unsafe-inline"]}'
./bouw.sh build-m2 '{'$B',"base-uri!":["self"],"script-src":["blob:"],"style-src":["blob:"],"style-src-attr":["unsafe-inline"]}'
./bouw.sh build-m3 '{'$B',"script-src":["blob:"],"style-src":["blob:"],"style-src-attr":["unsafe-inline"],"style-src-elem":["self","blob:","unsafe-inline"]}'
./bouw.sh build-m4 '{'$B',"base-uri!":["self"],"script-src":["blob:"],"style-src":["blob:"],"style-src-elem":["self","blob:","unsafe-inline"]}'
./bouw.sh build-v  '{'$B',"base-uri!":["'$V'"],"script-src":["blob:"],"style-src":["blob:"],"style-src-attr":["unsafe-inline"],"style-src-elem":["self","blob:","unsafe-inline","'$V'"],"connect-src":["'$V'"],"img-src":["'$V'"],"font-src":["'$V'"]}'
