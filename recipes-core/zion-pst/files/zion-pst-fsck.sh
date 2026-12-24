#!/bin/bash
# zion-pst-fsck — check /pst before it is mounted, and repair it if needed.
#
# A production device has no usable login when /pst is gone, so nobody could
# run fsck by hand. e2fsck -p fixes what a power cut leaves behind; anything
# worse gets a full repair, which can also restore a damaged superblock (and
# with it the label that fstab mounts by). A partition that is not repairable
# is left alone, never formatted: the data may still be recoverable, and
# zion-healthcheck reports FAIL.
#
# The partition is found by number on the disk that holds the root filesystem,
# because the label may be unreadable.

set -uo pipefail
PST_PART=4

log() { echo "$*" >&2; }

root_sys=$(readlink -f "/sys/dev/block/$(mountpoint -d /)")
dev=""
for part in "${root_sys%/*}"/*/partition; do
    [[ -r "${part}" && "$(<"${part}")" == "${PST_PART}" ]] || continue
    dev=/dev/$(basename "$(dirname "${part}")")
done
if [[ -z "${dev}" || ! -b "${dev}" ]]; then
    log "no partition ${PST_PART} on the system disk: /pst is missing"
    exit 1
fi
# A 4-partition card from before GPT has /home here.
label=$(blkid -p -s LABEL -o value "${dev}")
if [[ -n "${label}" && "${label}" != pst ]]; then
    log "${dev} is '${label}', not 'pst': old card layout, reflash the card"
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
