SUMMARY = "Zion OTA agent — gRPC service that drives A/B swupdate"
DESCRIPTION = "On-device service for the Zion OTA desktop app. Listens on a local Unix \
socket (/run/zion-ota/agent.sock, group zion-ota) that is reached only through an SSH \
tunnel. Reports the A/B layout, receives a signed .swu, installs it into the inactive slot \
with swupdate, and reboots / confirms / rolls back on request."
HOMEPAGE = "https://github.com/soccentric-zion/Zion-OTA-Agent"
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://LICENSE;md5=73f1eb20517c55bf9493b7dd6e480788"

SRC_URI = " \
    git://github.com/soccentric-zion/Zion-OTA-Agent.git;protocol=https;branch=master \
    file://zion-ota-agent.tmpfiles \
"
require conf/zion-revisions.inc
SRCREV = "${ZION_SRCREV_ota_agent}"
PV = "0.1.0+git${SRCPV}"
S = "${WORKDIR}/git"

inherit cmake systemd pkgconfig useradd

DEPENDS = "protobuf protobuf-native grpc grpc-native abseil-cpp openssl"

EXTRA_OECMAKE = " \
    -DGRPC_CPP_PLUGIN=${STAGING_BINDIR_NATIVE}/grpc_cpp_plugin \
    -DPROTOC_EXECUTABLE=${STAGING_BINDIR_NATIVE}/protoc \
    -DZION_OTA_BUILD_TESTS=OFF \
"

# Newer protobuf pulls in abseil; same link workaround as zion-client.
LDFLAGS:append = " -Wl,--copy-dt-needed-entries"

# The device group whose members (user zion) may talk to the agent socket.
USERADD_PACKAGES = "${PN}"
# Fixed id, as in instrumentation.bb (ZION_FIXED_IDS in zion-image.bb).
GROUPADD_PARAM:${PN} = "-r -g 720 zion-ota"

do_install:append() {
    install -d ${D}${sysconfdir}/tmpfiles.d
    install -m 0644 ${WORKDIR}/zion-ota-agent.tmpfiles ${D}${sysconfdir}/tmpfiles.d/zion-ota-agent.conf
}

SYSTEMD_SERVICE:${PN} = "zion-ota-agent.service"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"

FILES:${PN} += "${sysconfdir}/tmpfiles.d/zion-ota-agent.conf ${nonarch_libdir}/systemd/system/zion-ota-agent.service"

# swupdate-client does the install; the swupdate daemon must be running.
RDEPENDS:${PN} = "swupdate swupdate-client"
