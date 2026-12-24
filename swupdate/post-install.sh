#!/bin/bash
# SWUpdate post-install script — included in every .swu package
#
# Prepares the new root filesystem and makes it the next slot to boot:
#   - checks it (undamaged, for this board), grows it to the size of the slot and labels it
#   - copies the device's machine-id into it, so systemd and the journal start
#     with the right ID from the very first boot
#   - writes the markers for boot.cmd.zion and boot-watchdog. /boot/slot_b, which
#     selects the slot, changes last: a power cut before that point boots the old
#     slot, and boot-watchdog then clears the leftovers.

set -euo pipefail

TARGET_SLOT=$(cat /run/swupdate-target-slot)
TARGET_DEV=$(cat /run/swupdate-target-dev)

echo "[swupdate post-install] activating slot ${TARGET_SLOT} (${TARGET_DEV})"

rc=0; e2fsck -f -y "${TARGET_DEV}" || rc=$?
if [[ ${rc} -gt 1 ]]; then
    echo "[swupdate post-install] ERROR: the new root filesystem is damaged (e2fsck ${rc})" >&2
    exit 1
fi
resize2fs "${TARGET_DEV}"
# The image carries no label; the OTA agent finds the slots by theirs.
e2label "${TARGET_DEV}" "rootfs-${TARGET_SLOT}"

MNT=$(mktemp -d /run/swupdate-slot.XXXXXX)
trap 'umount "${MNT}" 2>/dev/null || true; rmdir "${MNT}" 2>/dev/null || true' EXIT
mount "${TARGET_DEV}" "${MNT}"
if ! cmp -s /etc/hwrevision "${MNT}/etc/hwrevision"; then
    echo "[swupdate post-install] ERROR: the package is for another board ($(cat "${MNT}/etc/hwrevision" || true))" >&2
    exit 1
fi
grep -Eq '^[0-9a-f]{32}$' /pst/machine-id
rm -f "${MNT}/etc/machine-id"
install -m 0444 /pst/machine-id "${MNT}/etc/machine-id"
umount "${MNT}"

# Best-effort U-Boot env update (needs /etc/fw_env.config matching the
# U-Boot env storage; slot switching itself does NOT depend on it)
if command -v fw_setenv &>/dev/null && [[ -f /etc/fw_env.config ]]; then
    fw_setenv bootcount 0 \
        || logger -t swupdate-post-install "fw_setenv bootcount failed (non-fatal)"
    fw_setenv upgrade_available 1 \
        || logger -t swupdate-post-install "fw_setenv upgrade_available failed (non-fatal)"
else
    echo "[swupdate post-install] fw_setenv unavailable — slot state kept in boot partition markers"
fi

mount -o remount,rw /boot

# A confirmation of the running slot must not count for the new one.
rm -f /boot/boot_ok

# State for boot-watchdog — 3 tries before automatic rollback
printf 'slot=%s\ntries_remaining=3\nconfirmed=false\n' "${TARGET_SLOT}" > /boot/boot_state.new
sync /boot/boot_state.new
mv -f /boot/boot_state.new /boot/boot_state

# Where U-Boot rolls back to: slot b if this marker exists, else slot a
if [[ "${TARGET_SLOT}" == "a" ]]; then touch /boot/rollback_b; else rm -f /boot/rollback_b; fi
sync -f /boot

# Arm the U-Boot rollback counter (consumed by boot.cmd.zion)
touch /boot/upgrade_pending
sync -f /boot

# Switch. slot_b present -> boot p3 (rootfs-b); absent -> p2 (rootfs-a)
if [[ "${TARGET_SLOT}" == "b" ]]; then touch /boot/slot_b; else rm -f /boot/slot_b; fi
sync -f /boot
mount -o remount,ro /boot

echo "[swupdate post-install] slot ${TARGET_SLOT} boots next (3 tries, then rollback)"

rm -f /dev/swupdate-inactive /run/swupdate-boot \
      /run/swupdate-target-slot /run/swupdate-target-dev
