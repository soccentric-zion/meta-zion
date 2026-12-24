# Enable RSA signed-image verification at compile time.
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI:append = " file://zion-signing.cfg"
# Needed by CONFIG_SYSTEMD=y. The recipe derives this from the fragment while
# parsing, but bitbake's parse cache does not notice fragment edits.
DEPENDS += "systemd"
