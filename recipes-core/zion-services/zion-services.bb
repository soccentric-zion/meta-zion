SUMMARY = "Zion system health services (dmesg capture + disk usage monitor)"
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788"

SRC_URI = " \
    file://dmesg-capture.service \
    file://disk-usage-check.sh \
    file://disk-usage-check.service \
    file://disk-usage-check.timer \
    file://zion-healthcheck.sh \
    file://zion-healthcheck.service \
"

inherit allarch systemd

RDEPENDS:${PN} = "bash coreutils systemd util-linux util-linux-findmnt"

SYSTEMD_SERVICE:${PN} = " \
    dmesg-capture.service \
    disk-usage-check.service \
    disk-usage-check.timer \
    zion-healthcheck.service \
"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"

do_install() {
    install -d ${D}${sbindir}
    install -m 0755 ${WORKDIR}/disk-usage-check.sh \
                    ${D}${sbindir}/disk-usage-check.sh

    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${WORKDIR}/dmesg-capture.service \
                    ${D}${systemd_system_unitdir}/dmesg-capture.service
    install -m 0644 ${WORKDIR}/disk-usage-check.service \
                    ${D}${systemd_system_unitdir}/disk-usage-check.service
    install -m 0644 ${WORKDIR}/disk-usage-check.timer \
                    ${D}${systemd_system_unitdir}/disk-usage-check.timer
    install -m 0755 ${WORKDIR}/zion-healthcheck.sh ${D}${sbindir}/zion-healthcheck.sh
    install -m 0644 ${WORKDIR}/zion-healthcheck.service \
                    ${D}${systemd_system_unitdir}/zion-healthcheck.service
}

FILES:${PN} = " \
    ${sbindir}/disk-usage-check.sh \
    ${systemd_system_unitdir}/dmesg-capture.service \
    ${systemd_system_unitdir}/disk-usage-check.service \
    ${systemd_system_unitdir}/disk-usage-check.timer \
    ${sbindir}/zion-healthcheck.sh \
    ${systemd_system_unitdir}/zion-healthcheck.service \
"
