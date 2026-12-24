SUMMARY     = "SWUpdate runtime configuration and A/B OTA helper scripts for Zynq KR260"
DESCRIPTION = "Installs swupdate.cfg, slot-detection / boot-slot scripts, a \
               systemd drop-in that enables the Mongoose web UI on port 8080, \
               boot-watchdog for rollback counter, health-check service, and \
               startup wrapper with optional signing + web UI auth."
LICENSE     = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788"

SRC_URI = " \
    file://swupdate.cfg \
    file://swupdate-bootcheck.sh \
    file://swupdate-bootcheck.service \
    file://swupdate-bootcheck.timer \
    file://swupdate-webui.conf \
    file://swupdate-socket.conf \
    file://boot-watchdog.sh \
    file://boot-watchdog.service \
    file://swupdate-start.sh \
    file://bootcount-reset.sh \
    file://bootcount-reset.service \
    file://fw_env.config \
    file://60-zion-uboot-env.rules \
    file://swupdate-public.pem \
"


inherit systemd

# One revision per board: a kernel, device tree and root filesystem built for one
# board must not be installed on another. pack-swu.sh writes the same value into
# sw-description.
PACKAGE_ARCH = "${MACHINE_ARCH}"
ZION_HWREV ?= ""
ZION_HWREV:k26-smk-kv-sdt = "kv260-1.0"
ZION_HWREV:k26-smk-kr-sdt = "kr260-1.0"

SYSTEMD_SERVICE:${PN} = " \
    swupdate-bootcheck.timer \
    boot-watchdog.service \
    bootcount-reset.service \
"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"

# e2fsprogs, coreutils and util-linux tools are used by the scripts in every .swu.
RDEPENDS:${PN} = " \
    swupdate bash coreutils util-linux openssl openssl-bin libubootenv udev \
    util-linux-blkid util-linux-findmnt util-linux-mountpoint \
    e2fsprogs-e2fsck e2fsprogs-resize2fs e2fsprogs-tune2fs \
"

do_install() {
    # swupdate main config
    install -d ${D}${sysconfdir}/swupdate
    install -m 0644 ${WORKDIR}/swupdate.cfg \
                    ${D}${sysconfdir}/swupdate/swupdate.cfg

    # Board name + revision, matched against hardware-compatibility in
    # sw-description. Without this file swupdate rejects every package.
    [ -n "${ZION_HWREV}" ] || bbfatal "ZION_HWREV is not set for ${MACHINE}"
    echo "zion ${ZION_HWREV}" > ${D}${sysconfdir}/hwrevision
    chmod 0644 ${D}${sysconfdir}/hwrevision

    # A/B slot helper scripts
    install -d ${D}${libdir}/swupdate
    install -m 0755 ${WORKDIR}/swupdate-bootcheck.sh \
                    ${D}${libdir}/swupdate/swupdate-bootcheck.sh
    install -m 0755 ${WORKDIR}/bootcount-reset.sh \
                    ${D}${libdir}/swupdate/bootcount-reset.sh

    # Boot watchdog
    install -d ${D}${sbindir}
    install -m 0755 ${WORKDIR}/boot-watchdog.sh \
                    ${D}${sbindir}/boot-watchdog.sh

    # swupdate startup wrapper
    install -m 0755 ${WORKDIR}/swupdate-start.sh \
                    ${D}${sbindir}/swupdate-start.sh

    # systemd units
    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${WORKDIR}/swupdate-bootcheck.service \
                    ${D}${systemd_system_unitdir}/swupdate-bootcheck.service
    install -m 0644 ${WORKDIR}/swupdate-bootcheck.timer \
                    ${D}${systemd_system_unitdir}/swupdate-bootcheck.timer
    install -m 0644 ${WORKDIR}/boot-watchdog.service \
                    ${D}${systemd_system_unitdir}/boot-watchdog.service
    install -m 0644 ${WORKDIR}/bootcount-reset.service \
                    ${D}${systemd_system_unitdir}/bootcount-reset.service

    # Drop-in: replace ExecStart with swupdate-start.sh wrapper
    install -d ${D}${systemd_system_unitdir}/swupdate.service.d
    install -m 0644 ${WORKDIR}/swupdate-webui.conf \
                    ${D}${systemd_system_unitdir}/swupdate.service.d/webui.conf
    install -d ${D}${systemd_system_unitdir}/swupdate.socket.d
    install -m 0644 ${WORKDIR}/swupdate-socket.conf \
                    ${D}${systemd_system_unitdir}/swupdate.socket.d/zion.conf

    # fw_printenv/fw_setenv config for the U-Boot env in the QSPI
    # "U-Boot storage variables" partitions (see fw_env.config header)
    install -m 0644 ${WORKDIR}/fw_env.config \
                    ${D}${sysconfdir}/fw_env.config

    # udev rule: stable /dev/zion/uboot-env{,-redund} symlinks from the
    # QSPI MTD partition names (fw_env.config references these)
    install -d ${D}${sysconfdir}/udev/rules.d
    install -m 0644 ${WORKDIR}/60-zion-uboot-env.rules \
                    ${D}${sysconfdir}/udev/rules.d/60-zion-uboot-env.rules

    # SWUpdate RSA public key for signature verification
    install -m 0644 ${WORKDIR}/swupdate-public.pem \
                    ${D}${sysconfdir}/swupdate/swupdate-public.pem
}

FILES:${PN} += " \
    ${sysconfdir}/swupdate/ \
    ${sysconfdir}/fw_env.config \
    ${sysconfdir}/hwrevision \
    ${sysconfdir}/udev/rules.d/60-zion-uboot-env.rules \
    ${libdir}/swupdate/ \
    ${sbindir}/boot-watchdog.sh \
    ${sbindir}/swupdate-start.sh \
    ${systemd_system_unitdir}/swupdate-bootcheck.service \
    ${systemd_system_unitdir}/swupdate-bootcheck.timer \
    ${systemd_system_unitdir}/boot-watchdog.service \
    ${systemd_system_unitdir}/bootcount-reset.service \
    ${systemd_system_unitdir}/swupdate.service.d/ \
    ${systemd_system_unitdir}/swupdate.socket.d/ \
    ${sysconfdir}/swupdate/swupdate-public.pem \
"
