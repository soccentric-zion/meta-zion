SUMMARY = "Zion RPU (Cortex-R5F) link package group"
DESCRIPTION = "The Linux side of the Zion APU <-> RPU link (zion-apud, zion-apuctl and its systemd \
service) plus the packaged RPU firmware image (zion-link-rpu.elf, when ZION_RPU_FW_ELF is provided; \
see zion-rpu-app-firmware). The kernel remoteproc/rpmsg options are in recipes-kernel/linux/files/zion-base.cfg \
and the generic firmware loader is zion-rpu-loader."
HOMEPAGE = "https://github.com/soccentric-zion/Zion-OS"
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788"

inherit packagegroup

PACKAGES = "${PN}"
ALLOW_EMPTY:${PN} = "1"

RDEPENDS:${PN} = " \
    zion-apu \
    zion-rpu-app-firmware \
"
