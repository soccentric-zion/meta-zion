#!/bin/bash
# zion-pst-fsck and zion-pst-init: damage, missing partition, identity,
# factory reset.
. /layer/tests/disk/lib.sh
FSCK=${LAYER}/recipes-core/zion-pst/files/zion-pst-fsck.sh
INIT=${LAYER}/recipes-core/zion-pst/files/zion-pst-init.sh
ID1=11111111111111111111111111111111
ID2=22222222222222222222222222222222
log=${WORK}/log
fsck() { in_root bash "${FSCK}" 4 pst > "${log}" 2>&1; }
init() { in_root bash "${INIT}" > "${log}" 2>&1; }

make_card 1G; mount_root 2
fsck || { cat "${log}"; fail "healthy partition"; }
mount "${LOOP}p4" "${ROOT}/pst"; echo data > "${ROOT}/pst/keep"; sync; umount "${ROOT}/pst"

dd if=/dev/urandom of="${LOOP}p4" bs=1k seek=1 count=1 conv=notrunc 2>/dev/null
[[ -z "$(blkid -p -s LABEL -o value "${LOOP}p4")" ]] || fail "label survived"
fsck || { cat "${log}"; fail "damaged superblock"; }
[[ "$(blkid -p -s LABEL -o value "${LOOP}p4")" == pst ]] || fail "label not restored"
mount "${LOOP}p4" "${ROOT}/pst"; [[ "$(cat "${ROOT}/pst/keep")" == data ]] || fail "data lost"
ok "damaged superblock is repaired, label and data are back"

dd if=/dev/urandom of="${LOOP}p5" bs=1k seek=1 count=1 conv=notrunc 2>/dev/null
in_root bash "${FSCK}" 5 home > "${log}" 2>&1 || { cat "${log}"; fail "damaged /home"; }
[[ "$(blkid -p -s LABEL -o value "${LOOP}p5")" == home ]] || fail "label of /home not restored"
ok "/home is repaired the same way"

# --- identity -----------------------------------------------------------------
echo ${ID1} > "${ROOT}/etc/machine-id"
init || { cat "${log}"; fail "first boot"; }
[[ "$(cat "${ROOT}/pst/machine-id")" == "${ID1}" && "$(stat -c %a "${ROOT}/pst/machine-id")" == 444 ]] || fail "machine-id not saved"
[[ "$(stat -c %a:%u "${ROOT}/pst/ssh")" == 700:0 ]] || fail "/pst/ssh"
echo ${ID2} > "${ROOT}/etc/machine-id"; init || fail "other slot"
[[ "$(cat "${ROOT}/etc/machine-id")" == "${ID1}" ]] || fail "machine-id not corrected"
: > "${ROOT}/pst/machine-id"; init || fail "empty saved id"
[[ "$(cat "${ROOT}/pst/machine-id")" == "${ID1}" ]] || fail "empty id not replaced"
ok "machine-id is saved once and corrected in the other slot"

# --- factory reset ------------------------------------------------------------
mkdir -p "${ROOT}"/pst/{webconfig/certs,system}
echo x > "${ROOT}/pst/webconfig/certs/key"; echo x > "${ROOT}/pst/webconfig/.db"; echo x > "${ROOT}/pst/ssh/k"
echo x > "${ROOT}/pst/system/other"; ln -s /pst/keep "${ROOT}/pst/webconfig/link"
init || fail "no reset pending"; [[ -e "${ROOT}/pst/webconfig/.db" ]] || fail "erased without a marker"
touch "${ROOT}/pst/system/factory-reset-pending"
init || { cat "${log}"; fail "factory reset"; }
[[ -d "${ROOT}/pst/webconfig" && -z "$(ls -A "${ROOT}/pst/webconfig")" && -z "$(ls -A "${ROOT}/pst/ssh")" ]] || fail "not erased"
[[ ! -e "${ROOT}/pst/system/factory-reset-pending" && -e "${ROOT}/pst/system/other" && -e "${ROOT}/pst/keep" ]] || fail "wrong files"
[[ "$(cat "${ROOT}/pst/machine-id")" == "${ID1}" ]] || fail "identity lost"
ok "factory reset"

# --- not mountable --------------------------------------------------------------
umount "${ROOT}/pst"
init && fail "unmounted /pst reported as good"
touch "${ROOT}/pst/stray" 2>/dev/null && fail "state can be written to the root filesystem"
dd if=/dev/zero of="${LOOP}p4" bs=1M conv=notrunc 2>/dev/null
fsck && fail "blank partition reported as good"
grep -q "not repairable" "${log}" || { cat "${log}"; fail "message"; }
[[ -z "$(blkid -p -s TYPE -o value "${LOOP}p4")" ]] || fail "blank partition was formatted"
ok "missing filesystem: reported, not formatted, mount point protected"
chattr -i "${ROOT}/pst"; umount_root; detach

make_card 1G old; mount_root 2
fsck && fail "old layout accepted"
grep -q "old card layout" "${log}" || { cat "${log}"; fail "message"; }
ok "/home of the old layout is not touched"
