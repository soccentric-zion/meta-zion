#!/bin/bash
# bootcount-reset.sh — clears the U-Boot rollback counter of a confirmed slot.
#
# zion-ota-agent already does this when it confirms a slot; this covers a power
# cut in the middle of the confirmation. Failures of fw_setenv are not fatal:
# the state that counts is in the boot partition markers.

set -euo pipefail

if [[ -f /boot/boot_state ]] && grep -q '^confirmed=false' /boot/boot_state; then
    logger -t bootcount-reset "slot on trial: waiting for confirmation (zion-ota-agent)"
    exit 0
fi

# boot_ok must exist only while an update is pending: U-Boot would take it as
# the confirmation of the next update and not arm its rollback.
if [[ -e /boot/upgrade_pending && ! -e /boot/boot_ok ]]; then
    mount -o remount,rw /boot
    touch /boot/boot_ok
    sync -f /boot
fi
mount -o remount,ro /boot 2>/dev/null || true

if ! command -v fw_setenv >/dev/null || [[ ! -f /etc/fw_env.config ]]; then
    logger -t bootcount-reset "fw_setenv or /etc/fw_env.config unavailable"
    exit 0
fi

CURRENT=$(fw_printenv -n upgrade_available 2>/dev/null || echo 0)
[[ "${CURRENT}" == 0 || -z "${CURRENT}" ]] && exit 0

if fw_setenv upgrade_available 0 && fw_setenv bootcount 0; then
    logger -t bootcount-reset "slot confirmed: upgrade_available and bootcount cleared"
else
    logger -t bootcount-reset "ERROR: fw_setenv failed"
fi
