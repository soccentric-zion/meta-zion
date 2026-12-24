# webconfig-manifest — the Zion board manifest, from Zion-Configuration's board-manifests/.

SUMMARY = "SOCCENTRIC WebConfig — Zion board manifest"
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788"

require webconfig-source.inc
SRC_URI = "${WEBCONFIG_SRC_URI}"
S = "${WORKDIR}/git"


WEBCONFIG_BOARD_FILE ?= "zion.json"

# Both boards use the same manifest file; only the name the UI shows differs.
PACKAGE_ARCH = "${MACHINE_ARCH}"
WEBCONFIG_BOARD_NAME = ""
WEBCONFIG_BOARD_NAME:k26-smk-kv-sdt = "Kria KV260 (Zion)"
WEBCONFIG_BOARD_NAME:k26-smk-kr-sdt = "Kria KR260 (Zion)"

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

    [ -n "${WEBCONFIG_BOARD_NAME}" ] || bbfatal "webconfig-manifest: no board name for ${MACHINE}"
    sed -i 's/"board_name": *"[^"]*"/"board_name": "${WEBCONFIG_BOARD_NAME}"/' \
        ${D}${datadir}/webconfig/board-manifest.json
    grep -q '"board_name": "${WEBCONFIG_BOARD_NAME}"' ${D}${datadir}/webconfig/board-manifest.json || \
        bbfatal "webconfig-manifest: ${WEBCONFIG_BOARD_FILE} has no board_name"
}

FILES:${PN} = "${datadir}/webconfig/board-manifest.json"
