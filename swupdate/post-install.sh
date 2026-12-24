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

# SWUpdate calls every script in every phase, with the phase as $1. This one acts
# only in postinst, after all images were written. When it fails, pre-install.sh
# undoes everything in postfailure.

set -euo pipefail

fail() { echo "[swupdate post-install] ERROR: $*" >&2; exit 1; }

case "${1:-}" in
    postinst) ;;
    preinst|postfailure) exit 0 ;;
    *) fail "unknown phase '${1:-}'" ;;
esac

[[ -s /run/swupdate-target-slot && -s /run/swupdate-target-dev ]] || fail "pre-install.sh did not run"
TARGET_SLOT=$(cat /run/swupdate-target-slot)
TARGET_DEV=$(cat /run/swupdate-target-dev)

echo "[swupdate post-install] activating slot ${TARGET_SLOT} (${TARGET_DEV})"

# pre-install.sh removed all of this, so what is here now is new. e2fsck alone
# would not do: it can bring an old filesystem back from a backup superblock.
[[ "$(blkid -p -s TYPE -o value "${TARGET_DEV}" || true)" == ext4 ]] || fail "no new root filesystem in ${TARGET_DEV}"
for f in Image system.dtb; do
    [[ -s "/run/swupdate-boot/${f}" ]] || fail "no new ${f}"
done

# A freshly written image has nothing to repair.
rc=0; e2fsck -f -y "${TARGET_DEV}" || rc=$?
[[ ${rc} -eq 0 ]] || fail "the new root filesystem is damaged (e2fsck ${rc})"
resize2fs "${TARGET_DEV}"
# The image carries no label; the OTA agent finds the slots by theirs.
e2label "${TARGET_DEV}" "rootfs-${TARGET_SLOT}"

MNT=$(mktemp -d /run/swupdate-slot.XXXXXX)
trap 'umount "${MNT}" 2>/dev/null || true; rmdir "${MNT}" 2>/dev/null || true' EXIT
mount "${TARGET_DEV}" "${MNT}"
cmp -s /etc/hwrevision "${MNT}/etc/hwrevision" \
    || fail "the package is for another board ($(cat "${MNT}/etc/hwrevision" || true))"
grep -Eq '^[0-9a-f]{32}$' /pst/machine-id || fail "no machine-id in /pst"
rm -f "${MNT}/etc/machine-id"
install -m 0444 /pst/machine-id "${MNT}/etc/machine-id"
umount "${MNT}"
sync "${TARGET_DEV}"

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
sync -f /boot       # kernel and device tree, before anything points at them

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

# The two /run/swupdate-target-* files stay until the next update: they tell
# postfailure that there is something to undo.
rm -f /dev/swupdate-inactive /run/swupdate-boot
