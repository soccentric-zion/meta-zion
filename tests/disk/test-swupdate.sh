#!/bin/bash
# Signed packages through the real swupdate daemon and client, as on the device:
# first update, update over old content, failed installs, and a power cut before
# every single command of pre-install.sh and post-install.sh.
. /layer/tests/disk/lib.sh
SCRIPTS=${ZION_UPDATE_SCRIPTS:-/layer/swupdate}
ID=0123456789abcdef0123456789abcdef
BOARD="zion kv260-1.0"

openssl genrsa -out "${WORK}/key" 2048 2>/dev/null
openssl rsa -in "${WORK}/key" -pubout -out "${WORK}/pub" 2>/dev/null

# package <name> [board] [damage] — the steps of pack-swu.sh in Zion-OS
package() {
    local d=${WORK}/pkg/$1 src=${WORK}/src/$1 f var
    mkdir -p "$src/etc" "$d"
    : > "$src/etc/machine-id"; echo "${2:-${BOARD}}" > "$src/etc/hwrevision"
    echo "$1" > "$src/etc/version"; head -c 6M /dev/urandom > "$src/data"
    truncate -s 24M "$d/rootfs.ext4"; mke2fs -q -F -t ext4 -d "$src" "$d/rootfs.ext4"
    [[ "${3:-}" == filesystem ]] && dd if=/dev/urandom of="$d/rootfs.ext4" bs=1k seek=8 count=200 conv=notrunc 2>/dev/null
    gzip -n -1 "$d/rootfs.ext4"
    [[ "${3:-}" == gzip ]] && dd if=/dev/zero of="$d/rootfs.ext4.gz" bs=1M seek=3 count=1 conv=notrunc 2>/dev/null
    echo "$1" > "$d/Image"; echo "$1" > "$d/system.dtb"
    cp "${SCRIPTS}"/{pre,post}-install.sh /layer/swupdate/sw-description "$d/"
    for f in ROOTFS:rootfs.ext4.gz KERNEL:Image DTB:system.dtb PREINST:pre-install.sh POSTINST:post-install.sh; do
        var=${f%%:*}; f=${f#*:}
        sed -i "s|@@SHA256_${var}@@|$(sha256sum < "$d/$f" | cut -d' ' -f1)|" "$d/sw-description"
    done
    sed -i 's|@@VERSION@@|1|; s|@@HWREV@@|kv260-1.0|; s|@@KERNEL@@|Image|; s|@@DTB@@|system.dtb|' "$d/sw-description"
    openssl dgst -sha256 -sign "${WORK}/key" -out "$d/sw-description.sig" "$d/sw-description"
    (cd "$d" && printf '%s\n' sw-description sw-description.sig pre-install.sh post-install.sh rootfs.ext4.gz Image system.dtb \
        | cpio -o --quiet -H newc) > "${WORK}/$1.swu"
}

# install <package> [cut] — returns the verdict of swupdate-client. With a cut,
# everything is killed before the script command with that number.
install() {
    local r=${ROOT}/run client rc
    mkdir -p "$r/t" "$r/cut"; cp "${WORK}/pub" "$r/pub"; cp "${WORK}/$1.swu" "$r/p.swu"
    echo "${BOARD}" > "${ROOT}/etc/hwrevision"
    # No valid U-Boot environment and no defaults for it, as on a board that never
    # saved one: an update must not depend on it.
    printf '/run/env 0 0x4000 0x4000 1\n' > "${ROOT}/etc/fw_env.config"
    [[ -e "$r/env" ]] || truncate -s 16K "$r/env"
    sed 's|/etc/swupdate/swupdate-public.pem|/run/pub|' "${FILES}/swupdate.cfg" > "$r/cfg"
    echo 0 > "$r/cut/n"; echo "${2:-0}" > "$r/cut/at"
    cat > "$r/cut/env" <<'EOF'
set -T
trap 'zt=$(( $(</run/cut/n) + 1 )); echo ${zt} > /run/cut/n; if [[ ${zt} == "$(</run/cut/at)" ]]; then : > /run/cut/now; pkill -9 -x swupdate; kill -9 $$; fi' DEBUG
EOF
    in_root env TMPDIR=/run/t BASH_ENV=/run/cut/env swupdate -f /run/cfg -k /run/pub > "$r/swupdate.log" 2>&1 &
    for _ in $(seq 100); do [[ -S "$r/t/sockinstctrl" ]] && break; sleep 0.05; done
    [[ -S "$r/t/sockinstctrl" ]] || { cat "$r/swupdate.log"; fail "swupdate does not start"; }
    in_root env TMPDIR=/run/t timeout 60 swupdate-client /run/p.swu > "$r/client.log" 2>&1 &
    client=$!
    while kill -0 ${client} 2>/dev/null && [[ ! -e "$r/cut/now" ]]; do sleep 0.02; done
    [[ -e "$r/cut/now" ]] && pkill -9 -x swupdate-client
    wait ${client} 2>/dev/null; rc=$?
    stop_swupdate
    return ${rc}
}
stop_swupdate() {
    pkill -9 -x swupdate
    while pgrep -x swupdate > /dev/null || pgrep -f 'pre-install.sh|post-install.sh' > /dev/null; do sleep 0.02; done
    rm -f "${ROOT}/run/t/sockinstctrl" "${ROOT}/run/t/swupdateprog"
}
show() { grep -v lua_report "${ROOT}/run/swupdate.log" | tail -30 >&2; tail -5 "${ROOT}/run/client.log" >&2; }
must() { install "$@" || { show; fail "install $1"; }; }
must_not() {  # must_not <package> <reason in the log>
    install "$1" && { show; fail "$1 was installed"; }
    grep -Eq "$2" "${ROOT}/run/swupdate.log" || { show; fail "$1 failed for another reason than '$2'"; }
}

version() { cat "${ROOT}/etc/version" 2>/dev/null || echo factory; }
kernel() { if [[ $(running) == b ]]; then cat "${ROOT}/boot/slot-b/Image"; else cat "${ROOT}/boot/Image"; fi; }
other() { if [[ $(running) == b ]]; then echo a; else echo b; fi; }
unarmed() {  # the running slot boots next, no trial
    local b=${ROOT}/boot next=a
    [[ -e "$b/slot_b" ]] && next=b
    [[ $(running) == "${next}" ]] || fail "$1: the other slot boots next"
    [[ ! -e "$b/upgrade_pending" ]] || fail "$1: upgrade_pending left"
    ! grep -qs "slot=$(other)" "$b/boot_state" || fail "$1: boot_state of the other slot left"
}
settle() {  # confirm the trial; the next boot of U-Boot removes the markers
    confirm; bootfs rm -f "${ROOT}/boot/upgrade_pending" "${ROOT}/boot/boot_ok"
}
runs() { [[ "$(running)" == "$1" && "$(version)" == "$2" && "$(kernel)" == "$2" ]] || fail "$3: runs $(running) $(version) $(kernel), not $1 $2"; }

package one; package two; package three
package otherboard "zion kr260-1.0"; package badfs "" filesystem; package badgz "" gzip
declare -A WHY=([otherboard]="for another board" [badfs]="filesystem is damaged|no new root" [badgz]="inflate failed")

make_card 1G; mount "${LOOP}p1" /mnt; echo factory > /mnt/Image; umount /mnt
dd if=/dev/zero of="${LOOP}p3" bs=1M count=64 2>/dev/null         # empty, as on a new card
reboot_slot; echo ${ID} > "${ROOT}/pst/machine-id"; sync
for s in pre post; do for p in "" install "postinst x"; do
    in_root bash "/layer/swupdate/${s}-install.sh" "$p" > /dev/null 2>&1 && fail "$s-install.sh accepts phase '$p'"
done; done
in_root bash /layer/swupdate/post-install.sh postinst > /dev/null 2>&1 && fail "post-install.sh without pre-install.sh"
unarmed "wrong phases"; ok "missing and unknown phases are refused"

for bad in otherboard badfs badgz; do must_not ${bad} "${WHY[${bad}]}"; unarmed "${bad}, first update"; done
ok "failed first update"
must one; reboot_slot; runs b one "first update"
[[ "$(cat "${ROOT}/etc/machine-id")" == "${ID}" ]] || fail "machine-id"
ok "first update"

cp "${ROOT}/boot/boot_state" "${WORK}/state"; must_not two "not confirmed yet"
cmp -s "${WORK}/state" "${ROOT}/boot/boot_state" && [[ -e "${ROOT}/boot/upgrade_pending" && -e "${ROOT}/boot/slot_b" ]] \
    || fail "a refused update changed the running trial"
ok "refused during a trial, the trial goes on"

settle; must two; reboot_slot; runs a two "second update"; settle
ok "update over old content"
for bad in otherboard badfs badgz; do
    must_not ${bad} "${WHY[${bad}]}"; unarmed "${bad}"
    [[ "$(findmnt -n -o OPTIONS "${ROOT}/boot")" == ro* ]] || fail "${bad}: /boot left writable"
    reboot_slot; runs a two "after ${bad}"
done
ok "failed update on a card that was updated before"
must three; [[ -e "${ROOT}/boot/slot_b" ]] || fail "not armed"
must_not badgz "${WHY[badgz]}"; unarmed "failure after an update that was not booted"
reboot_slot; runs a two "failure after an update that was not booted"
ok "a failed update also undoes one that was installed but not booted"

# --- power cuts. "lost": what was not written back is gone; "written": it is all there.
# The base card runs slot a (two), and slot b holds a complete older system (one).
must one; reboot_slot; settle; must two; reboot_slot; settle; runs a two "base card"
umount_root; cp --sparse=always "${CARD}" "${WORK}/base"
insert_card() { [[ -n "${LOOP}" ]] && detach; cp --sparse=always "$1" "${CARD}"; attach; reboot_slot; }
cuts() {  # cuts <package> <what> <before every n-th command>
    local n=0 state new=0 old=0
    while true; do
        n=$(( n + $3 ))
        insert_card "${WORK}/base"
        [[ "$2" == armed ]] && must one
        install "$1" ${n}
        [[ -e "${ROOT}/run/cut/now" ]] || break
        cp --sparse=always "${CARD}" "${WORK}/lost"; sync; cp --sparse=always "${CARD}" "${WORK}/written"
        umount_root
        for state in lost written; do
            insert_card "${WORK}/${state}"
            if [[ $(running) == a ]]; then
                runs a two "cut $n, $state"; unarmed "cut $n, $state"; old=$(( old + 1 ))
                if [[ $(( n % 15 )) == 0 ]]; then must "$1"; reboot_slot; runs b "$1" "update after cut $n"; fi
            else
                # The earlier update may still be armed when the cut comes first.
                [[ "$2" == armed && $(version) == one ]] || runs b "$1" "cut $n, $state"
                runs b "$(version)" "cut $n, $state"; new=$(( new + 1 ))
                [[ "$(cat "${ROOT}/etc/machine-id")" == "${ID}" ]] || fail "cut $n, $state: machine-id"
                grep -q "slot=b" "${ROOT}/boot/boot_state" && [[ -e "${ROOT}/boot/upgrade_pending" ]] || fail "cut $n, $state: no trial"
            fi
            umount_root
        done
    done
    [[ ${old} -gt 20 && ${new} -gt 0 ]] || fail "only ${old}+${new} cuts, $2"
    reboot_slot_after_success "$1"
    ok "power cut before command $3, $(( 2 * $3 )) ... $(( n - $3 )), $2: ${old} times the old system, ${new} times a complete updated one"
}
reboot_slot_after_success() { reboot_slot; runs b "$1" "without a cut"; umount_root; }
cuts three "old content" 1
cuts three armed 5

# While swupdate writes the images.
hit=0
for i in $(seq 12); do
    insert_card "${WORK}/base"
    install three & job=$!
    for _ in $(seq 400); do [[ -L "${ROOT}/dev/swupdate-inactive" ]] && break; sleep 0.01; done
    sleep "0.$(printf %03d $(( i * 3 )))"
    pkill -9 -x swupdate; pkill -9 -x swupdate-client
    cp --sparse=always "${CARD}" "${WORK}/lost"; wait ${job} 2>/dev/null; umount_root; insert_card "${WORK}/lost"
    if [[ $(running) == a ]]; then
        runs a two "cut while writing"; unarmed "cut while writing"; hit=$(( hit + 1 ))
    else
        runs b three "cut while writing"
    fi
    umount_root
done
[[ ${hit} -gt 3 ]] || fail "only ${hit} cuts while writing"
ok "power cut while the images are written, ${hit} times"
