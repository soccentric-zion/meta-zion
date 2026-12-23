# webconfig-manifest — the Zion board manifest, from Zion-Configuration's board-manifests/.

SUMMARY = "SOCCENTRIC WebConfig — Zion board manifest"
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788"

require webconfig-source.inc
SRC_URI = "${WEBCONFIG_SRC_URI}"
S = "${WORKDIR}/git"


# The real manifest file (Checkpoint 0.5: this used to default to
# "generic.yaml", the wrong platform's data in the wrong format, silently —
# every image built from this layer got the generic fallback). Override
# per-MACHINE only if a future board revision needs a distinct manifest file
# (see webconfig-manifest.bbappend for the real Zynq UltraScale+ MACHINE binding).
WEBCONFIG_BOARD_FILE ?= "zion.json"

do_configure[noexec] = "1"
do_compile[noexec] = "1"

do_install() {
    install -d ${D}${datadir}/webconfig
    install -m 0644 ${S}/board-manifests/${WEBCONFIG_BOARD_FILE} \
        ${D}${datadir}/webconfig/board-manifest.json

    # Fail loud (not a silent substitution) if the resolved manifest file is
    # missing from the source (Checkpoint 0.5).
    test -f ${D}${datadir}/webconfig/board-manifest.json || \
        bbfatal "webconfig-manifest: board-manifests/${WEBCONFIG_BOARD_FILE} missing from the repository"
}

FILES:${PN} = "${datadir}/webconfig/board-manifest.json"
