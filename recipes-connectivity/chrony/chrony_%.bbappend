# Zion time service: chrony only, systemd-timesyncd is not built (see
# recipes-core/systemd).
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI += " \
    file://chronyd.default \
    file://zion-reload.conf \
"

do_install:append() {
    install -d ${D}${sysconfdir}/default
    install -m 0644 ${WORKDIR}/chronyd.default ${D}${sysconfdir}/default/chronyd

    install -d ${D}${systemd_system_unitdir}/chronyd.service.d
    install -m 0644 ${WORKDIR}/zion-reload.conf \
                    ${D}${systemd_system_unitdir}/chronyd.service.d/zion-reload.conf

    # systemd-timedated finds the time service here (timedatectl set-ntp).
    install -d ${D}${systemd_unitdir}/ntp-units.d
    echo "chronyd.service" > ${D}${systemd_unitdir}/ntp-units.d/50-chronyd.list
}

FILES:${PN} += " \
    ${systemd_system_unitdir}/chronyd.service.d \
    ${systemd_unitdir}/ntp-units.d \
"
RDEPENDS:${PN} += "chronyc"
