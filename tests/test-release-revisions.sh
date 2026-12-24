#!/bin/sh
# The pin script against real local repositories: all components are pinned,
# and nothing is written when one is missing. No recipe may use AUTOREV itself.
cd "$(dirname "$0")" || exit 2
SCRIPT=../scripts/pin-release-revisions.sh
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail() { echo "  $*"; exit 1; }
export ZION_GIT_BASE="$tmp"
names=$(sed -n 's/^ZION_SRCREV_\([a-z_]*\) ?=.*/\1/p' ../conf/zion-revisions.inc)

for r in APU Client Configuration HAL Instrumentation OTA-Agent RPU; do
    git init -q -b master "$tmp/Zion-$r.git"
    git -C "$tmp/Zion-$r.git" -c user.name=t -c user.email=t@localhost commit -q --allow-empty -m "$r"
done
sh $SCRIPT "$tmp/out.inc" > /dev/null || fail "script failed"
for n in $names; do
    grep -qxE "ZION_SRCREV_$n = \"[0-9a-f]{40}\"" "$tmp/out.inc" || fail "$n is not pinned"
done
[ "$(grep -c '^ZION_SRCREV_' "$tmp/out.inc")" = "$(echo "$names" | wc -l)" ] || fail "names differ from zion-revisions.inc"
grep -q "ZION_SRCREV_hal = \"$(git -C "$tmp/Zion-HAL.git" rev-parse master)\"" "$tmp/out.inc" || fail "wrong commit for hal"

before=$(cat "$tmp/out.inc")
rm -rf "$tmp/Zion-RPU.git"
sh $SCRIPT "$tmp/out.inc" > /dev/null 2>&1 && fail "a missing repository was accepted"
[ "$(cat "$tmp/out.inc")" = "$before" ] || fail "file changed by a failed run"
[ -z "$(ls "$tmp" | grep 'out.inc\.')" ] || fail "temporary file left behind"

found=$(grep -rln 'AUTOREV' .. --include=*.bb --include=*.bbappend --include=*.inc | grep -v '/conf/zion-revisions.inc$')
[ -z "$found" ] || fail "AUTOREV outside conf/zion-revisions.inc: $found"
exit 0
