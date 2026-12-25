#!/bin/bash
# zion-healthcheck — writes the device verdict to /run/zion/health every 15 s.
#
# First line:
#   PASS: ...      everything the image needs is running
#   FAIL: ...      what is wrong; zion-ota-agent rolls back a new slot on this
#   STARTING: ...  still booting, no verdict yet (at most GRACE seconds)
#   UNKNOWN: ...   the health check itself is not running
#
# The required units are listed in /usr/lib/zion/health.d/*.units (one per line,
# # starts a comment), written by the image recipe, so that a unit missing from
# the image is a FAIL and not simply overlooked.
#
# --stopped: called by systemd when the service ends, so that no old verdict
# stays behind.

set -uo pipefail

VERDICT=${ZION_HEALTH_FILE:-/run/zion/health}
UNITS_DIR=${ZION_HEALTH_UNITS:-/usr/lib/zion/health.d}
HAL=${ZION_HAL:-/usr/lib/libacu_full_test_shared.so.1}
PST=${ZION_PST:-/pst}
INTERVAL=${ZION_HEALTH_INTERVAL:-15}
GRACE=${ZION_HEALTH_GRACE:-120}     # seconds from the start of the check
RECHECK=${ZION_HEALTH_RECHECK:-5}   # a unit may be restarting; look again

publish() {
    mkdir -p "$(dirname "${VERDICT}")"
    printf '%s\n' "$1" > "${VERDICT}.new" && chmod 0644 "${VERDICT}.new" && mv -f "${VERDICT}.new" "${VERDICT}"
}

if [[ "${1:-}" == --stopped ]]; then
    publish "UNKNOWN: health check is not running"
    exit 0
fi

mapfile -t UNITS < <(cat "${UNITS_DIR}"/*.units 2>/dev/null | sed 's/#.*//; s/[[:space:]]//g; /^$/d' | sort -u)

declare -A RESTARTS=() LOOPING=()

declare -A STATE=() STARTS=()

# One systemctl for all units, not one each: this runs for as long as the device
# does. The answers come in the order of the units, with an empty line between.
read_units() {
    local line i=0
    STATE=() STARTS=()
    [[ ${#UNITS[@]} -gt 0 ]] || return 0
    while IFS= read -r line; do
        case "${line}" in
            "") i=$((i + 1)) ;;
            ActiveState=*) STATE[${UNITS[i]}]=${line#*=} ;;
            NRestarts=*) STARTS[${UNITS[i]}]=${line#*=} ;;
        esac
    done < <(timeout 10 systemctl show -p ActiveState -p NRestarts -- "${UNITS[@]}" 2>/dev/null)
}

inactive_units() {  # prints the required units that were not active in read_units
    local unit
    for unit in "${UNITS[@]}"; do
        [[ "${STATE[${unit}]:-}" == active ]] || echo "${unit} is ${STATE[${unit}]:-unknown}"
    done
}

# A unit that crashes a few seconds after each start looks active most of the
# time. It is reported when it was restarted in two intervals in a row.
count_restarts() {
    local unit n
    for unit in "${UNITS[@]}"; do
        n=${STARTS[${unit}]:-0}
        [[ "${n}" =~ ^[0-9]+$ ]] || n=0
        if [[ -n "${RESTARTS[${unit}]:-}" && "${n}" -gt "${RESTARTS[${unit}]}" ]]; then
            LOOPING[${unit}]=$(( ${LOOPING[${unit}]:-0} + 1 ))
        else
            LOOPING[${unit}]=0
        fi
        RESTARTS[${unit}]=${n}
    done
}

# The options of the filesystem, not of the mount: the unit's sandbox shows every
# mount read-only, and ext4 turns itself read-only (errors=remount-ro) here.
pst_ok() {
    local options
    options=",$(findmnt -n -o FS-OPTIONS --mountpoint "${PST}" 2>/dev/null),"
    [[ "${options}" == *,rw,* && "${options}" != *,emergency_ro,* ]]
}

istate_needed() { [[ " ${UNITS[*]} " == *" instr-istate.service "* ]]; }

check() {  # prints the problems, one per line
    local unit problems
    [[ ${#UNITS[@]} -gt 0 ]] || echo "no required units are listed in ${UNITS_DIR}"
    [[ -x "${HAL}" ]] || echo "Zion HAL (${HAL}) is missing"
    pst_ok || echo "${PST} is not mounted read-write"
    problems=$(inactive_units)
    if [[ -n "${problems}" ]]; then
        sleep "${RECHECK}"
        read_units
        inactive_units
    fi
    for unit in "${UNITS[@]}"; do
        [[ "${LOOPING[${unit}]:-0}" -ge 2 ]] && echo "${unit} keeps restarting"
    done
    # One late answer on a busy device is not a fault: ask again, with more time,
    # before saying so. Once it is a FAIL, ask only once: zion-ota-agent ignores a
    # verdict that is not renewed within 45 s.
    if istate_needed && ! timeout 5 istate_ctrl status > /dev/null 2>&1; then
        if [[ "${last}" != *"istate does not answer"* ]]; then
            sleep "${RECHECK}"
            timeout 10 istate_ctrl status > /dev/null 2>&1 && return
        fi
        echo "istate does not answer"
    fi
}

last=""
started=${SECONDS}
settled=false
# The first check can take a while on a busy boot; never leave the file missing.
publish "STARTING: first check is running"
while true; do
    read_units
    count_restarts
    problems=$(check | paste -sd ';' | sed 's/;/; /g')
    if [[ -z "${problems}" ]]; then
        settled=true
        verdict="PASS: ${#UNITS[@]} required services active"
    elif [[ "${settled}" == false && $(( SECONDS - started )) -lt "${GRACE}" ]]; then
        verdict="STARTING: ${problems}"
    else
        settled=true
        verdict="FAIL: ${problems}"
    fi
    publish "${verdict}"
    if [[ "${verdict}" != "${last}" ]]; then
        # <3> and <6> set the journal priority
        case "${verdict}" in FAIL*) echo "<3>${verdict}" ;; *) echo "<6>${verdict}" ;; esac
        last=${verdict}
    fi
    sleep "${INTERVAL}"
done
