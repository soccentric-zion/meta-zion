#!/bin/bash
# zion-pst-fsck <partition number> <label> — check /pst or /home before it is
# mounted, and repair it if needed.
#
# A production device has no usable login when /pst is gone, so nobody could
# run fsck by hand. e2fsck -p fixes what a power cut usually leaves behind.
# Anything worse gets a full repair: a damaged superblock (and with it the
# label that fstab mounts by) comes back from a backup copy. A power cut while
# /home grows on first boot can need that. A partition that is not repairable
# is left alone, never formatted: the data may still be recoverable, and
# zion-healthcheck reports FAIL when /pst is missing.
#
# The partition is found by number on the disk that holds the root filesystem,
# because the label may be unreadable.

set -uo pipefail
PART=$1
LABEL=$2

log() { echo "$*" >&2; }

root_sys=$(readlink -f "/sys/dev/block/$(mountpoint -d /)")
dev=""
for part in "${root_sys%/*}"/*/partition; do
    [[ -r "${part}" && "$(<"${part}")" == "${PART}" ]] || continue
    dev=/dev/$(basename "$(dirname "${part}")")
done
if [[ -z "${dev}" || ! -b "${dev}" ]]; then
    log "no partition ${PART} on the system disk: ${LABEL} is missing"
    exit 1
fi
# On a 4-partition card from before GPT, p4 is /home.
label=$(blkid -p -s LABEL -o value "${dev}")
if [[ -n "${label}" && "${label}" != "${LABEL}" ]]; then
    log "${dev} is '${label}', not '${LABEL}': old card layout, reflash the card"
    exit 1
fi

e2fsck -p "${dev}"
rc=$?
[[ ${rc} -lt 4 ]] && exit 0

log "${dev}: automatic check failed (${rc}), running a full repair"
e2fsck -f -y "${dev}"
rc=$?
if [[ ${rc} -ge 4 ]]; then
    log "${dev}: not repairable (${rc})"
    exit 1
fi
log "${dev}: repaired"
