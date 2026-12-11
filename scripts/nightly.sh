#!/bin/bash
# Nightly update of production's settings and add-ons (opencloud-local/opencloud-nightly.cron runs it):
# moves the server's clone to main and downloads the newest web apps and editor plugins. OpenCloud and
# Euro-Office restart only when opencloud-local/ or an add-on changed, and a failed check puts the old
# commit and add-ons back. A combination that failed the check is not tried again. A new OpenCloud or
# Euro-Office image is never taken here; that goes through promote.sh and its data backup.
# A failure is logged and left in $failed until a run succeeds.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
settings=$repo/opencloud-local
url=${CIAB_PROD_URL:-https://opencloud.cloud.ian.gay}
failed=/var/log/opencloud-nightly.failed
rejected=/var/log/opencloud-nightly.rejected   # settings tree and add-ons that failed the check
backup=/srv/backups/opencloud-local-$(date -u +%Y%m%d-%H%M%S)
cd "${CIAB_COMPOSE_DIR:-/srv/opencloud}"
compose() { docker compose "$@" 2> >(grep -v 'variable is not set' >&2); }
recreate() { compose up -d --no-deps --force-recreate opencloud euro-office; }
log() { echo "$(date -Is) $*"; }
fail() { log "FAILED: $*"; log "$*" > "$failed"; exit 1; }
healthy() {
  for _ in $(seq 40); do
    sleep 3
    curl -fs -o /dev/null "$url/" || continue
    curl -fs "$url/app/list" | grep -q '"app_providers":\[{' && return 0   # the editor registered
  done
  return 1
}
images() { compose config --format json | python3 -Ic 'import json,sys
s = json.load(sys.stdin)["services"]; print(s["opencloud"]["image"], s["euro-office"]["image"])'; }
addons_hash() { (cd "$stage" && find apps euro-office/plugins -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-64); }
# Puts the old commit back, and the old add-ons once they were replaced. Runs in a subshell so set +e stays here.
old= swapped= stage=
undo() (
  set +e
  [ -z "$old" ] || git -C "$repo" reset -q --hard "$old"
  [ -z "$swapped" ] && exit 0
  rm -rf "$settings/apps" "$settings/euro-office/plugins"
  cp -a "$backup/apps" "$settings/apps"
  cp -a "$backup/plugins" "$settings/euro-office/plugins"
  recreate || true   # the containers still hold the replaced folders
)
trap 'line=$LINENO; undo; fail "stopped by an unexpected error on line $line"' ERR
trap '[ -z "$stage" ] || rm -rf "$stage"' EXIT

[ -z "$(git -C "$repo" status --porcelain)" ] || fail "$repo has local changes"
old=$(git -C "$repo" rev-parse HEAD)
running=$(docker inspect -f '{{.Config.Image}}' opencloud-opencloud-1 opencloud-euro-office-1 | paste -sd' ')

git -C "$repo" fetch -q origin main
git -C "$repo" merge -q --ff-only origin/main || fail "the clone could not move to main"
want=$(images)
[ "$want" = "$running" ] || { undo; fail "main names a new image ($want), which a person applies (scripts/promote.sh for OpenCloud)"; }

# Download into a folder of our own: replacing the live plugins folder would leave the running
# Euro-Office with an empty one until its next restart.
mkdir -p /srv/backups
stage=$(mktemp -d /srv/backups/opencloud-nightly.XXXXXX)
python3 -I "$repo/scripts/addons.py" "$stage" > /dev/null || { undo; fail "downloading the add-ons failed"; }

changed=
git -C "$repo" diff --quiet "$old" HEAD -- opencloud-local || changed=1
for a in "$stage"/apps/*/; do
  a=${a%/}; diff -rq "$a" "$settings/apps/${a##*/}" > /dev/null 2>&1 || changed=1
done
diff -rq "$stage/euro-office/plugins" "$settings/euro-office/plugins" > /dev/null 2>&1 || changed=1
if [ -z "$changed" ]; then
  rm -f "$failed"
  log "no changes to restart for (at $(git -C "$repo" log --oneline -1))"
  exit 0
fi

attempt="$(git -C "$repo" rev-parse HEAD:opencloud-local) $(addons_hash)"
[ "$attempt" != "$(cat "$rejected" 2>/dev/null)" ] || {
  undo; fail "main's settings and the newest add-ons already failed the check once; nothing was restarted"; }

mkdir -p "$backup"
cp -a "$settings/apps" "$settings/euro-office/plugins" "$backup/"
swapped=1
for a in "$stage"/apps/*/; do
  a=${a%/}; rm -rf "$settings/apps/${a##*/}"; mv "$a" "$settings/apps/"
done
rm -rf "$settings/euro-office/plugins"
mv "$stage/euro-office/plugins" "$settings/euro-office/plugins"

recreate && healthy && {
  rm -f "$failed" "$rejected"
  log "updated to $(git -C "$repo" log --oneline -1); add-ons before this run are in $backup"
  find /srv/backups -maxdepth 1 -name 'opencloud-local-*' -mtime +30 -exec rm -rf {} +
  exit 0
}
undo
if healthy; then
  echo "$attempt" > "$rejected"
  fail "the check failed, so the old settings and add-ons are back; this combination won't be tried again"
fi
fail "the check failed, and it still fails with the old settings and add-ons back"
