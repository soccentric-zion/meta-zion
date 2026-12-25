#!/bin/bash
# zion-data-init — runs on every boot.
#
# /home (p5) is the last partition of the card and persists across updates.
# Users are created with `useradd -M` (no home in the rootfs), so their home
# directories must be created here, on the data partition.
#
#  1. ensure_homes: creates any missing home dir (zion -> /home/zion), so login
#     never lands in / even if step 2 fails.
#  2. grow_home: makes the partition and its filesystem fill the card.
#
# grow_home works on the mounted partition and keeps no "done" flag. Every step
# looks at the disk and acts only if there is something left to do, so a power
# cut at any point is picked up on the next boot:
#   - partition table: sfdisk writes the backup GPT (moving it to the end of the
#     card) before the primary one, so one of the two is always valid
#   - kernel: partx resizes the partition while it is in use
#   - filesystem: resize2fs grows ext4 online, protected by its journal

set -uo pipefail

log() { echo "$*" >&2; }

ensure_homes() {
    local username uid gid homedir shell
    while IFS=: read -r username _ uid gid _ homedir shell; do
        [[ "${uid}" -lt 1000 || "${uid}" -ge 65534 ]] && continue
        [[ "${homedir}" != /home/* ]] && continue
        case "${shell}" in */nologin|*/false) continue ;; esac

        if [[ ! -d "${homedir}" ]]; then
            log "Creating ${homedir} for ${username} (uid=${uid})"
            mkdir -p "${homedir}"
            cp -a /etc/skel/. "${homedir}/" 2>/dev/null || true
        fi
        chown -R "${uid}:${gid}" "${homedir}"
        chmod 0750 "${homedir}"
    done < /etc/passwd
}

# End of the partition in the table on disk (last sector, 512-byte units)
table_end() { partx -g -s -o END --nr "$2" "$1" 2>/dev/null | tr -d ' '; }

grow_home() {
    local lock part_sys part_sys_disk disk part num disk_sectors end free problems fs_blocks fs_bsize part_sectors
    part_sys=$(readlink -f "/sys/dev/block/$(mountpoint -d /home)")
    if [[ ! -r "${part_sys}/partition" ]]; then
        log "/home is not a partition of its own, not resizing"
        return 1
    fi
    num=$(<"${part_sys}/partition")
    part=/dev/${part_sys##*/}
    part_sys_disk=${part_sys%/*}
    disk=/dev/${part_sys_disk##*/}

    if [[ "$(blkid -p -s PTTYPE -o value "${disk}")" != gpt || "${num}" -ne 5 ]]; then
        log "${disk} has the old 4-partition layout, not resizing; reflash the card"
        return 1
    fi

    # Lock the disk until this script ends. udev does not look at a locked disk
    # (https://systemd.io/BLOCK_DEVICE_LOCKING). Without the lock it can read the
    # superblock while the kernel changes it, see a wrong checksum and therefore
    # no label, and systemd then unmounts /home because its device is gone.
    exec {lock}< "${disk}" && flock -w 60 "${lock}" || { log "cannot lock ${disk}"; return 1; }

    # 1. Partition table. The last 33 sectors hold the backup GPT; less than
    #    1 MiB of free space is only alignment.
    disk_sectors=$(<"${part_sys_disk}/size")
    end=$(table_end "${disk}" "${num}")
    [[ "${end}" =~ ^[0-9]+$ ]] || { log "cannot read the partition table of ${disk}"; return 1; }
    free=$(( disk_sectors - 33 - 1 - end ))
    problems=$(LC_ALL=C sfdisk --dump "${disk}" 2>&1 >/dev/null)
    if [[ "${free}" -ge 2048 || "${problems}" == *GPT* ]]; then
        log "Growing ${part} on ${disk} by $(( free / 2048 )) MiB"
        # --no-reread: the disk is in use. The kernel is told in step 2.
        echo ', +' | sfdisk --no-reread --no-tell-kernel --force -q -N "${num}" "${disk}" >&2 \
            || { log "cannot write the partition table of ${disk}"; return 1; }
        sync "${disk}"
        end=$(table_end "${disk}" "${num}")
    fi

    # 2. Kernel view of the partition
    if [[ $(( $(<"${part_sys}/start") + $(<"${part_sys}/size") - 1 )) -ne "${end}" ]]; then
        partx -u --nr "${num}" "${disk}" || { log "the kernel refused the new size of ${part}"; return 1; }
    fi

    # 3. Filesystem
    part_sectors=$(<"${part_sys}/size")
    read -r fs_blocks fs_bsize < <(dumpe2fs -h "${part}" 2>/dev/null \
        | awk -F: '/^Block count/{c=$2} /^Block size/{s=$2} END{print c+0, s+0}')
    [[ "${fs_bsize}" -gt 0 ]] || { log "cannot read the filesystem of ${part}"; return 1; }
    if [[ $(( part_sectors * 512 / fs_bsize )) -gt "${fs_blocks}" ]]; then
        resize2fs "${part}" >&2 || { log "cannot grow the filesystem of ${part}"; return 1; }
        log "/home now fills the card"
    fi
}

ensure_homes
grow_home || { log "/home was not grown, retrying on the next boot"; exit 1; }
