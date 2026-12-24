SUMMARY = "Zion persistent partition (/pst): check, repair and first-boot setup"
DESCRIPTION = "Repairs /pst and /home before they are mounted, and keeps the machine-id and \
the SSH host keys on it so that they survive A/B updates."
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788"

SRC_URI = " \
    file://zion-pst-fsck.sh \
    file://zion-pst-fsck.service \
    file://zion-home-fsck.service \
    file://zion-pst-init.sh \
    file://zion-pst-owners.sh \
    file://zion-pst-init.service \
    file://sshdgenkeys-pst.conf \
    file://40-zion-hostkeys.conf \
"

inherit systemd

SYSTEMD_SERVICE:${PN} = "zion-pst-fsck.service zion-home-fsck.service zion-pst-init.service"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"

RDEPENDS:${PN} = " \
    bash coreutils findutils e2fsprogs e2fsprogs-e2fsck \
    util-linux-blkid util-linux-mountpoint \
"

do_install() {
    # Mount point
    install -d ${D}/pst

    install -d ${D}${nonarch_libdir}/zion-pst
    install -m 0755 ${WORKDIR}/zion-pst-fsck.sh ${D}${nonarch_libdir}/zion-pst/
    install -m 0755 ${WORKDIR}/zion-pst-init.sh ${D}${nonarch_libdir}/zion-pst/
    install -m 0755 ${WORKDIR}/zion-pst-owners.sh ${D}${nonarch_libdir}/zion-pst/

    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${WORKDIR}/zion-pst-fsck.service ${D}${systemd_system_unitdir}/
    install -m 0644 ${WORKDIR}/zion-home-fsck.service ${D}${systemd_system_unitdir}/
    install -m 0644 ${WORKDIR}/zion-pst-init.service ${D}${systemd_system_unitdir}/

    # SSH host keys on /pst. OpenSSH's own sshdgenkeys.service makes them; it is
    # started on every boot so that they exist before SSH is first enabled.
    install -d ${D}${sysconfdir}/ssh/sshd_config.d
    install -m 0644 ${WORKDIR}/40-zion-hostkeys.conf ${D}${sysconfdir}/ssh/sshd_config.d/
    install -d ${D}${systemd_system_unitdir}/sshdgenkeys.service.d
    install -m 0644 ${WORKDIR}/sshdgenkeys-pst.conf \
                    ${D}${systemd_system_unitdir}/sshdgenkeys.service.d/zion-pst.conf
    install -d ${D}${systemd_system_unitdir}/multi-user.target.wants
    ln -s ../sshdgenkeys.service ${D}${systemd_system_unitdir}/multi-user.target.wants/sshdgenkeys.service
}

FILES:${PN} += " \
    /pst \
    ${nonarch_libdir}/zion-pst/ \
    ${systemd_system_unitdir} \
    ${sysconfdir}/ssh/sshd_config.d/40-zion-hostkeys.conf \
"
