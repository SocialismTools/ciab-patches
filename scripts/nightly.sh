#!/bin/bash
# Nightly update of production's settings and add-ons (opencloud-local/opencloud-nightly.cron runs it):
# moves the server's clone to main and downloads the newest web apps and editor plugins. OpenCloud and
# Euro-Office restart only when something changed, and a failed check puts the old commit and add-ons
# back. A new OpenCloud image is never taken here; that goes through promote.sh and its data backup.
# A failure is logged and left in $failed until a run succeeds.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
settings=$repo/opencloud-local
url=${CIAB_PROD_URL:-https://opencloud.cloud.ian.gay}
failed=/var/log/opencloud-nightly.failed
backup=/srv/backups/opencloud-local-$(date -u +%Y%m%d-%H%M%S)
cd "${CIAB_COMPOSE_DIR:-/srv/opencloud}"
compose() { docker compose "$@" 2> >(grep -v 'variable is not set' >&2); }
log() { echo "$(date -Is) $*"; }
fail() { log "FAILED: $*"; log "$*" > "$failed"; exit 1; }
trap 'fail "stopped by an unexpected error on line $LINENO"' ERR
healthy() {
  for _ in $(seq 40); do
    sleep 3
    curl -fs -o /dev/null "$url/" || continue
    curl -fs "$url/app/list" | grep -q '"app_providers":\[{' && return 0   # the editor registered
  done
  return 1
}

[ -z "$(git -C "$repo" status --porcelain)" ] || fail "$repo has local changes"
old=$(git -C "$repo" rev-parse HEAD)
running=$(docker inspect -f '{{.Config.Image}}' opencloud-opencloud-1)
image() { compose config --format json | python3 -Ic 'import json,sys; print(json.load(sys.stdin)["services"]["opencloud"]["image"])'; }

git -C "$repo" fetch -q origin main
git -C "$repo" merge -q --ff-only origin/main || fail "the clone could not move to main"
[ "$(image)" = "$running" ] || {
  git -C "$repo" reset -q --hard "$old"; fail "main names a new OpenCloud image; promote it with scripts/promote.sh"; }
mkdir -p "$backup"
cp -a "$settings/apps" "$settings/euro-office/plugins" "$backup/"
python3 -I "$repo/scripts/addons.py" "$settings" > /dev/null || {
  git -C "$repo" reset -q --hard "$old"; fail "downloading the add-ons failed"; }

if [ "$old" = "$(git -C "$repo" rev-parse HEAD)" ] &&
   diff -rq "$backup/apps" "$settings/apps" > /dev/null &&
   diff -rq "$backup/plugins" "$settings/euro-office/plugins" > /dev/null; then
  rm -rf "$backup" "$failed"
  log "no changes"
  exit 0
fi

compose up -d --force-recreate opencloud euro-office && healthy && {
  rm -f "$failed"
  log "updated to $(git -C "$repo" log --oneline -1); add-ons before this run are in $backup"
  find /srv/backups -maxdepth 1 -name 'opencloud-local-*' -mtime +30 -exec rm -rf {} +
  exit 0
}
git -C "$repo" reset -q --hard "$old"
rm -rf "$settings/apps" "$settings/euro-office/plugins"
cp -a "$backup/apps" "$settings/apps"
cp -a "$backup/plugins" "$settings/euro-office/plugins"
compose up -d --force-recreate opencloud euro-office
healthy && fail "the check failed, so the old settings and add-ons are back" ||
  fail "the check failed, and it still fails with the old settings and add-ons back"
