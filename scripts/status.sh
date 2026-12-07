#!/bin/bash
# Rewrite the patch list in README.md from the trailers in each patch file.
set -euo pipefail
cd "$(dirname "$0")/.."
t() { sed -n "s/^$2: //p" "$1" | head -1; }
{
  echo '| Patch | What | Status | Upstream |'
  echo '| --- | --- | --- | --- |'
  for p in patches/*/*.patch; do
    [ -e "$p" ] || continue
    echo "| [${p#patches/}]($p) | $(git mailinfo /dev/null /dev/null < "$p" | sed -n 's/^Subject: //p') | $(t "$p" Patch-Status) | $(t "$p" Upstream) |"
  done
} > /tmp/ciab-status.$$
awk -v f=/tmp/ciab-status.$$ '/<!-- patches:end -->/{while((getline l < f)>0) print l; skip=0} !skip{print} /<!-- patches:start -->/{skip=1}' README.md > README.md.new
mv README.md.new README.md; rm /tmp/ciab-status.$$
