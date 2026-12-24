#!/bin/bash
# zion-pst-fsck and zion-pst-init: damage, missing partition, identity.
. /layer/tests/disk/lib.sh
FSCK=${LAYER}/recipes-core/zion-pst/files/zion-pst-fsck.sh
INIT=${LAYER}/recipes-core/zion-pst/files/zion-pst-init.sh
ID1=11111111111111111111111111111111
ID2=22222222222222222222222222222222
log=${WORK}/log
fsck() { in_root bash "${FSCK}" 4 pst > "${log}" 2>&1; }
OWNERS=${LAYER}/recipes-core/zion-pst/files/zion-pst-owners.sh
init() { in_root env ZION_PST_OWNERS="${OWNERS}" bash "${INIT}" > "${log}" 2>&1; }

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

# --- owners of an older image (all cases: tests/test-pst-owners.sh) ------------
echo 'webconfig:x:703:703::/:/bin/false' >> "${ROOT}/etc/passwd"; echo 'webconfig:x:703:' >> "${ROOT}/etc/group"
mkdir -p "${ROOT}/pst/webconfig"; echo x > "${ROOT}/pst/webconfig/config.db"; chown -R 980:987 "${ROOT}/pst/webconfig"
init || { cat "${log}"; fail "boot with old owners"; }
[[ "$(stat -c %u:%g "${ROOT}/pst/webconfig/config.db")" == 703:703 ]] || { cat "${log}"; fail "owner not corrected"; }
ok "files with the owner numbers of an older image are given back"

# --- a pending factory reset belongs to instr-factory-reset.service -------------
mkdir -p "${ROOT}"/pst/{webconfig,system}
echo x > "${ROOT}/pst/webconfig/.db"; echo x > "${ROOT}/pst/ssh/k"; touch "${ROOT}/pst/system/.factory-reset"
init || { cat "${log}"; fail "boot with a pending reset"; }
[[ -e "${ROOT}/pst/webconfig/.db" && -e "${ROOT}/pst/ssh/k" && -e "${ROOT}/pst/system/.factory-reset" ]] || fail "zion-pst-init took part in the reset"
ok "factory reset is left to Instrumentation"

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
