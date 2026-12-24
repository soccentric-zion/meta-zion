#!/bin/bash
# zion-pst-owners — gives every service its files on /pst back.
#
# User ids are fixed now (ZION_FIXED_IDS in zion-image.bb), but images before
# that numbered them differently, and files on /pst keep the old numbers. Runs
# from zion-pst-init on every boot, before any service that uses /pst.
#
# Goes by name, touches only what has a wrong owner, never follows a link and
# leaves hard-linked files alone. There is no state to keep: after a power cut
# the next boot does the rest.
set -uo pipefail
PST=${ZION_PST:-/pst}
ETC=${ZION_ETC:-/etc}
failed=0

# id_of <passwd|group> <name>
id_of() {
    local name id
    while IFS=: read -r name _ id _; do
        [[ "${name}" != "$2" ]] || { echo "${id}"; return; }
    done < "${ETC}/$1"
}

# own <directory> <user> <group> [find options]
own() {
    local dir="${PST}/$1" uid gid changed
    [[ -d "${dir}" && ! -L "${dir}" ]] || return 0
    uid=$(id_of passwd "$2"); gid=$(id_of group "$3")
    # An image without that service has nothing to say about its files.
    [[ -n "${uid}" && -n "${gid}" ]] || return 0
    changed=$(find -P "${dir}" -xdev "${@:4}" \( ! -uid "${uid}" -o ! -gid "${gid}" \) \
        \( -type d -o -links 1 \) -printf . -exec chown -h "${uid}:${gid}" {} +) || failed=1
    [[ -z "${changed}" ]] || echo "$1: ${#changed} entries given back to $2" >&2
}

own state            root             instr  -maxdepth 0
for d in istate networkd monitord hardware faults alarms telemetry ota backup; do
    own "state/${d}" "instr-${d}"     instr
done
own state/logs       instr-logmanager instr
own system           instr-istate     instr
own factory          instr-istate     instr
own backup           instr-backup     instr
own webconfig        webconfig        webconfig
own ssh              root             root
exit ${failed}
