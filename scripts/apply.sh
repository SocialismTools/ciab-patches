#!/bin/bash
# Check out upstream at the pinned tag into work/opencloud and apply patches/opencloud/*.patch in order.
# Only OpenCloud's server has patches so far; add a loop when a second component gets one.
set -euo pipefail
cd "$(dirname "$0")/.."
source upstream.env
rm -rf work/opencloud
git clone -q --filter=blob:none --branch "$OPENCLOUD_TAG" "$OPENCLOUD_REPO" work/opencloud 2>/dev/null
shopt -s nullglob
patches=(patches/opencloud/*.patch)
[ ${#patches[@]} = 0 ] && exit 0
git -C work/opencloud -c user.name=ciab-patches -c user.email=ciab-patches@users.noreply.github.com \
  am -q --3way "${patches[@]/#/$PWD/}"
