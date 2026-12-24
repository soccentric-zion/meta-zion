#!/bin/bash
# SWUpdate pre-install script — included in every .swu package
#
# Finds the inactive slot and points /dev/swupdate-inactive (rootfs) and
# /run/swupdate-boot (kernel and DTB) at it. Nothing the running slot needs is
# touched, so an interrupted update leaves the device booting as before.
#
# Slots are found by partition number on the disk that holds the root
# filesystem (p2 = a, p3 = b, see wic/sdimage-zynqmp.wks): a label can be
# missing after an interrupted update, and another disk may carry the same one.
#
# Refuses, before writing anything, on a card with the old 4-partition layout.

set -euo pipefail

fail() { echo "[swupdate pre-install] ERROR: $*" >&2; exit 1; }

root_sys=$(readlink -f "/sys/dev/block/$(mountpoint -d /)")
[[ -r "${root_sys}/partition" ]] || fail "the root filesystem is not on a partition"
disk_sys=${root_sys%/*}

# part_dev <number> — device node of that partition on the system disk
part_dev() {
    local p
    for p in "${disk_sys}"/*/partition; do
        if [[ "$(<"${p}")" == "$1" ]]; then
            basename "$(dirname "${p}")" | sed 's|^|/dev/|'
            return 0
        fi
    done
}
label_of() { if [[ -n "$1" ]]; then blkid -p -s LABEL -o value "$1" || true; fi; }

PST_DEV=$(part_dev 4)
HOME_DEV=$(part_dev 5)
if [[ "$(blkid -p -s PTTYPE -o value "/dev/${disk_sys##*/}")" != gpt \
      || "$(label_of "${PST_DEV}")" != pst || "$(label_of "${HOME_DEV}")" != home ]]; then
    fail "this card does not have the current layout (GPT with /pst on p4 and /home on p5)." \
         "It cannot be updated in place: write a release image to the card. Nothing was changed."
fi
[[ "$(mountpoint -d /pst || true)" == "$(<"${disk_sys}/${PST_DEV##*/}/dev")" ]] \
    || fail "/pst is not mounted; the update would lose the device identity. Nothing was changed."

case "$(<"${root_sys}/partition")" in
    2) ACTIVE_SLOT=a INACTIVE_SLOT=b INACTIVE_DEV=$(part_dev 3) BOOT_DIR=/boot/slot-b ;;
    3) ACTIVE_SLOT=b INACTIVE_SLOT=a INACTIVE_DEV=$(part_dev 2) BOOT_DIR=/boot ;;
    *) fail "the running root filesystem is not on slot a (p2) or b (p3)" ;;
esac
[[ -b "${INACTIVE_DEV}" ]] || fail "slot ${INACTIVE_SLOT} has no partition"
if findmnt -n -S "${INACTIVE_DEV}" > /dev/null; then
    fail "slot ${INACTIVE_SLOT} (${INACTIVE_DEV}) is mounted"
fi

# While the running slot is on trial, the other one is the only known-good system.
if [[ -f /boot/boot_state ]] && grep -q "^slot=${ACTIVE_SLOT}\$" /boot/boot_state \
   && grep -q '^confirmed=false$' /boot/boot_state; then
    fail "the running slot is not confirmed yet; confirm it or roll back first"
fi

echo "[swupdate pre-install] running slot ${ACTIVE_SLOT}, target slot ${INACTIVE_SLOT} (${INACTIVE_DEV})"

# /boot stays writable: SWUpdate writes the new Image and system.dtb there
# right after this script. post-install.sh remounts it read-only.
mount -o remount,rw /boot
mkdir -p "${BOOT_DIR}"
rm -f /boot/Image.prev /boot/system.dtb.prev    # left by releases with a shared kernel

ln -sfn "${BOOT_DIR}" /run/swupdate-boot
ln -sfn "${INACTIVE_DEV}" /dev/swupdate-inactive

# Persist slot info for post-install
echo "${INACTIVE_SLOT}" > /run/swupdate-target-slot
echo "${INACTIVE_DEV}"  > /run/swupdate-target-dev
