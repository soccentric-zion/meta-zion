#!/bin/bash
# zion-data-init grows the mounted /home to fill the card, and recovers from an
# interruption at every step.
. /layer/tests/disk/lib.sh
SCRIPT=${LAYER}/recipes-core/zion-data-init/files/zion-data-init.sh
CARD_SIZE=3G
useradd -M -s /bin/bash zion

full() {
    [[ $(part_size 5) -gt $(( 2300 * 1048576 )) ]] || fail "partition is $(part_size 5) bytes"
    [[ $(df -B1 --output=size /home | tail -1) -gt $(( 2100 * 1048576 )) ]] || fail "filesystem not grown"
    [[ "$(cat /home/keep)" == data ]] || fail "data lost"
    gpt_clean
    umount /home; e2fsck -f -n "${LOOP}p5" > /dev/null 2>&1 || fail "filesystem damaged"; mount "${LOOP}p5" /home
}
start() { make_card "${1:-${CARD_SIZE}}"; mount "${LOOP}p5" /home; echo data > /home/keep; }
stop() { umount /home; detach; }
reboot_card() {  # with the check that zion-home-fsck.service makes
    stop; attach
    e2fsck -p "${LOOP}p5" > "${WORK}/fsck" 2>&1
    if [[ $? -ge 4 ]]; then
        repairs=$(( ${repairs:-0} + 1 ))
        e2fsck -f -y "${LOOP}p5" >> "${WORK}/fsck" 2>&1
        [[ $? -lt 4 ]] || { cat "${WORK}/fsck"; fail "/home is not repairable"; }
    fi
    mount "${LOOP}p5" /home
}

start
bash "${SCRIPT}" 2> "${WORK}/log" || { cat "${WORK}/log"; fail "first boot"; }
full
[[ "$(stat -c %U:%a /home/zion)" == zion:750 ]] || fail "home directory of zion"
ok "first boot"

before=$(sha256sum < <(head -c 1048576 "${LOOP}"))
bash "${SCRIPT}" 2> "${WORK}/log" || fail "second run"
[[ -s "${WORK}/log" ]] && fail "second run did something: $(cat "${WORK}/log")"
[[ "$(sha256sum < <(head -c 1048576 "${LOOP}"))" == "${before}" ]] || fail "second run wrote the table"
reboot_card; full
ok "second run changes nothing, and the size survives a reboot"
stop

# udev must not look at the disk while it changes: it takes a shared lock on the
# whole disk before it reads, and waits if it does not get it.
start
mkdir -p /work/fake
for tool in sfdisk partx resize2fs; do
    cat > "/work/fake/${tool}" <<-EOF
	#!/bin/bash
	case "\$*" in *--dump*|*-g*) ;; *) flock -n -s ${LOOP} true && echo "${tool} unlocked" >> /work/lock || echo "${tool} locked" >> /work/lock ;; esac
	exec $(command -v "${tool}") "\$@"
	EOF
    chmod +x "/work/fake/${tool}"
done
rm -f /work/lock
PATH=/work/fake:${PATH} bash "${SCRIPT}" 2> "${WORK}/log" || { cat "${WORK}/log"; fail "with a lock"; }
rm -rf /work/fake
[[ "$(sort -u /work/lock | tr '\n' ' ')" == "partx locked resize2fs locked sfdisk locked " ]] || fail "disk not locked: $(cat /work/lock)"
flock -n "${LOOP}" true || fail "the lock is still held"
full
ok "the disk is locked while the partition and the filesystem change"
stop

# A power cut after each external command: replace the next one by a "cut".
for victim in sfdisk partx resize2fs; do
    start
    mkdir -p "/work/fake"
    cat > "/work/fake/${victim}" <<-EOF
	#!/bin/bash
	case "\$*" in *--dump*|*-g*) exec /usr/sbin/${victim} "\$@" ;; esac
	kill -9 \$PPID
	EOF
    [[ -x /usr/bin/${victim} ]] && sed -i "s|/usr/sbin/|/usr/bin/|" "/work/fake/${victim}"
    chmod +x "/work/fake/${victim}"
    PATH=/work/fake:${PATH} bash "${SCRIPT}" 2>/dev/null && fail "${victim}: not interrupted"
    rm -f "/work/fake/${victim}"
    reboot_card
    bash "${SCRIPT}" 2> "${WORK}/log" || { cat "${WORK}/log"; fail "after a cut before ${victim}"; }
    full
    ok "power cut before ${victim}"
    stop
done

# Power cut while sfdisk writes. The order is backup table, then primary: take
# the sectors of a finished run and apply only the first n writes.
start
sync; sync "${LOOP}"; cp --sparse=always "${CARD}" "${WORK}/before"
echo ', +' | sfdisk --no-reread --no-tell-kernel --force -q -N 5 "${LOOP}" 2>/dev/null; sync "${LOOP}"
cp --sparse=always "${CARD}" "${WORK}/after"
stop
last=$(( $(stat -c %s "${CARD}") / 512 - 1 ))
patch() { dd if="${WORK}/after" of="${CARD}" bs=512 skip="$1" seek="$1" count="$2" conv=notrunc 2>/dev/null; }
for cut in 1 2 3; do
    cp --sparse=always "${WORK}/before" "${CARD}"
    patch $(( last - 32 )) 32                       # backup entries
    [[ ${cut} -ge 2 ]] && patch "${last}" 1         # backup header
    [[ ${cut} -ge 3 ]] && patch 2 32                # primary entries, header still old
    attach
    # Without "gpt" on its command line (boot.cmd.zion sets it) the kernel does
    # not look at the backup table; partx does.
    [[ -b "${LOOP}p5" ]] || partx -a "${LOOP}"
    mount "${LOOP}p5" /home || fail "cut ${cut}: /home does not mount"
    bash "${SCRIPT}" 2> "${WORK}/log" || { cat "${WORK}/log"; fail "cut ${cut} during the table write"; }
    reboot_card
    bash "${SCRIPT}" 2>> "${WORK}/log" || { cat "${WORK}/log"; fail "cut ${cut}: next boot"; }
    full
    ok "power cut ${cut} during the partition table write"
    stop
done

# Power cut during the online resize to a large card: EXT4_IOC_SHUTDOWN without
# flushing the journal drops everything not yet on disk.
hits=0
for delay in 0 0.001 0.002 0.003 0.004 0.005 0.006 0.007 0.008 0.01 0.02 0.05; do
    start 300G; sync
    bash "${SCRIPT}" 2>/dev/null &
    for _ in $(seq 500); do pgrep -x resize2fs > /dev/null && break; sleep 0.002; done
    sleep "${delay}"
    perl -e 'open(F, "<", "/home") or die; my $f = pack("L", 2); ioctl(F, 0x8004587d, $f) or die "shutdown: $!"' \
        || fail "cannot shut the filesystem down"
    wait
    reboot_card || fail "does not mount after the cut"
    [[ $(df -B1G --output=size /home | tail -1) -lt 280 ]] && hits=$(( hits + 1 ))
    bash "${SCRIPT}" 2> "${WORK}/log" || { cat "${WORK}/log"; fail "after an interrupted resize"; }
    [[ $(df -B1G --output=size /home | tail -1) -gt 280 ]] || fail "300 GB card not filled"
    full
    stop
done
[[ ${hits} -gt 0 ]] || fail "no resize was interrupted"
ok "300 GB card, ${hits} of 12 resizes cut short, ${repairs:-0} needed a full repair"

make_card 900M; mount "${LOOP}p5" /home
bash "${SCRIPT}" 2> "${WORK}/log" || { cat "${WORK}/log"; fail "card of the image's size"; }
ok "card of exactly the image's size"
stop

make_card "${CARD_SIZE}" old; mount "${LOOP}p4" /home
before=$(head -c 1048576 "${LOOP}" | sha256sum)
bash "${SCRIPT}" 2> "${WORK}/log" && fail "old layout accepted"
[[ "$(head -c 1048576 "${LOOP}" | sha256sum)" == "${before}" ]] || fail "old layout was modified"
grep -q reflash "${WORK}/log" || fail "no hint to reflash"
ok "old layout is left alone"
stop
