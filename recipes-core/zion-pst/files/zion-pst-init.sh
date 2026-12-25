#!/bin/bash
# zion-pst-init — runs on every boot, right after /pst is mounted and before
# anything uses it.
#
#   1. /pst not mounted: make the empty mount point immutable, so no service
#      can write state to the root filesystem by mistake, and fail.
#   2. Files on /pst with the owner numbers of an older image: corrected by
#      zion-pst-owners.sh.
#   3. /pst/zion: made for user zion. Zion-Client keeps the board's own
#      client.conf (server_address) and id there.
#   4. /pst/machine-id: created once from the ID systemd made on first boot.
#      An update copies it into the new slot (post-install.sh), so systemd and
#      the journal already start with the right ID; a slot written in any
#      other way is corrected here, before D-Bus and networkd start.
#
# SSH host keys are made by sshdgenkeys.service (see zion-pst.bb). A factory
# reset is carried out by instr-factory-reset.service (Zion-Instrumentation).

set -uo pipefail
PST=${ZION_PST:-/pst}
ETC=${ZION_ETC:-/etc}

log() { echo "$*" >&2; }

# write_id <directory> <id> — atomic, safe across a power cut
write_id() {
    local tmp="$1/.machine-id.new"
    rm -f "${tmp}"
    printf '%s\n' "$2" > "${tmp}" && chmod 0444 "${tmp}" && sync "${tmp}" \
        && mv -f "${tmp}" "$1/machine-id" && sync "$1"
}
valid_id() { [[ "$1" =~ ^[0-9a-f]{32}$ && ! "$1" =~ ^0+$ ]]; }

if ! mountpoint -q "${PST}"; then
    mkdir -p "${PST}"
    chattr +i "${PST}" || log "cannot protect the empty ${PST} mount point"
    log "${PST} is not mounted: settings, accounts and keys are unavailable"
    exit 1
fi
chown root:root "${PST}" && chmod 0755 "${PST}" || exit 1

install -d -m 0700 -o root -g root "${PST}/ssh" || exit 1

# Not fatal either: without it the client uses the image's settings.
if zion=$(grep '^zion:' "${ETC}/passwd"); then
    IFS=: read -r _ _ uid gid _ <<< "${zion}"
    install -d -m 0750 -o "${uid}" -g "${gid}" "${PST}/zion" || log "cannot make ${PST}/zion"
fi

# Not fatal: a service that cannot read its files is better than no identity.
"${ZION_PST_OWNERS:-/usr/lib/zion-pst/zion-pst-owners.sh}" || log "some owners on ${PST} could not be corrected"

saved=$(cat "${PST}/machine-id" 2>/dev/null)
current=$(cat "${ETC}/machine-id" 2>/dev/null)
if valid_id "${saved}"; then
    if [[ "${current}" != "${saved}" ]]; then
        log "machine-id of this slot differs from ${PST}/machine-id, correcting it"
        write_id "${ETC}" "${saved}" || exit 1
    fi
elif valid_id "${current}"; then
    write_id "${PST}" "${current}" || exit 1
    log "machine-id saved in ${PST}"
else
    log "no valid machine-id"
    exit 1
fi
