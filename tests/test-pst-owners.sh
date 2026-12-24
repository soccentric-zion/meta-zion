#!/bin/sh
# Files on /pst with the owner numbers of an older image go back to their
# service; a correct /pst is not touched and links are not followed.
# Changing owners takes root, or fakeroot, which keeps them in memory.
cd "$(dirname "$0")" || exit 2
if [ "$(id -u)" != 0 ]; then
    command -v fakeroot > /dev/null || { echo "  this test needs fakeroot (or root)"; exit 1; }
    exec fakeroot sh ./test-pst-owners.sh
fi
SCRIPT=../recipes-core/zion-pst/files/zion-pst-owners.sh
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail() { echo "  $*"; exit 1; }
export ZION_PST="$tmp/pst" ZION_ETC="$tmp/etc"
p=$ZION_PST
run() { bash $SCRIPT > "$tmp/log" 2>&1; }
owner() { stat -c %u:%g "$1"; }

mkdir -p "$tmp/etc" "$p/state/networkd/sub" "$p/state/logs" "$p/state/other" "$p/system" "$p/webconfig/spool" "$p/ssh" "$p/backup"
cat > "$tmp/etc/passwd" <<'END'
root:x:0:0::/root:/bin/sh
webconfig:x:703:703::/pst/webconfig:/usr/sbin/nologin
instr-istate:x:710:700::/var/empty:/sbin/nologin
instr-networkd:x:711:700::/var/empty:/sbin/nologin
instr-logmanager:x:716:700::/var/empty:/sbin/nologin
END
printf 'root:x:0:\ninstr:x:700:\nwebconfig:x:703:instr-istate\n' > "$tmp/etc/group"
echo secret > "$tmp/outside"; chown 5:5 "$tmp/outside"
for f in state/networkd/wg0.key state/networkd/sub/x "state/logs/a b" system/hq webconfig/config.db webconfig/spool/1 ssh/key backup/b; do
    echo x > "$p/$f"; chmod 0600 "$p/$f"
done
ln -s "$tmp/outside" "$p/webconfig/link"
echo x > "$p/state/other/f"; chown 42:42 "$p/state/other/f"

# The numbers of an older image; what belongs to webconfig now was another's.
chown -R 990:988 "$p/state/networkd"; chown -R 985:988 "$p/state/logs" "$p/system" "$p/backup"
chown -Rh 980:987 "$p/webconfig"; chown 711:700 "$p/webconfig/config.db"
run || fail "repair failed: $(cat "$tmp/log")"
[ "$(owner "$p/state")" = 0:700 ] || fail "state"
for f in state/networkd state/networkd/wg0.key state/networkd/sub/x; do [ "$(owner "$p/$f")" = 711:700 ] || fail "$f"; done
[ "$(owner "$p/state/logs/a b")" = 716:700 ] || fail "logs"
[ "$(owner "$p/system/hq")" = 710:700 ] || fail "system"
for f in webconfig webconfig/config.db webconfig/spool/1 webconfig/link; do [ "$(owner "$p/$f")" = 703:703 ] || fail "$f"; done
[ "$(owner "$p/ssh/key")" = 0:0 ] || fail "ssh"
[ "$(stat -c %a "$p/webconfig/config.db")" = 600 ] || fail "the mode changed"
[ "$(owner "$tmp/outside")" = 5:5 ] || fail "a link was followed"
[ "$(owner "$p/state/other/f")" = 42:42 ] || fail "an unknown directory was changed"
[ "$(owner "$p/backup/b")" = 985:988 ] || fail "files of a service that this image lacks were changed"

# Nothing to do: not even the change time moves.
find "$p" -printf '%p %C@ %U:%G\n' | sort > "$tmp/before"; sleep 0.1
run || fail "second run failed"
find "$p" -printf '%p %C@ %U:%G\n' | sort | cmp -s - "$tmp/before" || fail "a correct /pst was touched"
[ ! -s "$tmp/log" ] || fail "a correct /pst was reported: $(cat "$tmp/log")"

# A power cut in the middle: the next boot does the rest.
chown 990:988 "$p/state/networkd/sub/x"; run
[ "$(owner "$p/state/networkd/sub/x")" = 711:700 ] || fail "a half-done repair is not finished"

# A second name of a file, and a link in place of a directory.
chown 0:0 "$p/ssh/key"; ln "$p/ssh/key" "$p/webconfig/stolen"
mv "$p/system" "$p/system.real"; ln -s "$p/ssh" "$p/system"
run; [ "$(owner "$p/ssh/key")" = 0:0 ] || fail "a hard link or linked directory gave a key away"
exit 0
