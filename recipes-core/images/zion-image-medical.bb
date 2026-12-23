SUMMARY = "Zion OS image for medical deployments"
DESCRIPTION = "Full-featured embedded Linux image for the Zynq UltraScale+ platform with A/B OTA, gRPC, and hardware interface tools, tuned for the medical vertical."
LICENSE = "AGPL-3.0-only"

require recipes-core/images/zion-image.bb
require recipes-core/images/zion-image-common.inc

# Domain-specific packages for medical: imaging, vision, data processing
IMAGE_INSTALL:append = " \
    opencv python3-pillow \
    python3-numpy \
"
