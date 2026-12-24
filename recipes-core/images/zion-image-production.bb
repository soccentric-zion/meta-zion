SUMMARY = "Zion OS production image"
DESCRIPTION = "Zion platform base with HAL, the APU and RPU link, WebConfig and Instrumentation."
LICENSE = "AGPL-3.0-only"

ZION_VALIDATION_PACKAGES = ""
# No password login, no sudo, no debug tools (see zion-image.bb).
ZION_DEVELOPER_IMAGE = "0"

require recipes-core/images/zion-image.bb

# zion-apu and zion-rpu-app-firmware are also in packagegroup-zion-rpu.
# webconfigd comes from recipes-apps/webconfig (source: Zion-Configuration) and
# instrumentation from Zion-Instrumentation's yocto layer.
IMAGE_INSTALL:append = " \
    zion-hal zion-apu zion-rpu-app-firmware \
    webconfigd webconfig-static webconfig-schemas webconfig-manifest \
    instrumentation \
"
