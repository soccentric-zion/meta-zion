SUMMARY = "Zion persistent home directory initialisation"
DESCRIPTION = "Creates /home/zion on first boot after the persistent home \
partition (p5) is mounted at /home, and grows it to fill the card."
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788"

SRC_URI = " \
    file://zion-data-init.sh \
    file://zion-data-init.service \
"


inherit systemd

SYSTEMD_SERVICE:${PN}     = "zion-data-init.service"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"

RDEPENDS:${PN} = " \
    bash gawk util-linux-blkid util-linux-flock util-linux-mountpoint util-linux-partx util-linux-sfdisk \
    e2fsprogs-dumpe2fs e2fsprogs-resize2fs \
"

do_install() {
    install -d ${D}${libdir}/zion-data-init
    install -m 0755 ${WORKDIR}/zion-data-init.sh \
                    ${D}${libdir}/zion-data-init/zion-data-init.sh

    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${WORKDIR}/zion-data-init.service \
                    ${D}${systemd_system_unitdir}/zion-data-init.service
}

FILES:${PN} += " \
    ${libdir}/zion-data-init/ \
    ${systemd_system_unitdir}/zion-data-init.service \
"
