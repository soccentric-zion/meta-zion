#!/bin/sh
# zion-healthcheck — late-boot verification. Passes when hal_server is
# installed and the image's main service is active: zion-client on images that
# ship it (IV&V), otherwise webconfigd (production). Logs the verdict to the
# journal (tag zion-healthcheck). It does not change the U-Boot environment:
# slot confirmation is an explicit operator action (zion-ota-agent ConfirmSlot).
# The verdict is also written to /run/zion/health, which ConfirmSlot consults.
log() { echo "$*" | systemd-cat -t zion-healthcheck -p "$1"; }
VERDICT=/run/zion/health
mkdir -p /run/zion
fail() { echo "FAIL: $*" > "$VERDICT"; echo "FAIL: $*" | systemd-cat -t zion-healthcheck -p err; exit 1; }

[ -x /usr/bin/hal_server ] || fail "Zion HAL (hal_server) missing"

SERVICE=webconfigd.service
systemctl cat zion-client.service >/dev/null 2>&1 && SERVICE=zion-client.service

i=0
while [ $i -lt 30 ]; do
    systemctl is-active --quiet "$SERVICE" && {
        echo "PASS: HAL present, $SERVICE active" > "$VERDICT"
        echo "PASS: HAL present, $SERVICE active" | systemd-cat -t zion-healthcheck -p info
        exit 0
    }
    i=$((i+1)); sleep 2
done
fail "$SERVICE not active after 60 s"
