#!/bin/bash
# swupdate-bootcheck.sh — last safety net for a slot on trial.
#
# zion-ota-agent confirms the slot (/boot/boot_ok and confirmed=true) once
# /run/zion/health has been PASS for 60 s, and rolls back on FAIL or after
# 10 minutes without a verdict. If the slot is still on trial when
# swupdate-bootcheck.timer runs this, 15 minutes after boot, the agent itself
# does not work in the new system: roll back.

set -euo pipefail
exec /usr/sbin/boot-watchdog.sh --expire
