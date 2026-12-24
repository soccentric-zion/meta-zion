# linux-xlnx_%.bbappend — Zion kernel configuration
#
# Applies the Zion kernel fragments on top of the Xilinx BSP defconfig for
# every supported Kria machine (KV260 and KR260 build the same kernel recipe):
#
#   zion-base.cfg     ZynqMP features the BSP leaves off (spidev, system
#                     monitor, TRNG entropy, NVMe, SPI CAN controllers), and the
#                     limits and namespaces the systemd units rely on
#   zion-network.cfg  nftables, NAT, WireGuard, bonding, bridging

FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI:append = " \
    file://zion-base.cfg \
    file://zion-network.cfg \
    file://zion-check-kconfig.sh \
"

# Stop the build when Kconfig dropped an option that a fragment asks for.
do_zion_kconfig_check() {
    sh ${WORKDIR}/zion-check-kconfig.sh ${B}/.config \
        ${WORKDIR}/zion-base.cfg ${WORKDIR}/zion-network.cfg \
        || bbfatal "The final kernel .config does not match the Zion fragments (see above)."
}
addtask zion_kconfig_check after do_configure before do_compile
