#!/bin/bash
# zion-healthcheck.service under a real systemd, with stand-ins for the daemons.
# Runs itself again as a unit once systemd is up.
if [[ "${1:-}" != inside ]]; then
    cat > /etc/systemd/system/t.service <<-EOF
	[Service]
	Type=oneshot
	ExecStart=/bin/bash /layer/tests/disk/test-health.sh inside
	ExecStopPost=/bin/sh -c 'echo \$EXIT_STATUS > /work/rc; systemctl --force --force poweroff'
	StandardOutput=file:/work/out
	StandardError=inherit
	EOF
    ln -s /etc/systemd/system/t.service /etc/systemd/system/multi-user.target.wants/
    systemctl set-default multi-user.target 2>/dev/null
    systemctl mask systemd-udevd.service systemd-udev-trigger.service 2>/dev/null
    export container=docker
    # systemd wants to be process 1, in namespaces of its own
    timeout 240 unshare --fork --pid --mount --cgroup --mount-proc \
        sh -c 'mount --make-rshared /; mount -t tmpfs tmpfs /run; mount -t cgroup2 none /sys/fs/cgroup; exec /usr/lib/systemd/systemd --log-target=null' > /dev/null 2>&1
    cat /work/out
    [[ "$(cat /work/rc 2>/dev/null)" == 0 ]]
    exit
fi

fail() { echo "  FAILED: $*"; cat /run/zion/health; exit 1; }
ok() { echo "  ok: $*"; }
S=/layer/recipes-core/zion-services/files
D=/run/systemd/system
want() {  # want <pattern> <seconds>
    local i
    for i in $(seq "$2"); do
        grep -Eq "$1" /run/zion/health 2>/dev/null && return 0
        sleep 1
    done
    fail "wanted '$1' within $2 s ($i tries)"
}
never_until() {  # never_until <forbidden> <wanted> <seconds>
    local i
    for i in $(seq "$3"); do
        grep -Eq "$1" /run/zion/health 2>/dev/null && fail "'$1' appeared"
        grep -Eq "$2" /run/zion/health 2>/dev/null && return 0
        sleep 1
    done
    fail "wanted '$2' within $3 s ($i tries)"
}
stand_in() {  # stand_in <unit> <command>
    printf '[Unit]\nStartLimitIntervalSec=0\n[Service]\nExecStart=%s\nRestart=always\nRestartSec=1\n' "$2" > "$D/$1.service"
}

mkdir -p $D/zion-healthcheck.service.d /usr/lib/zion/health.d /pst
install -m 0755 $S/zion-healthcheck.sh /usr/sbin/
cp $S/zion-healthcheck.service $D/
printf '[Service]\nEnvironment=ZION_HEALTH_INTERVAL=2 ZION_HEALTH_GRACE=12 ZION_HEALTH_RECHECK=2 ZION_HAL=/bin/true\n' \
    > $D/zion-healthcheck.service.d/t.conf
truncate -s 32M /work/pst
mke2fs -q -F /work/pst
mount /work/pst /pst || fail "mount"
printf '#!/bin/sh\n[ ! -e /run/istate-late ] || { rm /run/istate-late; exit 3; }\n[ ! -e /run/istate-dead ] || exit 3\n' > /usr/bin/istate_ctrl
chmod +x /usr/bin/istate_ctrl
UNITS=(instr-istate instr-alarms webconfigd zion-ota-agent)
for u in "${UNITS[@]}"; do
    stand_in "$u" "/bin/sleep infinity"
    echo "$u.service" >> /usr/lib/zion/health.d/image.units
done
systemctl daemon-reload

systemctl start zion-healthcheck.service
want '^STARTING: first check is running' 2
want '^STARTING: .*instr-alarms.service is inactive' 8
systemctl start "${UNITS[@]}"
never_until '^FAIL' '^PASS' 10
ok "STARTING, then PASS, never FAIL"

for u in "${UNITS[@]}"; do
    systemctl stop "$u"
    want "^FAIL: .*$u.service is inactive" 12
    systemctl start "$u"
    want '^PASS' 12
done
ok "each stopped daemon turns the verdict to FAIL"

systemctl kill -s KILL webconfigd
for _ in 1 2 3 4 5 6; do
    grep -q '^PASS' /run/zion/health || fail "one restart changed the verdict"
    sleep 1
done
ok "one quick restart is not a FAIL"

stand_in webconfigd '/bin/sh -c "sleep 1; exit 1"'
systemctl daemon-reload
systemctl restart webconfigd
want 'webconfigd.service keeps restarting' 25
stand_in webconfigd "/bin/sleep infinity"
systemctl daemon-reload
systemctl restart webconfigd
want '^PASS' 20
ok "a crash loop is a FAIL"

touch /run/istate-late
for _ in $(seq 10); do [[ -e /run/istate-late ]] || break; sleep 1; done
[[ ! -e /run/istate-late ]] || fail "istate was not asked"
for _ in $(seq 12); do
    grep -q '^PASS' /run/zion/health || fail "one late answer changed the verdict: $(< /run/zion/health)"
    sleep 0.5
done
ok "one late answer of istate is no FAIL"

touch /run/istate-dead
want '^FAIL: istate does not answer' 10
rm /run/istate-dead
want '^PASS' 10
ok "istate not answering"

mount -o remount,ro /pst
want '^FAIL: /pst is not mounted read-write' 10
mount -o remount,rw /pst
want '^PASS' 10
umount /pst
want '^FAIL: /pst' 10
mount /work/pst /pst
want '^PASS' 10
ok "/pst read-only or missing"

mkdir -p /run/count
printf '#!/bin/sh\n[ "$1" != show ] || : > "$(mktemp /run/count/XXXXXX)"\nexec /usr/bin/systemctl "$@"\n' > /usr/local/sbin/systemctl
chmod +x /usr/local/sbin/systemctl
printf '[Service]\nEnvironment=PATH=/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin\n' > $D/zion-healthcheck.service.d/path.conf
/usr/bin/systemctl daemon-reload
/usr/bin/systemctl restart zion-healthcheck
want '^PASS' 10
rm -f /run/count/*
sleep 9
n=$(ls /run/count | wc -l)
[[ "$n" -ge 2 && "$n" -le 6 ]] || fail "systemctl was started $n times in 9 s with a round every 2 s"
ok "one systemctl for each round"

echo missing.service >> /usr/lib/zion/health.d/image.units
systemctl stop zion-healthcheck
grep -q '^UNKNOWN' /run/zion/health || fail "old verdict left behind"
systemctl start zion-healthcheck
want '^STARTING: missing.service is inactive' 8
want '^FAIL: missing.service' 25
ok "a unit missing from the image is a FAIL after the grace time"
exit 0
