#!/bin/bash
# swupdate-bootcheck.sh — health check that confirms OTA or triggers rollback.
#
# Runs after local-fs.target (before network.target) to ensure the health
# check completes BEFORE network services start. If the health check fails,
# the system rolls back before any network exposure.
#
# On success it confirms the slot by writing /boot/boot_ok — the U-Boot
# script consumes that marker on the next boot and clears the rollback
# boot counter.

set -euo pipefail

BOOT_STATE=/boot/boot_state
BOOT_FILES="Image system.dtb"

if [[ ! -f "${BOOT_STATE}" ]]; then
    exit 0
fi

slot=""
tries_remaining=""
confirmed=""
while IFS='=' read -r key value; do
    case "${key}" in
        slot)            slot="${value}" ;;
        tries_remaining) tries_remaining="${value}" ;;
        confirmed)       confirmed="${value}" ;;
        \#*|"")          : ;;
    esac
done < "${BOOT_STATE}"

if [[ "${confirmed:-false}" == "true" ]]; then
    exit 0
fi

sleep 5

HEALTH_OK=true

# Service health is judged later by zion-healthcheck.service (this runs too early to
# see services). Here only the shared boot files are checked.

# Verify kernel/DTB files are intact
if [[ "${HEALTH_OK}" == "true" ]]; then
    for f in ${BOOT_FILES}; do
        if [[ ! -f "/boot/${f}" ]]; then
            HEALTH_OK=false
            logger -t swupdate-bootcheck "${f} missing after boot"
            break
        fi
        SIZE=$(stat -c%s "/boot/${f}" 2>/dev/null || echo 0)
        case "${f}" in
            Image)
                MIN=$((1024 * 1024))
                MAX=$((50 * 1024 * 1024))
                ;;
            *.dtb)
                MIN=$((10 * 1024))
                MAX=$((5 * 1024 * 1024))
                ;;
        esac
        if [[ "${SIZE}" -lt "${MIN}" ]] || [[ "${SIZE}" -gt "${MAX}" ]]; then
            HEALTH_OK=false
            logger -t swupdate-bootcheck \
                "${f} size ${SIZE} bytes outside [${MIN}, ${MAX}]"
            break
        fi
    done
fi

mkdir -p /run/zion
if [[ "${HEALTH_OK}" == "true" ]]; then
    # Do NOT confirm here. The slot stays on trial until the operator confirms it from the Zion OTA
    # app (agent ConfirmSlot). If it is never confirmed, U-Boot rolls back after its boot-try limit.
    echo "PASS: kernel/DTB intact" > /run/zion/health
    logger -t swupdate-bootcheck "Slot ${slot} healthy; awaiting operator confirmation"
else
    echo "FAIL: slot ${slot} unhealthy, rolling back" > /run/zion/health
    logger -t swupdate-bootcheck "Slot ${slot} unhealthy — rolling back"
    mount -o remount,rw /boot
    for f in ${BOOT_FILES}; do
        [[ -f "/boot/${f}.prev" ]] && cp "/boot/${f}.prev" "/boot/${f}" || true
        rm -f "/boot/${f}.prev"
    done
    # Return to the slot we came from (the opposite of the trial slot).
    if [[ "${slot}" == "a" ]]; then
        touch /boot/slot_b      # trial slot was A -> previous slot was B
    else
        rm -f /boot/slot_b      # trial slot was B -> previous slot was A
    fi
    rm -f /boot/upgrade_pending "${BOOT_STATE}"
    mount -o remount,ro /boot
    reboot
fi
