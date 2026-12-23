# webconfigd — on-device WebConfig daemon recipe.
#
# Builds the C++ daemon with CMake from the Zion-Configuration repository. It runs as a non-root
# user with a hardened systemd unit (webconfigd.service) and talks to systemd
# over D-Bus, authorised by polkit (50-webconfigd.polkit.rules).
# Needs meta-openembedded/meta-oe (nlohmann-json, spdlog, yaml-cpp, argon2, ...).

SUMMARY = "SoCcentric on-device web configuration daemon"
DESCRIPTION = "Browser-based device configuration UI for embedded Linux; one C++ daemon, TLS."
HOMEPAGE = "https://soccentric.example/webconfig"
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://LICENSE;md5=73f1eb20517c55bf9493b7dd6e480788"

require webconfig-source.inc

SRC_URI = " \
    ${WEBCONFIG_SRC_URI} \
    file://webconfigd.service \
    file://webconfigd.env \
    file://50-webconfigd.polkit.rules \
"

S = "${WORKDIR}/git"

inherit cmake pkgconfig systemd useradd

DEPENDS = "drogon jsoncpp util-linux zlib openssl c-ares brotli sqlite3 yaml-cpp \
    nlohmann-json argon2 systemd spdlog"

EXTRA_OECMAKE = "-DWEBCONFIG_TESTS=OFF -DWEBCONFIG_WERROR=OFF"

# --- Runtime user (non-root, spec §4.8) --------------------------------------
WEBCONFIG_USER = "webconfig"
WEBCONFIG_GROUP = "webconfig"
USERADD_PACKAGES = "${PN}"
# polkitd (same definition as the polkit recipe) owns the rules directory.
USERADD_PARAM:${PN} = "-r -g ${WEBCONFIG_GROUP} -M -d /var/lib/webconfig -s /usr/sbin/nologin ${WEBCONFIG_USER}; \
    --system --no-create-home --user-group --home-dir ${sysconfdir}/polkit-1 --shell /bin/nologin polkitd"
GROUPADD_PARAM:${PN} = "-r ${WEBCONFIG_GROUP}"

# --- Installed files ---------------------------------------------------------
# cmake.bbclass installs ${bindir}/webconfigd.
do_install:append() {
    # Data partition owned by the runtime user (config.db, certs).
    install -d -o ${WEBCONFIG_USER} -g ${WEBCONFIG_GROUP} ${D}/var/lib/webconfig

    # Hardened systemd unit + environment.
    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${WORKDIR}/webconfigd.service ${D}${systemd_system_unitdir}/
    install -d ${D}${sysconfdir}/default
    install -m 0644 ${WORKDIR}/webconfigd.env ${D}${sysconfdir}/default/webconfigd

    # polkit rule granting the daemon the limited D-Bus actions it needs.
    install -d ${D}${datadir}/polkit-1/rules.d
    install -m 0644 ${WORKDIR}/50-webconfigd.polkit.rules \
        ${D}${datadir}/polkit-1/rules.d/50-webconfigd.rules
    # rpm requires the same owner and mode as in the polkit and systemd packages.
    chmod 700 ${D}${datadir}/polkit-1/rules.d
    chown polkitd:root ${D}${datadir}/polkit-1/rules.d
}

SYSTEMD_SERVICE:${PN} = "webconfigd.service"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"

# Pull in CA certs for TLS verification against upstream (OTA) servers.
RDEPENDS:${PN} = "ca-certificates"
# systemd is the supervisor (D-Bus actions via polkit).
RRECOMMENDS:${PN} = "systemd polkit"

# cmake covers bindir and the systemd class the unit; the rest is listed here.
FILES:${PN} += "${datadir}/polkit-1 /var/lib/webconfig ${sysconfdir}/default/webconfigd"
