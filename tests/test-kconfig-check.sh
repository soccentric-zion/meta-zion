#!/bin/sh
# zion-check-kconfig.sh must fail when the final .config lost an option.
cd "$(dirname "$0")" || exit 2
F=../recipes-kernel/linux/files
CHECK=$F/zion-check-kconfig.sh
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail() { echo "  $*"; exit 1; }

cat "$F"/zion-*.cfg | grep '^CONFIG_' > "$tmp/good"
sh $CHECK "$tmp/good" "$F"/zion-base.cfg "$F"/zion-network.cfg || fail "complete config was rejected"

grep -v '^CONFIG_NF_TABLES_INET=' "$tmp/good" > "$tmp/dropped"
sh $CHECK "$tmp/dropped" "$F"/zion-network.cfg 2> "$tmp/err" && fail "dropped option was accepted"
grep -q 'CONFIG_NF_TABLES_INET=y' "$tmp/err" || fail "the message does not name the option"

sed 's/^CONFIG_WIREGUARD=y/CONFIG_WIREGUARD=m/' "$tmp/good" > "$tmp/module"
sh $CHECK "$tmp/module" "$F"/zion-network.cfg 2>/dev/null && fail "y turned into m was accepted"

echo '# CONFIG_FOO is not set' > "$tmp/off.cfg"
sh $CHECK "$tmp/good" "$tmp/off.cfg" || fail "an absent option was reported as on"
echo 'CONFIG_FOO=y' >> "$tmp/good"
sh $CHECK "$tmp/good" "$tmp/off.cfg" 2>/dev/null && fail "an option that should be off was accepted"
sh $CHECK "$tmp/missing" "$tmp/off.cfg" 2>/dev/null && fail "a missing .config was accepted"
exit 0
