#!/bin/bash
# Smoke test of a built image: it reports a fork version, starts, and serves the web app.
#   tests/smoke.sh <image>
set -euo pipefail
image=$1
# `version` also lists running services and exits non-zero when none are up; only the first lines matter.
version=$(docker run --rm "$image" version 2>&1 || true)
echo "$version" | head -3
echo "$version" | grep -q '^Version: .*+fork\.'
docker rm -f ciab-smoke >/dev/null 2>&1 || true
docker run -d --name ciab-smoke -p 9200:9200 \
  -e OC_INSECURE=true -e OC_URL=https://localhost:9200 -e PROXY_HTTP_ADDR=0.0.0.0:9200 \
  --entrypoint /bin/sh "$image" -c 'opencloud init --insecure true >/dev/null && exec opencloud server' >/dev/null
trap 'docker logs --tail 30 ciab-smoke; docker rm -f ciab-smoke >/dev/null' EXIT
curl -ksSf --retry 30 --retry-delay 2 --retry-all-errors -o /dev/null https://localhost:9200/
# the sign-in service registers a moment after the front page starts answering
curl -ksSf --retry 30 --retry-delay 2 --retry-all-errors https://localhost:9200/.well-known/openid-configuration | grep -q issuer
trap 'docker rm -f ciab-smoke >/dev/null' EXIT
echo "smoke: ok"
