#!/bin/sh
# The AuthorizedKeysCommand helper prints keys only for a plain user name.
cd "$(dirname "$0")" || exit 2
SCRIPT=../recipes-connectivity/openssh/files/zion-authorized-keys
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail() { echo "  $*"; exit 1; }
export ZION_AUTHORIZED_KEYS_DIR="$tmp/keys"
mkdir -p "$tmp/keys/dir"
echo "ssh-ed25519 AAAA zion" > "$tmp/keys/zion"
echo "ssh-ed25519 AAAA outside" > "$tmp/outside"
for n in root Zion a.b -n; do echo "ssh-ed25519 AAAA bad" > "$tmp/keys/$n"; done
long=$(printf 'a%.0s' $(seq 33)); echo bad > "$tmp/keys/$long"
ln -s "$tmp/outside" "$tmp/keys/link"

[ "$(sh $SCRIPT zion)" = "ssh-ed25519 AAAA zion" ] || fail "no key for zion"
for n in root Zion a.b -n ../outside "$tmp/outside" '' '*' 'zion x' 'zion
x' dir link nobody "$long"; do
    out=$(sh $SCRIPT "$n") || fail "'$n': exit status is not 0"
    [ -z "$out" ] || fail "'$n' printed: $out"
done
[ -z "$(sh $SCRIPT)" ] && [ -z "$(sh $SCRIPT zion extra)" ] || fail "wrong argument count accepted"
exit 0
