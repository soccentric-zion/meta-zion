# openssh_%.bbappend — Zion SSH policy
#
# Ships a drop-in into /etc/ssh/sshd_config.d/ (oe-core's sshd_config has
# "Include /etc/ssh/sshd_config.d/*.conf" at the top, so this is applied
# first and wins over later defaults): no root login, keys only, keys and
# port from the device settings. See 50-zion.conf.
#
# The images decide whether sshd.socket is enabled (zion-image.bb): off in
# production until it is switched on in the device settings.

FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI += " \
    file://50-zion.conf \
    file://zion-authorized-keys \
"

do_install:append() {
    install -d ${D}${sysconfdir}/ssh/sshd_config.d
    install -m 0644 ${WORKDIR}/50-zion.conf \
                    ${D}${sysconfdir}/ssh/sshd_config.d/50-zion.conf
    # sshd requires that only root can write the command and its directories.
    install -d ${D}${libexecdir}
    install -m 0755 ${WORKDIR}/zion-authorized-keys ${D}${libexecdir}/zion-authorized-keys
}

FILES:${PN}-sshd += " \
    ${sysconfdir}/ssh/sshd_config.d \
    ${libexecdir}/zion-authorized-keys \
"
