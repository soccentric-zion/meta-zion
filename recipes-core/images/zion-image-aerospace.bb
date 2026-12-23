SUMMARY = "Zion OS image for aerospace deployments"
DESCRIPTION = "Full-featured embedded Linux image for the Zynq UltraScale+ platform with A/B OTA, gRPC, and hardware interface tools, tuned for the aerospace vertical."
LICENSE = "AGPL-3.0-only"

require recipes-core/images/zion-image.bb
require recipes-core/images/zion-image-common.inc

# Domain-specific packages for aerospace: GNSS/navigation, telemetry, CAN
IMAGE_INSTALL:append = " \
    gpsd chrony can-utils \
    python3-numpy python3-pandas \
"
