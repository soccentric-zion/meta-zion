SUMMARY = "Zion RPU link firmware (FreeRTOS, Cortex-R5F) packaged for /lib/firmware"
DESCRIPTION = "Installs the Zion-RPU Cortex-R5F firmware image as /lib/firmware/zion-link-rpu.elf so \
that zion-apud (Zion-APU) and remoteproc can load it. The ELF itself is built with the AMD BSP \
flow described in Zion-RPU's doc/bringup-kv260.md and handed to this recipe with ZION_RPU_FW_ELF; \
without it the package is empty apart from the documentation, and a warning says so."
HOMEPAGE = "https://github.com/soccentric-zion/Zion-RPU"
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://LICENSE;md5=73f1eb20517c55bf9493b7dd6e480788"

SRC_URI = "git://github.com/soccentric-zion/Zion-RPU.git;protocol=https;branch=master"
require conf/zion-revisions.inc
SRCREV = "${ZION_SRCREV_rpu}"

PV = "0.1.0+git${SRCPV}"
# zion's pinned poky has no UNPACKDIR (older walnascar), so S stays under WORKDIR.
S = "${WORKDIR}/git"

# Path to the Cortex-R5F ELF built outside bitbake (see the DESCRIPTION), e.g. in local.conf:
#   ZION_RPU_FW_ELF = "/path/to/zion-link-rpu.elf"
ZION_RPU_FW_ELF ?= ""
# Optional previous known-good image for zion-apud's current -> previous failover.
ZION_RPU_FW_PREV_ELF ?= ""
# "1": also install the image as zion-rpu0.elf so the existing zion-rpu-loader starts it at boot
# (zion-apud then only attaches to it). Leave at "0" when zion-apud manages the RPU itself.
ZION_RPU_FW_AS_LOADER_DEFAULT ?= "0"

inherit allarch

# Nothing to build: the ELF comes prebuilt. Without this the default tasks run the
# repository's Makefile (its help target needs tools the build container lacks).
do_configure[noexec] = "1"
do_compile[noexec] = "1"

# re-run do_install when a provided ELF changes (only entries that are set: an empty one would checksum ".")
do_install[file-checksums] += "${@' '.join('%s:True' % f for f in (d.getVar('ZION_RPU_FW_ELF'), d.getVar('ZION_RPU_FW_PREV_ELF')) if f)}"

do_install() {
    install -d ${D}${nonarch_base_libdir}/firmware
    if [ -n "${ZION_RPU_FW_ELF}" ]; then
        [ -f "${ZION_RPU_FW_ELF}" ] || bbfatal "ZION_RPU_FW_ELF=${ZION_RPU_FW_ELF} does not exist"
        install -m 0644 "${ZION_RPU_FW_ELF}" ${D}${nonarch_base_libdir}/firmware/zion-link-rpu.elf
        if [ "${ZION_RPU_FW_AS_LOADER_DEFAULT}" = "1" ]; then
            install -m 0644 "${ZION_RPU_FW_ELF}" ${D}${nonarch_base_libdir}/firmware/zion-rpu0.elf
        fi
    else
        bbwarn "ZION_RPU_FW_ELF is not set: zion-rpu-app-firmware ships no firmware image (see Zion-RPU doc/bringup-kv260.md)"
    fi
    if [ -n "${ZION_RPU_FW_PREV_ELF}" ]; then
        [ -f "${ZION_RPU_FW_PREV_ELF}" ] || bbfatal "ZION_RPU_FW_PREV_ELF=${ZION_RPU_FW_PREV_ELF} does not exist"
        install -m 0644 "${ZION_RPU_FW_PREV_ELF}" ${D}${nonarch_base_libdir}/firmware/zion-link-rpu.prev.elf
    fi

    install -d ${D}${docdir}/${PN}
    install -m 0644 ${S}/README.md ${D}${docdir}/${PN}/README.md
    # the published Zion-RPU tree may not ship doc/: install what is there
    for f in ${S}/doc/*.md; do
        [ ! -f "$f" ] || install -m 0644 "$f" ${D}${docdir}/${PN}/
    done
}

ALLOW_EMPTY:${PN} = "1"
FILES:${PN} = "${nonarch_base_libdir}/firmware ${docdir}/${PN}"
# a prebuilt 32-bit ARM R5 image inside an aarch64 root filesystem
INSANE_SKIP:${PN} += "arch ldflags already-stripped"
