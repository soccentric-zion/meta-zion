SUMMARY = "Zion Client — gRPC daemon for IV&V hardware validation"
DESCRIPTION = "Daemon that streams HAL results to the Zion server and exposes \
the HAL service. Built against the Zion-HAL sources (sibling checkout \
at ../Zion-HAL, as the upstream CMake expects)."
HOMEPAGE = "https://github.com/soccentric-zion/Zion-Client"
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788"

SRC_URI = " \
    git://github.com/soccentric-zion/Zion-Client.git;protocol=https;branch=master;name=client;destsuffix=Zion-Client \
    git://github.com/soccentric-zion/Zion-HAL.git;protocol=https;branch=master;name=hal;destsuffix=Zion-HAL \
"
require conf/zion-revisions.inc
SRCREV_client = "${ZION_SRCREV_client}"
# The Client's protos must match the HAL's.
SRCREV_hal = "${ZION_SRCREV_hal}"
SRCREV_FORMAT = "client_hal"

PV = "0.1.0+git${SRCPV}"
S = "${WORKDIR}/Zion-Client"

inherit cmake systemd pkgconfig

DEPENDS = "protobuf protobuf-native grpc grpc-native abseil-cpp spdlog tomlplusplus yaml-cpp sqlite3"

OECMAKE_SOURCEPATH = "${S}"
EXTRA_OECMAKE = " \
    -DBUILD_TESTS=OFF \
    -DGRPC_CPP_PLUGIN=${STAGING_BINDIR_NATIVE}/grpc_cpp_plugin \
    -DPROTOC_EXECUTABLE=${STAGING_BINDIR_NATIVE}/protoc \
"

do_configure:prepend() {
    # Same workaround as zion-hal: use pkg-config for gRPC (the gRPC CMake
    # config re-includes protobuf and conflicts with the one already found).
    sed -i -e 's/find_package(gRPC CONFIG QUIET)/set(gRPC_FOUND FALSE)/' ${S}/CMakeLists.txt
    sed -i -e 's/find_package(gRPC CONFIG QUIET)/set(gRPC_FOUND FALSE)/' \
           -e 's/if(gRPC_FOUND)/if(FALSE)/' ${WORKDIR}/Zion-HAL/protos/CMakeLists.txt
}

CXXFLAGS:append = " -Wno-error=unused-result"
LDFLAGS:append = " -Wl,--copy-dt-needed-entries"

# The upstream unit runs as User=zion with StateDirectory=zion
SYSTEMD_SERVICE:${PN} = "zion-client.service"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"

FILES:${PN} += " \
    ${sysconfdir}/zion \
    ${nonarch_libdir}/systemd/system/zion-client.service \
    ${datadir}/zion \
"
RDEPENDS:${PN} = "zion-hal"
