#!/bin/sh
# zion-pst-init makes /pst/zion, where Zion-Client keeps the board's own
# client.conf and id: user zion, mode 0750, and what is in it stays.
# Changing owners takes root, or fakeroot, which keeps them in memory.
cd "$(dirname "$0")" || exit 2
if [ "$(id -u)" != 0 ]; then
    command -v fakeroot > /dev/null || { echo "  this test needs fakeroot (or root)"; exit 1; }
    exec fakeroot sh ./test-pst-client-dir.sh
fi
FILES=../recipes-core/zion-pst/files
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail() { echo "  $*"; exit 1; }
export ZION_PST="$tmp/pst" ZION_ETC="$tmp/etc" ZION_PST_OWNERS=true
p=$ZION_PST

# No real partition here.
mkdir -p "$tmp/bin" "$tmp/etc" "$p"
printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/mountpoint"; chmod +x "$tmp/bin/mountpoint"
export PATH="$tmp/bin:$PATH"
echo 0123456789abcdef0123456789abcdef > "$tmp/etc/machine-id"
run() { bash $FILES/zion-pst-init.sh > "$tmp/log" 2>&1; }
state() { stat -c %a:%u:%g "$p/zion"; }

echo 'root:x:0:0::/root:/bin/sh' > "$tmp/etc/passwd"
run || fail "boot without user zion failed: $(cat "$tmp/log")"
[ ! -e "$p/zion" ] || fail "/pst/zion made without user zion"

echo 'zion:x:1000:1000::/home/zion:/bin/bash' >> "$tmp/etc/passwd"
run || fail "boot failed: $(cat "$tmp/log")"
[ -d "$p/zion" ] && [ "$(state)" = 750:1000:1000 ] || fail "/pst/zion is missing or wrong"

echo 'server_address = "10.0.0.5"' > "$p/zion/client.conf"
chmod 0700 "$p/zion"; chown 0:0 "$p/zion"
run || fail "second boot failed: $(cat "$tmp/log")"
[ "$(state)" = 750:1000:1000 ] || fail "/pst/zion is not corrected"
grep -q 10.0.0.5 "$p/zion/client.conf" || fail "client.conf is lost"

# The directory is there before the client starts: /pst is set up before
# sysinit.target, which every service waits for.
grep -qx 'After=pst.mount systemd-remount-fs.service' $FILES/zion-pst-init.service || fail "not after /pst"
grep -q '^Before=sysinit.target ' $FILES/zion-pst-init.service || fail "not before sysinit.target"
exit 0
