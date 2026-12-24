SUMMARY = "SSH that is always on, for developer images"
DESCRIPTION = "Installed by ZION_DEVELOPER_IMAGE only (zion-image.bb). A production image refuses it."
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788"

SRC_URI = " \
    file://zion-developer-ssh.socket \
    file://zion-developer-ssh@.service \
"

inherit allarch systemd

SYSTEMD_SERVICE:${PN} = "zion-developer-ssh.socket"
RDEPENDS:${PN} = "openssh-sshd"

do_install() {
    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${WORKDIR}/zion-developer-ssh.socket ${D}${systemd_system_unitdir}/
    install -m 0644 ${WORKDIR}/zion-developer-ssh@.service ${D}${systemd_system_unitdir}/
}

FILES:${PN} += "${systemd_system_unitdir}/zion-developer-ssh@.service"
