# webconfig-static — frontend assets served by the daemon, from Zion-Configuration's frontend/.

SUMMARY = "SoCcentric WebConfig frontend static assets"
DESCRIPTION = "Vanilla-JS, no-build frontend for the on-device WebConfig UI."
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788"

require webconfig-source.inc
SRC_URI = "${WEBCONFIG_SRC_URI}"
S = "${WORKDIR}/git"


STATIC_DIR = "${D}/usr/share/webconfig/static"

do_configure[noexec] = "1"
do_compile[noexec] = "1"

do_install() {
    install -d ${STATIC_DIR}
    # Copy the frontend tree preserving subdirectory structure. `cp -a` keeps
    # the module/CSS import graph intact; --no-preserve=ownership avoids
    # leaking the build host's uid/gid into the image.
    cp -a --no-preserve=ownership ${S}/frontend/. ${STATIC_DIR}/

    # Fail loud if the tarball did not actually contain the frontend tree — a
    # silent skip would ship a daemon with no UI (spec §2).
    test -f ${STATIC_DIR}/index.html || bbfatal "webconfig-static: frontend/index.html missing from the repository"
    test -f ${STATIC_DIR}/main.css   || bbfatal "webconfig-static: frontend/main.css missing from the repository"
    test -f ${STATIC_DIR}/core/app.js || bbfatal "webconfig-static: frontend/core/app.js missing from the repository"

    # spec §2: total payload <500 KB. Warn (not fail) so a slightly-over image
    # still builds but the size regression is visible in the build log.
    size=$(du -sk ${STATIC_DIR} | cut -f1)
    if [ "$size" -gt 512 ]; then
        bbnote "webconfig-static: frontend is ${size} KB (>500 KB spec §2 budget) — trim assets"
    fi
}

FILES:${PN} = "/usr/share/webconfig/static"