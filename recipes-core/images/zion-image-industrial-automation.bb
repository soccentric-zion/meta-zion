SUMMARY = "Zion OS image for industrial-automation deployments"
DESCRIPTION = "Full-featured embedded Linux image for the Zynq UltraScale+ platform with A/B OTA, gRPC, and hardware interface tools, tuned for the industrial-automation vertical."
LICENSE = "AGPL-3.0-only"

require recipes-core/images/zion-image.bb
require recipes-core/images/zion-image-common.inc

# Domain-specific packages for industrial automation: Modbus, OPC-UA, MQTT
IMAGE_INSTALL:append = " \
    libmodbus open62541 \
    mosquitto python3-paho-mqtt \
"
