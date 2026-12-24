SUMMARY = "Zion OS production image"
DESCRIPTION = "Zion platform base with HAL, the APU and RPU link, WebConfig and Instrumentation."
LICENSE = "AGPL-3.0-only"

ZION_VALIDATION_PACKAGES = ""
# No password login, no sudo, no debug tools (see zion-image.bb).
ZION_DEVELOPER_IMAGE = "0"
ZION_REQUIRE_ALL_IDS = "1"

# Checked by zion-healthcheck (see zion-image.bb).
ZION_HEALTH_UNITS = " \
    zion-ota-agent.service webconfigd.service zion-apud.service \
    instr-istate.service instr-alarms.service instr-backup.service \
    instr-faults.service instr-hardware.service instr-logmanager.service \
    instr-monitord.service instr-networkd.service instr-ota.service \
    instr-telemetry.service \
"

require recipes-core/images/zion-image.bb

# zion-apu and zion-rpu-app-firmware are also in packagegroup-zion-rpu.
# webconfigd comes from recipes-apps/webconfig (source: Zion-Configuration) and
# instrumentation from Zion-Instrumentation's yocto layer.
IMAGE_INSTALL:append = " \
    zion-hal zion-apu zion-rpu-app-firmware \
    webconfigd webconfig-static webconfig-schemas webconfig-manifest \
    instrumentation \
"

# Groups that other packages own, see sysusers.d/instrumentation.conf.
EXTRA_USERS_PARAMS:append = "; usermod -a -G gpio,input,dialout instr-hardware; \
    usermod -a -G systemd-journal instr-logmanager; \
    usermod -a -G systemd-network instr-networkd"
