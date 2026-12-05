SUMMARY = "Zion Client — gRPC daemon for IV&V hardware validation"
DESCRIPTION = "Daemon that streams HAL results to the Zion server and exposes \
the HAL service. Built against the pinned Zion-HAL sources (sibling checkout \
at ../Zion-HAL, as the upstream CMake expects)."
HOMEPAGE = "https://github.com/soccentric-zion/Zion-Client"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = " \
    git://github.com/soccentric-zion/Zion-Client.git;protocol=https;branch=master;name=client;destsuffix=Zion-Client \
    git://github.com/soccentric-zion/Zion-HAL.git;protocol=https;branch=master;name=hal;destsuffix=Zion-HAL \
"
SRCREV_client = "124ddf496a99d28a430ed8c7e7e31a3c11e8c319"
# Must be the HAL revision the Client was written against: its protos use the
# `acadia.stream` package. The older SRCREV pinned in zion-hal_git.bb (a2acd66)
# uses `zion.stream` and breaks the Client build.
SRCREV_hal = "18d849fe7f27b1f7c8af740eaf3aa77d622b2b28"
SRCREV_FORMAT = "client_hal"

PV = "0.1.0+git${SRCPV}"
S = "${WORKDIR}/Zion-Client"

inherit cmake systemd pkgconfig

DEPENDS = "protobuf protobuf-native grpc grpc-native abseil-cpp spdlog tomlplusplus yaml-cpp sqlite3"

OECMAKE_SOURCEPATH = "${S}"
OECMAKE_EXTRA_OECMAKE = " \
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
"
RDEPENDS:${PN} = "zion-hal"
