#!/bin/sh
# The journal must not write to a log that something copies back into it: on the
# first production build BusyBox klogd and ForwardToKMsg=yes looped without end.
set -eu
cd "$(dirname "$0")/.."
fail() { echo "FAIL: $1" >&2; exit 1; }
grep -qx 'ForwardToKMsg=no' recipes-core/systemd/files/journald-zion.conf ||
    fail "journald forwards to the kernel log"
grep -qx 'VIRTUAL-RUNTIME_base-utils-syslog = ""' \
    recipes-core/packagegroups/packagegroup-core-boot.bbappend ||
    fail "the base system may install BusyBox syslogd and klogd"
echo "ok: one logger"
