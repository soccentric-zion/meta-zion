#!/bin/bash
# SWUpdate pre-install script — included in every .swu package
#
# Finds the inactive slot and points /dev/swupdate-inactive (rootfs) and
# /run/swupdate-boot (kernel and DTB) at it. Nothing the running slot needs is
# touched, so an interrupted update leaves the device booting as before.
#
# SWUpdate calls every script in every phase, with the phase as $1:
#   preinst      make the running slot the default again, invalidate the old
#                content of the inactive slot, then let SWUpdate write
#   postinst     nothing, see post-install.sh
#   postfailure  the running slot stays the default, whatever was done so far
#
# Slots are found by partition number on the disk that holds the root
# filesystem (p2 = a, p3 = b, see wic/sdimage-zynqmp.wks): a label can be
# missing after an interrupted update, and another disk may carry the same one.
#
# Refuses, before writing anything, on a card with the old 4-partition layout.

set -euo pipefail

log() { echo "[swupdate pre-install] $*"; }
fail() { echo "[swupdate pre-install] ERROR: $*" >&2; exit 1; }

case "${1:-}" in
    preinst|postfailure) PHASE=$1 ;;
    postinst) exit 0 ;;
    *) fail "unknown phase '${1:-}'" ;;
esac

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
# disarm — the running slot boots next, and no update is pending. Also undoes an
# earlier update that was installed but never booted. The slot changes first:
# after a power cut in between, boot-watchdog clears the rest. upgrade_pending
# goes before boot_ok, so that a confirmed slot never counts as a trial.
disarm() {
    mount -o remount,rw /boot
    if [[ "${ACTIVE_SLOT}" == b ]]; then touch /boot/slot_b; else rm -f /boot/slot_b; fi
    sync -f /boot
    rm -f /boot/upgrade_pending
    sync -f /boot
    rm -f /boot/boot_ok /boot/rollback_b /boot/boot_state.new
    if [[ -f /boot/boot_state ]] && ! grep -q "^slot=${ACTIVE_SLOT}\$" /boot/boot_state; then
        rm -f /boot/boot_state
    fi
    sync -f /boot
}

case "$(<"${root_sys}/partition")" in
    2) ACTIVE_SLOT=a INACTIVE_SLOT=b INACTIVE_DEV=$(part_dev 3) BOOT_DIR=/boot/slot-b ;;
    3) ACTIVE_SLOT=b INACTIVE_SLOT=a INACTIVE_DEV=$(part_dev 2) BOOT_DIR=/boot ;;
    *) fail "the running root filesystem is not on slot a (p2) or b (p3)" ;;
esac

if [[ "${PHASE}" == postfailure ]]; then
    # Without this file the update was refused before it changed anything. The
    # markers may then belong to a running trial and must stay.
    if [[ ! -e /run/swupdate-target-slot ]]; then
        log "update refused, nothing to undo"
        exit 0
    fi
    disarm
    mount -o remount,ro /boot || log "WARNING: /boot stays writable"
    rm -f /dev/swupdate-inactive /run/swupdate-boot \
          /run/swupdate-target-slot /run/swupdate-target-dev
    log "update failed: slot ${ACTIVE_SLOT} stays the one that boots"
    exit 0
fi

# Left by an earlier update.
rm -f /dev/swupdate-inactive /run/swupdate-boot \
      /run/swupdate-target-slot /run/swupdate-target-dev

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

[[ -b "${INACTIVE_DEV}" ]] || fail "slot ${INACTIVE_SLOT} has no partition"
if findmnt -n -S "${INACTIVE_DEV}" > /dev/null; then
    fail "slot ${INACTIVE_SLOT} (${INACTIVE_DEV}) is mounted"
fi

# While the running slot is on trial, the other one is the only known-good system.
if [[ -f /boot/boot_state ]] && grep -q "^slot=${ACTIVE_SLOT}\$" /boot/boot_state \
   && grep -q '^confirmed=false$' /boot/boot_state; then
    fail "the running slot is not confirmed yet; confirm it or roll back first"
fi

log "running slot ${ACTIVE_SLOT}, target slot ${INACTIVE_SLOT} (${INACTIVE_DEV})"

# For post-install.sh, and for postfailure: from here on there is something to undo.
echo "${INACTIVE_DEV}"  > /run/swupdate-target-dev
echo "${INACTIVE_SLOT}" > /run/swupdate-target-slot

disarm

# Invalidate the target, so that nothing left there can pass for the new system.
dd if=/dev/zero of="${INACTIVE_DEV}" bs=1M count=1 conv=notrunc,fsync status=none
mkdir -p "${BOOT_DIR}"
# The kernel too; .tmp is what an interrupted update leaves.
if [[ "${INACTIVE_SLOT}" == b ]]; then
    rm -f /boot/slot-b/Image /boot/slot-b/Image.tmp /boot/slot-b/system.dtb /boot/slot-b/system.dtb.tmp
else
    rm -f /boot/Image /boot/Image.tmp /boot/system.dtb /boot/system.dtb.tmp
fi
rm -f /boot/Image.prev /boot/system.dtb.prev    # left by releases with a shared kernel
sync -f /boot

# /boot stays writable: SWUpdate writes the new Image and system.dtb there
# right after this script. post-install.sh remounts it read-only.
ln -sfn "${BOOT_DIR}" /run/swupdate-boot
ln -sfn "${INACTIVE_DEV}" /dev/swupdate-inactive
