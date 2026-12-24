# os-release.bbappend — identify this image as "Zion OS".
#
# VERSION_ID is what zion-ota-agent compares with the version of a package to
# refuse a downgrade. It comes from ZION_VERSION (conf/layer.conf), which also
# has to be the version in the sw-description of the package.
DISTRO_NAME  = "Zion OS"
DISTRO_VERSION = "${ZION_VERSION}"
PRETTY_NAME = "Zion OS ${ZION_VERSION}"
OS_RELEASE_FIELDS:append = " ID_LIKE"
ID_LIKE = "poky"

do_install:append() {
    cat > ${D}${sysconfdir}/os-release <<OSEOF
ID=zion
ID_LIKE=poky
NAME="Zion OS"
VERSION="${ZION_VERSION}"
VERSION_ID="${ZION_VERSION}"
PRETTY_NAME="Zion OS ${ZION_VERSION}"
HOME_URL="https://zion.dev/"
SUPPORT_URL="https://zion.dev/support"
BUG_REPORT_URL="https://zion.dev/issues"
OSEOF
}

python __anonymous() {
    import re
    version = d.getVar('ZION_VERSION') or ''
    # Numbers and dots only: the agent would sort 1.2.0-rc1 after 1.2.0.
    if not re.fullmatch(r'[0-9]{1,18}(\.[0-9]{1,18})*', version):
        bb.fatal('ZION_VERSION must be numbers separated by dots, such as 1.2.3 '
                 'or 202612240930, not "%s"' % version)
    if d.getVar('ZION_RELEASE') == '1' and not version.strip('0.'):
        bb.fatal('a release build (ZION_RELEASE = "1") needs a ZION_VERSION')
}
