SUMMARY = "Zion OS image for agriculture deployments"
DESCRIPTION = "Full-featured embedded Linux image for the Zynq UltraScale+ platform with A/B OTA, gRPC, and hardware interface tools, tuned for the agriculture vertical."
LICENSE = "AGPL-3.0-only"

require recipes-core/images/zion-image.bb
require recipes-core/images/zion-image-common.inc

# Domain-specific packages for agriculture: GPS, CAN, field sensors, MQTT
IMAGE_INSTALL:append = " \
    gpsd can-utils libmodbus \
    mosquitto python3-paho-mqtt \
    python3-numpy \
"
