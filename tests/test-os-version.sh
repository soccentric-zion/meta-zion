#!/bin/sh
# /etc/os-release carries ZION_VERSION, the version the OTA agent compares.
cd "$(dirname "$0")" || exit 2
APPEND=../recipes-core/os-release/os-release.bbappend
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail() { echo "  $*"; exit 1; }

mkdir "$tmp/etc"
sed -n '/^do_install:append() {/,/^}/p' $APPEND | sed -e '1d' -e '$d' \
    -e "s|\${D}|$tmp|g" -e 's|${sysconfdir}|/etc|g' -e 's|${ZION_VERSION}|1.2.3|g' > "$tmp/run.sh"
sh -eu "$tmp/run.sh" || fail "install step failed"
[ "$(. "$tmp/etc/os-release"; echo "$ID $VERSION_ID")" = "zion 1.2.3" ] || fail "wrong VERSION_ID"
grep -q '^ZION_VERSION ??= "[0-9.]*"$' ../conf/layer.conf || fail "no default version"
grep -q 'version = "@@VERSION@@"' ../swupdate/sw-description || fail "package version is not filled in when packing"
exit 0
