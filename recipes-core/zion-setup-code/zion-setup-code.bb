SUMMARY = "Zion setup code — proof of physical possession for the first administrator"
DESCRIPTION = "Creates the code that POST /api/v1/auth/first-boot asks for, and shows it on the \
serial console until it is used."
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788"

SRC_URI = " \
    file://zion-setup-code.sh \
    file://zion-setup-code.service \
    file://zion-setup-code.path \
    file://zion-setup-code.tmpfiles \
"

inherit allarch systemd

# The user webconfig and /pst/webconfig come from webconfigd, which depends on
# this package.
RDEPENDS:${PN} = "coreutils util-linux-agetty"

SYSTEMD_SERVICE:${PN} = "zion-setup-code.service zion-setup-code.path"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"

do_install() {
    install -d ${D}${libexecdir}
    install -m 0755 ${WORKDIR}/zion-setup-code.sh ${D}${libexecdir}/zion-setup-code

    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${WORKDIR}/zion-setup-code.service ${D}${systemd_system_unitdir}/
    install -m 0644 ${WORKDIR}/zion-setup-code.path ${D}${systemd_system_unitdir}/

    install -d ${D}${nonarch_libdir}/tmpfiles.d
    install -m 0644 ${WORKDIR}/zion-setup-code.tmpfiles \
                    ${D}${nonarch_libdir}/tmpfiles.d/zion-setup-code.conf

    # agetty reads /run/issue.d only when there is no /etc/issue, and the image
    # has one. Files in /etc/issue.d are always read.
    install -d ${D}${sysconfdir}/issue.d
    ln -s /run/issue.d/50-zion-setup-code.issue \
          ${D}${sysconfdir}/issue.d/50-zion-setup-code.issue
}

FILES:${PN} += "${nonarch_libdir}/tmpfiles.d ${sysconfdir}/issue.d"
