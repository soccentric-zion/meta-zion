#!/bin/sh
# zion-healthcheck — late-boot verification. Passes when hal_server is
# installed and zion-client is active. Logs the verdict to the
# journal (tag zion-healthcheck). It does not change the U-Boot environment:
# slot confirmation is an explicit operator action (zion-ota-agent ConfirmSlot).
# The verdict is also written to /run/zion/health, which ConfirmSlot consults.
log() { echo "$*" | systemd-cat -t zion-healthcheck -p "$1"; }
VERDICT=/run/zion/health
mkdir -p /run/zion
fail() { echo "FAIL: $*" > "$VERDICT"; echo "FAIL: $*" | systemd-cat -t zion-healthcheck -p err; exit 1; }

[ -x /usr/bin/hal_server ] || fail "Zion HAL (hal_server) missing"

i=0
while [ $i -lt 30 ]; do
    systemctl is-active --quiet zion-client.service && {
        echo "PASS: HAL present, zion-client active" > "$VERDICT"
        echo "PASS: HAL present, zion-client active" | systemd-cat -t zion-healthcheck -p info
        exit 0
    }
    i=$((i+1)); sleep 2
done
fail "zion-client not active after 60 s"
