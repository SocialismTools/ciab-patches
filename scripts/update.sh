#!/bin/bash
# Move upstream.env to the newest OpenCloud release and drop patches that release already contains.
# Prints the new tag, or nothing when already current. Exit 3 = moved, but a patch no longer applies.
set -euo pipefail
cd "$(dirname "$0")/.."
source upstream.env
latest=$(git ls-remote --tags --refs "$OPENCLOUD_REPO" 'v*' | sed 's|.*refs/tags/||' |
  grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1)
[ "$latest" = "$OPENCLOUD_TAG" ] && exit 0
# ponytail: assumes the highest version is the rolling release and that its stock image carries the
# same number. If not, the build fails at the stock image, which is the signal to pin by hand.
sed -i.bak -e "s|^OPENCLOUD_TAG=.*|OPENCLOUD_TAG=$latest|" \
  -e "s|^\(OPENCLOUD_IMAGE=.*:\).*|\1${latest#v}|" upstream.env && rm upstream.env.bak
rm -rf work/check
git clone -q --filter=blob:none --branch "$latest" "$OPENCLOUD_REPO" work/check 2>/dev/null
shopt -s nullglob
for p in patches/opencloud/*.patch; do
  if git -C work/check apply --reverse --check "$PWD/$p" 2>/dev/null; then
    git rm -q "$p"
    echo "dropped $p: $latest already contains it" >&2
  fi
done
rm -rf work/check
scripts/status.sh
echo "$latest"
scripts/apply.sh >&2 || exit 3
