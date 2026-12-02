SUMMARY = "toml++ — header-only TOML config parser and serializer for C++17"
HOMEPAGE = "https://github.com/marzer/tomlplusplus"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=90960f22c10049c117d56ed2ee5ee167"

SRC_URI = "git://github.com/marzer/tomlplusplus.git;protocol=https;nobranch=1"
SRCREV = "30172438cee64926dc41fdd9c11fb3ba5b2ba9de"
S = "${WORKDIR}/git"

inherit cmake

EXTRA_OECMAKE = "-DBUILD_TESTING=OFF -DBUILD_EXAMPLES=OFF"

# Header-only: nothing to ship in the target image, only for -dev/SDK.
ALLOW_EMPTY:${PN} = "1"
BBCLASSEXTEND = "native"
