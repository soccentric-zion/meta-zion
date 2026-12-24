# Persistent journal for Zion devices.
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI += "file://journald-zion.conf"

# chrony is the only time service.
PACKAGECONFIG:remove = "timesyncd"

do_install:append() {
    install -d ${D}${sysconfdir}/systemd/journald.conf.d
    install -m 0644 ${WORKDIR}/journald-zion.conf \
                    ${D}${sysconfdir}/systemd/journald.conf.d/zion.conf
}

FILES:${PN} += "${sysconfdir}/systemd/journald.conf.d/"

INSANE_SKIP:${PN} += "empty-dirs"
