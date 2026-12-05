SUMMARY = "Argon2 password hashing reference library"
HOMEPAGE = "https://github.com/P-H-C/phc-winner-argon2"
LICENSE = "CC0-1.0 | Apache-2.0"
LIC_FILES_CHKSUM = "file://LICENSE;md5=3f577d9446ded914cd9f8f0ae099a45a"

SRC_URI = "git://github.com/P-H-C/phc-winner-argon2.git;protocol=https;nobranch=1"
SRCREV = "62358ba2123abd17fccf2a108a301d4b52c01a7c"
S = "${WORKDIR}/git"

# OPTTARGET=none keeps the build host's -march out of the target library.
EXTRA_OEMAKE = "OPTTARGET=none ARGON2_VERSION=${PV} PREFIX=${prefix} \
    LIBRARY_REL=${baselib} PKGCONFIG_REL=${baselib}"

do_compile() {
    oe_runmake all
}

do_install() {
    oe_runmake install DESTDIR=${D}
}
