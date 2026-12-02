#!/bin/bash
# zion-data-init — runs on every boot.
#
# The /home partition (p4) is a large ext4 volume that persists across OTA
# updates. Users are created with `useradd -M` (no home in the rootfs), so
# their home directories must be created here, on the data partition.
#
#  1. ensure_homes: ALWAYS runs. Creates any missing home dir (zion -> /home/zion)
#     so login never lands in / — independent of the one-time resize below.
#  2. grow_home:    runs once (flag file). A failure here is logged, not fatal,
#     and must never prevent step 1.

set -uo pipefail

FLAG=/home/.home-initialised

ensure_homes() {
    while IFS=: read -r username _ uid gid _ homedir shell; do
        [[ "${uid}" -lt 1000 || "${uid}" -ge 65534 ]] && continue
        [[ "${homedir}" != /home/* ]] && continue
        case "${shell}" in */nologin|*/false) continue ;; esac

        if [[ ! -d "${homedir}" ]]; then
            logger -t zion-data-init "Creating ${homedir} for ${username} (uid=${uid})"
            mkdir -p "${homedir}"
            cp -a /etc/skel/. "${homedir}/" 2>/dev/null || true
        fi
        chown -R "${uid}:${gid}" "${homedir}"
        chmod 0750 "${homedir}"
    done < /etc/passwd
}

grow_home() {
    local HOME_DEV ROOT_DEV DISK PART_NUM
    HOME_DEV=$(findmnt -n -o SOURCE /home)
    ROOT_DEV=$(findmnt -n -o SOURCE /)
    if [[ -z "${HOME_DEV}" || "${HOME_DEV}" == "${ROOT_DEV}" || "${HOME_DEV}" == /dev/root ]]; then
        logger -t zion-data-init \
            "WARN: /home is not a separate partition (source=${HOME_DEV:-none}, root=${ROOT_DEV}) — not resizing"
        return 1
    fi
    DISK=$(lsblk -ndo PKNAME "/dev/${HOME_DEV##*/}" 2>/dev/null || echo "")
    if [[ -z "${DISK}" ]]; then
        DISK=$(echo "${HOME_DEV}" | sed 's/p\?[0-9]\+$//')
    else
        DISK="/dev/${DISK}"
    fi
    PART_NUM=$(cat "/sys/class/block/${HOME_DEV##*/}/partition" 2>/dev/null || \
               echo "${HOME_DEV}" | grep -o '[0-9]*$')

    logger -t zion-data-init "Expanding ${HOME_DEV} (disk=${DISK} part=${PART_NUM}) to 100%"
    parted -s "${DISK}" resizepart "${PART_NUM}" 100% || return 1
    resize2fs "${HOME_DEV}" || return 1
    logger -t zion-data-init "Expansion complete."
}

ensure_homes

if [[ -f "${FLAG}" ]]; then
    logger -t zion-data-init "Home partition already initialised — skipping resize."
    exit 0
fi

logger -t zion-data-init "First boot: initialising /home partition."
if grow_home; then
    touch "${FLAG}"
    logger -t zion-data-init "Home partition initialisation complete."
else
    logger -t zion-data-init "WARN: /home resize failed; will retry next boot (home dirs are already in place)."
fi
exit 0
