# Helpers for the disk tests: a card with the partition numbers of
# wic/sdimage-zynqmp.wks, smaller, on a loop device.
# shellcheck shell=bash disable=SC2034
set -uo pipefail
LAYER=/layer
WORK=/work
CARD=${WORK}/card
LOOP=""

fail() { echo "  FAILED: $*" >&2; exit 1; }
ok() { echo "  ok: $*"; }

cleanup() {
    cd /
    umount -R "${ROOT:-/nonexistent}" 2>/dev/null
    umount /home /pst 2>/dev/null
    [[ -n "${LOOP}" ]] && losetup -d "${LOOP}" 2>/dev/null
}
trap cleanup EXIT

# make_card <card size> [gpt|old]
make_card() {
    local image_mb=900
    rm -f "${CARD}"
    truncate -s ${image_mb}M "${CARD}"
    if [[ "${2:-gpt}" == gpt ]]; then
        sfdisk -q "${CARD}" <<-EOF
		label: gpt
		start=8192, size=65536, name=boot, attrs=LegacyBIOSBootable
		size=131072, name=rootfs-a
		size=131072, name=rootfs-b
		size=655360, name=pst
		size=655360, name=home
		EOF
    else
        sfdisk -q "${CARD}" <<-EOF
		label: dos
		start=8192, size=65536, type=c, bootable
		size=131072
		size=131072
		size=262144
		EOF
    fi
    truncate -s "$1" "${CARD}"          # a card larger than the image
    attach
    mkfs.vfat -n boot "${LOOP}p1" > /dev/null 2>&1
    mke2fs -q -F -t ext4 -L rootfs-a "${LOOP}p2"
    mke2fs -q -F -t ext4 -L rootfs-b "${LOOP}p3"
    if [[ "${2:-gpt}" == gpt ]]; then
        mke2fs -q -F -t ext4 -L pst "${LOOP}p4"
        mke2fs -q -F -t ext4 -L home "${LOOP}p5"
    else
        mke2fs -q -F -t ext4 -L home "${LOOP}p4"
    fi
}
attach() {
    LOOP=$(losetup -f -P --show "${CARD}") || fail "losetup"
    # The host's udev may read the table again and recreate the nodes.
    local i seen=0
    for i in $(seq 100); do
        if [[ -b "${LOOP}p4" ]]; then seen=$(( seen + 1 )); else seen=0; fi
        [[ ${seen} -ge 5 ]] && return
        sleep 0.05
    done
}
detach() { losetup -d "${LOOP}"; LOOP=""; }
part_size() { blockdev --getsize64 "${LOOP}p$1"; }
gpt_clean() {  # both GPT copies valid and the backup at the end of the card
    local out
    out=$(sfdisk --dump "${LOOP}" 2>&1 >/dev/null)
    [[ -z "${out}" ]] || fail "partition table: ${out}"
    [[ "$(dd if="${LOOP}" bs=512 skip=$(( $(blockdev --getsz "${LOOP}") - 1 )) count=1 2>/dev/null | head -c 8)" == "EFI PART" ]] \
        || fail "no backup GPT in the last sector"
}

# mount_root <partition> — boots nothing, but makes that slot "/" for in_root,
# with the tools of the container.
ROOT=${WORK}/root
mount_root() {
    local d
    mkdir -p "${ROOT}"; mount "${LOOP}p$1" "${ROOT}" || fail "mount slot"
    mkdir -p "${ROOT}"/{usr,etc,dev,sys,proc,run,tmp,boot,pst,home,layer}
    for d in bin sbin lib lib64; do ln -sfn "usr/$d" "${ROOT}/$d"; done
    for d in usr sys layer; do mount --rbind "/$d" "${ROOT}/$d"; done
    # Its own /dev: the scripts under test create links there.
    mount -t tmpfs tmpfs "${ROOT}/dev"
    cp -a /dev/{null,zero,full,random,urandom,fd,stdin,stdout,stderr} "${LOOP}" "${LOOP}"p* "${ROOT}/dev/"
    mount -t proc proc "${ROOT}/proc"; mount -t tmpfs tmpfs "${ROOT}/run"
    cp /etc/passwd /etc/group /etc/ld.so.cache "${ROOT}/etc/"
    mount "${LOOP}p1" "${ROOT}/boot"
}
in_root() { chroot "${ROOT}" "$@"; }
umount_root() { umount -R "${ROOT}" || fail "umount slot"; }

# --- slots, as U-Boot and the early boot see them
FILES=${LAYER}/recipes-swupdate/zion-swupdate-config/files
log=${WORK}/log
reboot_slot() {  # what boot.cmd.zion does, then the early boot of Linux
    [[ -e "${ROOT}/usr/bin" ]] && umount_root
    mount "${LOOP}p1" /mnt; local n=2; [[ -e /mnt/slot_b ]] && n=3; umount /mnt
    mount_root "$n"; mount "${LOOP}p4" "${ROOT}/pst"
    in_root bash "${FILES}/boot-watchdog.sh" > "${log}" 2>&1 || { cat "${log}"; fail "boot-watchdog"; }
}
running() { [[ "$(findmnt -n -o SOURCE "${ROOT}")" == *p3 ]] && echo b || echo a; }
bootfs() { mount -o remount,rw "${ROOT}/boot"; "$@"; mount -o remount,ro "${ROOT}/boot"; }
mark_confirmed() { sed -i s/confirmed=false/confirmed=true/ "${ROOT}/boot/boot_state"; touch "${ROOT}/boot/boot_ok"; }
confirm() { bootfs mark_confirmed; }
