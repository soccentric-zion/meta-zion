SUMMARY = "Zion APU <-> RPU link daemon (RPMsg + FlatBuffers heartbeat)"
DESCRIPTION = "zion-apud runs on the Cortex-A53 cores and talks to the Cortex-R5F firmware \
(Zion-RPU) over an OpenAMP RPMsg endpoint using FlatBuffers messages: bidirectional heartbeat \
with logging, RPU status/control, and opt-in remoteproc firmware failover. Ships zion-apuctl, \
the configuration file and a systemd service."
HOMEPAGE = "https://github.com/soccentric-zion/Zion-APU"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=faed9bcc3b178f3d68ef2a8a4f3ad0bc"

SRC_URI = "git://github.com/soccentric-zion/Zion-APU.git;protocol=https;branch=develop"
SRCREV = "8454e4c99520f50290595fcce4dbeb1420e6e0bd"

PV = "0.1.0+git${SRCPV}"
# zion's pinned poky has no UNPACKDIR (older walnascar), so S stays under WORKDIR.
S = "${WORKDIR}/git"

DEPENDS = "flatbuffers flatbuffers-native"

inherit cmake systemd

# flatc must be the native one; the headers come from the target sysroot and are version-matched
# because both come from the same flatbuffers recipe. The config, unit and tmpfiles snippet are
# installed below with the right bitbake paths, so the CMake install of them is switched off.
# Warnings-as-errors is off: the toolchain is newer than the one the code is gated on in CI.
EXTRA_OECMAKE = " \
    -DZION_APU_BUILD_TESTS=OFF \
    -DZION_APU_FETCH_DEPS=OFF \
    -DZION_APU_INSTALL_DATA=OFF \
    -DZION_APU_WARNINGS_AS_ERRORS=OFF \
    -DZION_APU_BUILD_ID=${@d.getVar('SRCREV')[:7]} \
    -DFLATC_EXECUTABLE=${STAGING_BINDIR_NATIVE}/flatc \
    -DFLATBUFFERS_INCLUDE_DIR=${STAGING_INCDIR} \
"

do_install:append() {
    install -d ${D}${sysconfdir}/zion
    install -m 0644 ${S}/etc/zion-apud.conf ${D}${sysconfdir}/zion/zion-apud.conf

    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${S}/systemd/zion-apud.service ${D}${systemd_system_unitdir}/zion-apud.service
    # the unit starts ${bindir}/zion-apud; make that true whatever ${bindir} is
    sed -i -e 's|/usr/bin/zion-apud|${bindir}/zion-apud|' ${D}${systemd_system_unitdir}/zion-apud.service

    install -d ${D}${nonarch_libdir}/tmpfiles.d
    install -m 0644 ${S}/systemd/zion-apud.tmpfiles.conf ${D}${nonarch_libdir}/tmpfiles.d/zion-apud.conf
}

SYSTEMD_SERVICE:${PN} = "zion-apud.service"
# Attach-only by default: the daemon never loads or stops RPU firmware unless
# [remoteproc] manage = true is set in /etc/zion/zion-apud.conf. The unit only starts on
# machines that have /sys/class/remoteproc, and retries quietly until the RPU channel exists.
SYSTEMD_AUTO_ENABLE:${PN} = "enable"

CONFFILES:${PN} = "${sysconfdir}/zion/zion-apud.conf"
FILES:${PN} += " \
    ${sysconfdir}/zion \
    ${systemd_system_unitdir}/zion-apud.service \
    ${nonarch_libdir}/tmpfiles.d/zion-apud.conf \
"
