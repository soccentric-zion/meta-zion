SUMMARY = "Zion connectivity — DHCP on Ethernet, WiFi (wpa_supplicant) and Bluetooth"
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788"

SRC_URI = " \
    file://10-eth.network \
    file://05-end0.network \
    file://10-eth-vlan10.netdev \
    file://11-eth-vlan10.network \
    file://70-zion-hw.rules \
    file://20-wlan.network \
    file://wpa_supplicant-wlan0.conf \
    file://80-zion-connectivity.preset \
"

RDEPENDS:${PN} = "wpa-supplicant bluez5 systemd"

do_install() {
    install -d ${D}${sysconfdir}/systemd/network
    install -m 0644 ${WORKDIR}/10-eth.network \
                    ${D}${sysconfdir}/systemd/network/10-eth.network
    for f in 05-end0.network 10-eth-vlan10.netdev 11-eth-vlan10.network; do
        install -m 0644 ${WORKDIR}/$f ${D}${sysconfdir}/systemd/network/$f
    done
    install -d ${D}${sysconfdir}/udev/rules.d
    install -m 0644 ${WORKDIR}/70-zion-hw.rules ${D}${sysconfdir}/udev/rules.d/70-zion-hw.rules
    install -m 0644 ${WORKDIR}/20-wlan.network \
                    ${D}${sysconfdir}/systemd/network/20-wlan.network

    install -d ${D}${sysconfdir}/wpa_supplicant
    install -m 0600 ${WORKDIR}/wpa_supplicant-wlan0.conf \
                    ${D}${sysconfdir}/wpa_supplicant/wpa_supplicant-wlan0.conf

    install -d ${D}${systemd_unitdir}/system-preset
    install -m 0644 ${WORKDIR}/80-zion-connectivity.preset \
                    ${D}${systemd_unitdir}/system-preset/80-zion-connectivity.preset

    install -d ${D}${sysconfdir}
    ln -sf ../run/systemd/resolve/stub-resolv.conf \
           ${D}${sysconfdir}/resolv.conf
}

FILES:${PN} += " \
    ${sysconfdir}/systemd/network/ \
    ${sysconfdir}/wpa_supplicant/ \
    ${systemd_unitdir}/system-preset/ \
    ${sysconfdir}/resolv.conf \
    ${sysconfdir}/udev/rules.d/ \
"
