#!/usr/bin/env bash
# Promote an image to production: back up, switch, check, roll back if the check fails.
# Needs a person's go-ahead every time (see AGENTS.md).
#
#   CIAB_PROD_SSH=root@host scripts/promote.sh ghcr.io/socialismtools/opencloud:<tag>
#   CIAB_PROD_SSH=root@host scripts/promote.sh --rehearse-rollback <image>   # fails the check on purpose
set -euo pipefail

rehearse=
[ "${1:-}" = --rehearse-rollback ] && { rehearse=1; shift; }
image=${1:?usage: promote.sh [--rehearse-rollback] <image>}
: "${CIAB_PROD_SSH:?set CIAB_PROD_SSH to the production server, e.g. root@host}"
url=${CIAB_PROD_URL:-https://opencloud.cloud.ian.gay}

ssh "$CIAB_PROD_SSH" bash -s -- "$image" "$url" "$rehearse" <<'REMOTE'
set -euo pipefail
image=$1 url=$2 rehearse=${3:-}
stamp=$(date -u +%Y%m%d-%H%M%S)
yml=/srv/opencloud-local/local.yml
vols=/var/lib/docker/volumes
backup=/srv/backups/opencloud-$stamp
attrs() { getfattr -R -d -m - "$1" 2>/dev/null | grep -c "^user\." || true; }
cd /srv/opencloud
compose() { docker compose "$@" 2> >(grep -v 'variable is not set' >&2); }

docker pull -q "$image"                      # before any downtime
command -v getfattr >/dev/null || { echo "install the attr package on the server first" >&2; exit 1; }
mkdir -p "$backup"
cp -p "$yml" "$yml.bak-$stamp"

# Only the opencloud container mounts these two volumes, so stopping it gives a consistent copy.
compose stop opencloud
# OpenCloud keeps file metadata in extended attributes and ACLs. A plain tar drops them and the
# restored data is unusable, so copy with cp -a and prove the attributes came along.
for v in opencloud_opencloud-data opencloud_opencloud-config; do
  cp -a "$vols/$v/_data" "$backup/$v"
  [ "$(attrs "$vols/$v/_data")" = "$(attrs "$backup/$v")" ] || {
    echo "backup of $v lost file attributes; nothing was changed" >&2; compose start opencloud; exit 1; }
done
echo "backup: $backup ($(attrs "$backup/opencloud_opencloud-data") attributes)"

rollback() {
  echo "ROLLING BACK: $1" >&2
  compose stop opencloud
  for v in opencloud_opencloud-data opencloud_opencloud-config; do
    mv "$vols/$v/_data" "$vols/$v/_data.failed-$stamp"   # kept for inspection, never deleted
    cp -a "$backup/$v" "$vols/$v/_data"
  done
  cp -p "$yml.bak-$stamp" "$yml"
  compose up -d opencloud
  exit 1
}

# ponytail: rewrites the first service-level `image:` line, which is opencloud's.
# The check below catches it if local.yml is ever reordered.
sed -i -E "0,/^    image: .*/s||    image: $image|" "$yml"
compose config --images | grep -Fxq "$image" || rollback "local.yml does not name $image"
compose up -d opencloud || rollback "container did not start"

ok=
for _ in $(seq 40); do
  sleep 3
  [ "$(docker inspect -f '{{.Config.Image}} {{.State.Running}}' opencloud-opencloud-1)" = "$image true" ] || continue
  curl -fsS -o /dev/null "$url/" || continue
  # the editor has registered with OpenCloud again
  curl -fsS "$url/app/list" | grep -q '"app_providers":\[{' || continue
  ok=1; break
done
[ -n "$rehearse" ] && rollback "rehearsal"
[ -n "$ok" ] || rollback "check failed after 2 minutes"

docker exec opencloud-opencloud-1 opencloud version 2>&1 | grep '^Version:' || true
echo "promoted: $image"
REMOTE
