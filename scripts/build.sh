#!/bin/bash
# Build the fork image: upstream at the pinned tag + every patch, on top of upstream's stock image.
#   scripts/build.sh            prints the image name on the last line
set -euo pipefail
cd "$(dirname "$0")/.."
source upstream.env
scripts/apply.sh
src=work/opencloud
fork=fork.$(git rev-parse --short=8 HEAD)
image=ghcr.io/socialismtools/opencloud:${OPENCLOUD_TAG#v}-$fork
# Each patch names the test that proves it in a "Test:" trailer; they run inside the build.
{ grep -h '^Test: ' patches/opencloud/*.patch 2>/dev/null || true; } | cut -d' ' -f2- > $src/.fork-tests.sh
# Build with the same builder images upstream's own Dockerfile names for this release.
node_image=$(sed -n 's/^FROM \(.*\) AS generate$/\1/p' $src/Dockerfile)
go_image=$(sed -n 's/^FROM \(.*\) AS build$/\1/p' $src/Dockerfile)
docker build -f build/opencloud.Dockerfile -t "$image" \
  --build-arg NODE_IMAGE="$node_image" --build-arg GO_IMAGE="$go_image" \
  --build-arg BASE_IMAGE="$OPENCLOUD_IMAGE" --build-arg VERSION="$OPENCLOUD_TAG+$fork" \
  --label org.opencontainers.image.source=https://github.com/SocialismTools/ciab-patches \
  --label org.opencontainers.image.revision="$(git rev-parse HEAD)" $src >&2
echo "$image"
