# Zion-Configuration source, shared by the webconfig recipes.
WEBCONFIG_SRC_URI = "git://github.com/soccentric-zion/Zion-Configuration.git;protocol=https;branch=master"
require conf/zion-revisions.inc
SRCREV = "${ZION_SRCREV_configuration}"
PV = "0.1.0+git${SRCPV}"
