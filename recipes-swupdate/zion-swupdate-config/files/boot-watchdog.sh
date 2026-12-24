#!/bin/bash
# boot-watchdog.sh — rollback of an update that nobody confirmed.
#
#   boot-watchdog.sh            early on every boot: clears the leftovers of an
#                               update that is not running, else uses up one of
#                               the tries and rolls back when none is left
#   boot-watchdog.sh --expire   from swupdate-bootcheck.timer, 15 min after
#                               boot: rolls back if the slot is still on trial
#
# /boot/boot_state is written by post-install.sh (slot, tries_remaining,
# confirmed) and set to confirmed=true by zion-ota-agent. The slot itself is
# selected by boot.cmd.zion, which has its own counter for kernels that never
# reach this script.

set -euo pipefail

BOOT=${ZION_BOOT:-/boot}
STATE=${BOOT}/boot_state

log() { echo "$*" >&2; }

running_slot() {
    local part
    part=$(cat "$(readlink -f "/sys/dev/block/$(mountpoint -d /)")/partition" 2>/dev/null || true)
    case "${part}" in 2) echo a ;; 3) echo b ;; esac
}
value() { sed -n "s/^$1=//p" "${STATE}" | tail -1; }

set_marker() {  # the slot U-Boot boots next
    if [[ "$1" == b ]]; then touch "${BOOT}/slot_b"; else rm -f "${BOOT}/slot_b"; fi
    sync -f "${BOOT}"
}
clear_update() {
    rm -f "${BOOT}/upgrade_pending" "${BOOT}/boot_ok"
    sync -f "${BOOT}"
    rm -f "${STATE}" "${BOOT}/rollback_b"
    sync -f "${BOOT}"
}

RUNNING=${ZION_RUNNING_SLOT:-$(running_slot)}
if [[ -z "${RUNNING}" ]]; then
    log "root is not on slot a or b, nothing to do"
    exit 0
fi

if [[ ! -f "${STATE}" ]]; then
    if [[ -e "${BOOT}/upgrade_pending" ]]; then
        log "clearing a stale update marker"
        mount -o remount,rw "${BOOT}"
        clear_update
        mount -o remount,ro "${BOOT}"
    fi
    exit 0
fi
[[ "$(value confirmed)" == true ]] && exit 0

mount -o remount,rw "${BOOT}"
trap 'mount -o remount,ro "${BOOT}" || true' EXIT

SLOT=$(value slot)
if [[ "${SLOT}" != "${RUNNING}" ]]; then
    # U-Boot rolled back, or power failed before post-install.sh switched slots.
    log "slot ${RUNNING} is running, the update in slot ${SLOT:-?} is not: clearing it"
    set_marker "${RUNNING}"
    clear_update
    exit 0
fi

rollback() {
    local previous=a
    [[ "${RUNNING}" == a ]] && previous=b
    log "$*: rolling back to slot ${previous}"
    # The slot first: after a power cut in between, the previous slot boots and
    # clears the rest.
    set_marker "${previous}"
    clear_update
    systemctl --no-block reboot
}

if [[ "${1:-}" == --expire ]]; then
    rollback "slot ${RUNNING} was not confirmed in time"
    exit 0
fi

TRIES=$(value tries_remaining)
[[ "${TRIES}" =~ ^[0-9]+$ ]] || TRIES=0
TRIES=$(( TRIES - 1 ))
if [[ "${TRIES}" -le 0 ]]; then
    rollback "slot ${RUNNING} used all its boot tries"
    exit 0
fi
printf 'slot=%s\ntries_remaining=%s\nconfirmed=false\n' "${SLOT}" "${TRIES}" > "${STATE}.new"
sync "${STATE}.new"
mv -f "${STATE}.new" "${STATE}"
sync -f "${BOOT}"
log "slot ${RUNNING} is on trial, ${TRIES} tries left"
