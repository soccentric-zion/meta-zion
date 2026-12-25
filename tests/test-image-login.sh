#!/bin/sh
# Runs the login and service policy steps of zion-image.bb on a small rootfs:
# production has no usable password and no SSH, the developer image has both.
# Only the IV&V image also lets the SDK through the firewall.
cd "$(dirname "$0")" || exit 2
IMAGE=../recipes-core/images/zion-image.bb
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail() { echo "  $*"; exit 1; }

# Shell functions of the recipe, with the bitbake variables filled in.
functions() {
    hash=$(sed -n "s/^ZION_SHADOW_HASH = '\(.*\)'/\1/p" $IMAGE)
    lastchg=$(sed -n 's/^ZION_LASTCHG = "\(.*\)"/\1/p' $IMAGE)
    units=$(sed -n '/^ZION_DISABLED_UNITS = /,/^"/p' $IMAGE | sed -e '1d' -e '$d' -e 's/\\\\$//' | tr -s ' \n' ' ')
    echo 'bbfatal() { echo "$*" >&2; exit 1; }'
    for f in zion_user_password zion_developer_login zion_sdk_access zion_service_policy zion_check_services; do
        sed -n "/^$f () {/,/^}/p" $IMAGE
    done | sed -e "s|\${ZION_DISABLED_UNITS}|$units|g" -e "s|\${IMAGE_ROOTFS}|$2|g" -e "s|\${ZION_DEVELOPER_IMAGE}|$1|g" \
        -e "s|\${ZION_SDK_ACCESS}|${3:-0}|g" \
        -e "s|\${ZION_SHADOW_HASH}|$hash|g" -e "s|\${ZION_LASTCHG}|$lastchg|g" \
        -e 's|${nonarch_libdir}|/usr/lib|g' -e 's|${sysconfdir}|/etc|g' -e 's|${datadir}|/usr/share|g'
    echo 'zion_user_password; zion_developer_login; zion_sdk_access; zion_service_policy; zion_check_services'
}

# What an image recipe sets, its own value or that of the files it requires.
setting() { # variable recipe
    v=$(sed -n "s/^$1 *?*= *\"\(.*\)\"/\1/p" "$2" | tail -1)
    for f in $(sed -n 's/^require recipes-core/..\/recipes-core/p' "$2"); do [ -n "$v" ] || v=$(setting "$1" "$f"); done
    echo "$v"
}
images=../recipes-core/images
for i in $images/zion-image*.bb; do
    want=0; [ "$i" != $images/zion-image-ivv.bb ] || want=1
    [ "$(setting ZION_SDK_ACCESS "$i")" = $want ] || fail "$(basename "$i"): ZION_SDK_ACCESS is not $want"
done

# 2 is the IV&V image: a developer image with SDK access.
for n in 0 1 2; do
    dev=$n sdk=0; [ $n != 2 ] || dev=1 sdk=1
    r=$tmp/1.0-r$n    # work directories have dots in their names
    sys=$r/etc/systemd/system lib=$r/usr/lib/systemd/system
    mkdir -p "$r/etc/ssh/sshd_config.d" "$sys/sockets.target.wants" "$sys/multi-user.target.wants" \
        "$lib" "$r/usr/share/instrumentation/defaults/networkd"
    # What the package scripts leave behind.
    for u in sshd.socket rpcbind.socket; do
        touch "$lib/$u"; ln -s "/usr/lib/systemd/system/$u" "$sys/sockets.target.wants/$u"
    done
    ln -s /usr/lib/systemd/system/iptables.service "$sys/multi-user.target.wants/"
    printf 'ssh:\n  enabled: false\nfirewall:\n  enabled: true\n  rules: []\n  masquerade: []\n' \
        > "$r/usr/share/instrumentation/defaults/networkd/config.yaml"
    echo 'zion:x:1000:1000::/home/zion:/bin/bash' > "$r/etc/passwd"
    printf 'root::15069:0:99999:7:::\nzion:!:15069:0:99999:7:::\n' > "$r/etc/shadow"
    functions $dev "$r" $sdk > "$tmp/run.sh"
    sh -eu "$tmp/run.sh" || fail "image steps failed (developer=$dev)"
    grep -q '^root:\*:' "$r/etc/shadow" || fail "root is not locked (developer=$dev)"
done

p=$tmp/1.0-r0 d=$tmp/1.0-r1
preset=usr/lib/systemd/system-preset/10-zion-policy.preset
grep -q '^zion:\*:20000:' $p/etc/shadow || fail "production: zion has a password"
[ ! -e $p/etc/sudoers.d ] || fail "production: sudo rule present"
[ -z "$(ls $p/etc/ssh/sshd_config.d)" ] || fail "production: SSH password login"
fw=usr/share/instrumentation/defaults/networkd/config.yaml
grep -q '^  rules: \[\]$' $p/$fw || fail "production: firewall defaults changed"

want=$(python3 -c 'print(open("'$IMAGE'").read().split("ZION_SHADOW_HASH = \x27")[1].split("\x27")[0])')
grep -qF "zion:$want:20000:" $d/etc/shadow || fail "developer: password not set"
grep -q '^%sudo ' $d/etc/sudoers.d/10-zion-sudo || fail "developer: no sudo"
grep -qx 'PasswordAuthentication yes' $d/etc/ssh/sshd_config.d/10-developer-login.conf || fail "developer: no SSH password"
python3 - $d/$fw <<'END' || fail "developer: SSH is not in the firewall defaults"
import sys, yaml
c = yaml.safe_load(open(sys.argv[1]))
assert c["firewall"]["rules"] == [{"action": "allow", "protocol": "tcp", "ports": "22"}] and c["firewall"]["masquerade"] == []
END

for r in $p $d; do
    for u in sshd.socket iptables.service ip6tables.service rpcbind.socket nfs-server.service; do
        grep -qx "disable $u" $r/$preset || fail "$u is not disabled"
        [ ! -L $r/etc/systemd/system/sockets.target.wants/$u ] && [ ! -L $r/etc/systemd/system/multi-user.target.wants/$u ] ||
            fail "$u is still linked"
    done
done

python3 - $tmp/1.0-r2/$fw <<'END' || fail "IV&V: SSH and the SDK port are not in the firewall defaults"
import sys, yaml
c = yaml.safe_load(open(sys.argv[1]))["firewall"]
assert sorted((r["action"], r["protocol"], r["ports"]) for r in c["rules"]) == [("allow", "tcp", "22"), ("allow", "tcp", "50052")]
assert c["masquerade"] == []
END
! grep -q 50052 $p/$fw $d/$fw || fail "the SDK port is open outside the IV&V image"

# The build stops when something enables SSH after all.
check() { functions 0 $p | sed '$d' > "$tmp/run.sh"; echo zion_check_services >> "$tmp/run.sh"; sh -eu "$tmp/run.sh" > "$tmp/out" 2>&1; }
check || fail "a good production image is refused: $(cat "$tmp/out")"
ln -s /usr/lib/systemd/system/sshd.socket $p/etc/systemd/system/sockets.target.wants/
check && fail "an enabled sshd.socket was accepted"
rm $p/etc/systemd/system/sockets.target.wants/sshd.socket
mkdir $p/usr/lib/systemd/system/multi-user.target.wants
ln -s ../sshd.service $p/usr/lib/systemd/system/multi-user.target.wants/
check && fail "an enabled sshd.service was accepted"
rm $p/usr/lib/systemd/system/multi-user.target.wants/sshd.service
touch $p/usr/lib/systemd/system/zion-developer-ssh.socket
check && fail "developer SSH was accepted in production"
exit 0
