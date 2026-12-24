#!/bin/bash
# pre-install.sh, post-install.sh and boot-watchdog.sh through whole updates.
. /layer/tests/disk/lib.sh
FILES=${LAYER}/recipes-swupdate/zion-swupdate-config/files
ID=0123456789abcdef0123456789abcdef
log=${WORK}/log

reboot_slot() {  # what boot.cmd.zion does, then the early boot of Linux
    [[ -e "${ROOT}/usr/bin" ]] && umount_root
    mount "${LOOP}p1" /mnt; local n=2; [[ -e /mnt/slot_b ]] && n=3; umount /mnt
    mount_root "$n"; mount "${LOOP}p4" "${ROOT}/pst"
    in_root bash "${FILES}/boot-watchdog.sh" > "${log}" 2>&1 || { cat "${log}"; fail "boot-watchdog"; }
}
running() { [[ "$(findmnt -n -o SOURCE "${ROOT}")" == *p3 ]] && echo b || echo a; }
pre() { in_root bash /layer/swupdate/pre-install.sh > "${log}" 2>&1; }
post() { in_root bash /layer/swupdate/post-install.sh > "${log}" 2>&1; }
write_images() {  # what swupdate does with the images
    dd if="${WORK}/new.ext4" of="$(readlink "${ROOT}/dev/swupdate-inactive")" bs=1M conv=notrunc 2>/dev/null
    in_root sh -c "echo '$1' > /run/swupdate-boot/Image && echo '$1' > /run/swupdate-boot/system.dtb"
}
update() { pre || { cat "${log}"; fail "pre-install"; }; write_images "$1"; post || { cat "${log}"; fail "post-install"; }; }
bootfs() { mount -o remount,rw "${ROOT}/boot"; "$@"; mount -o remount,ro "${ROOT}/boot"; }
mark_confirmed() { sed -i s/confirmed=false/confirmed=true/ "${ROOT}/boot/boot_state"; touch "${ROOT}/boot/boot_ok"; }
confirm() { bootfs mark_confirmed; }

# an image like the one in a .swu: smaller than the slot, no label
mkdir -p "${WORK}/src/etc"; : > "${WORK}/src/etc/machine-id"; echo "zion kv260-1.0" > "${WORK}/src/etc/hwrevision"
truncate -s 24M "${WORK}/new.ext4"; mke2fs -q -F -t ext4 -d "${WORK}/src" "${WORK}/new.ext4"

make_card 1G; mount "${LOOP}p1" /mnt; echo old-a > /mnt/Image; umount /mnt
reboot_slot; echo ${ID} > "${ROOT}/pst/machine-id"
echo "zion kr260-1.0" > "${ROOT}/etc/hwrevision"
pre || fail "pre-install"; write_images other
post && fail "a package for another board was activated"
[[ ! -e "${ROOT}/boot/slot_b" && ! -e "${ROOT}/boot/upgrade_pending" ]] || fail "slot of another board armed"
ok "package for another board is not activated"
echo "zion kv260-1.0" > "${ROOT}/etc/hwrevision"

touch "${ROOT}/boot/boot_ok"            # left by an earlier confirmation
update new-b
[[ -e "${ROOT}/boot/boot_ok" ]] && fail "a stale boot_ok disarms the U-Boot rollback"
[[ "$(cat "${ROOT}/boot/Image")" == old-a && "$(cat "${ROOT}/boot/slot-b/Image")" == new-b ]] || fail "kernel of the wrong slot"
[[ "$(blkid -p -s LABEL -o value "${LOOP}p3")" == rootfs-b ]] || fail "slot label"
reboot_slot; [[ $(running) == b ]] || fail "slot b does not run"
[[ "$(cat "${ROOT}/etc/machine-id")" == "${ID}" ]] || fail "machine-id lost"
[[ $(df -B1M --output=size "${ROOT}" | tail -1) -gt 40 ]] || fail "filesystem does not fill the slot"
grep -q tries_remaining=2 "${ROOT}/boot/boot_state" || fail "tries not counted"
pre && fail "an update may not overwrite the good slot during a trial"
confirm; reboot_slot; [[ $(running) == b ]] || fail "confirmed slot"
ok "update a to b, machine-id kept"

bootfs rm -f "${ROOT}/boot/upgrade_pending" "${ROOT}/boot/boot_ok"      # U-Boot
update new-a; [[ -e "${ROOT}/boot/rollback_b" ]] || fail "U-Boot would roll back to a"
reboot_slot; [[ $(running) == a && "$(cat "${ROOT}/boot/Image")" == new-a ]] || fail "second update"
ok "second update, b to a"

# not confirmed: tries 2, 1, then back to b
reboot_slot; [[ $(running) == a ]] || fail "rolled back too early"
reboot_slot; reboot_slot; [[ $(running) == b ]] || fail "no rollback"
[[ ! -e "${ROOT}/boot/boot_state" && ! -e "${ROOT}/boot/upgrade_pending" ]] || fail "leftovers"
[[ "$(cat "${ROOT}/boot/slot-b/Image")" == new-b ]] || fail "kernel of slot b"
ok "unconfirmed slot a goes back to b with its own kernel"

update new-a2; reboot_slot; [[ $(running) == a ]] || fail "slot a"
in_root bash -c "ln -sf ${FILES}/boot-watchdog.sh /run/w; bash /run/w --expire" 2> "${log}"
reboot_slot; [[ $(running) == b ]] || fail "expired trial"
ok "trial that expires goes back"

# power cut: images half written, post-install never ran
pre || fail "pre-install"; dd if=/dev/urandom of="${LOOP}p2" bs=1M count=8 conv=notrunc 2>/dev/null
echo trash > "${ROOT}/boot/Image"; reboot_slot
[[ $(running) == b ]] || fail "cut during the install"
update new-a3; reboot_slot; [[ $(running) == a ]] || fail "update after a cut"
confirm; reboot_slot
ok "power cut during the install, then a new update"

# power cut after arming, before the switch; and U-Boot's own rollback
bootfs rm -f "${ROOT}/boot/upgrade_pending" "${ROOT}/boot/boot_ok"
update new-b2; bootfs rm "${ROOT}/boot/slot_b"; reboot_slot
[[ $(running) == a && ! -e "${ROOT}/boot/boot_state" && ! -e "${ROOT}/boot/upgrade_pending" ]] || fail "leftovers of an update that is not running"
ok "update that never ran is cleared"

dd if=/dev/urandom of="${WORK}/bad.ext4" bs=1M count=24 2>/dev/null; cp "${WORK}/new.ext4" "${WORK}/good.ext4"
cp "${WORK}/bad.ext4" "${WORK}/new.ext4"; pre || fail "pre-install"; write_images bad
post && fail "damaged root filesystem was activated"
[[ ! -e "${ROOT}/boot/slot_b" && ! -e "${ROOT}/boot/upgrade_pending" ]] || fail "damaged slot armed"
ok "damaged image is not activated"

umount "${ROOT}/pst"; pre && fail "update without /pst"
umount_root; detach

make_card 1G old; mount_root 2
sync; sync "${LOOP}"; before=$(sha256sum < "${CARD}"); pre && fail "old layout accepted"
grep -q "release image" "${log}" || fail "message"
sync "${LOOP}"; [[ "$(sha256sum < "${CARD}")" == "${before}" ]] || fail "old card was modified"
ok "old layout is refused, nothing written"
