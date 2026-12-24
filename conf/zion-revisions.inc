# Source revisions of the Zion components, required by every recipe that
# builds one.
#
# Development builds follow the tip of master. A release build
# (ZION_RELEASE = "1" in the build configuration) uses the commits in
# zion-release-revisions.inc, written by scripts/pin-release-revisions.sh, and
# stops if one is missing.

ZION_RELEASE ?= "0"

include ${@'conf/zion-release-revisions.inc' if d.getVar('ZION_RELEASE') == '1' else ''}

ZION_SRCREV_apu ?= "${AUTOREV}"
ZION_SRCREV_client ?= "${AUTOREV}"
ZION_SRCREV_configuration ?= "${AUTOREV}"
ZION_SRCREV_hal ?= "${AUTOREV}"
ZION_SRCREV_instrumentation ?= "${AUTOREV}"
ZION_SRCREV_ota_agent ?= "${AUTOREV}"
ZION_SRCREV_rpu ?= "${AUTOREV}"

python __anonymous() {
    import re
    release = d.getVar('ZION_RELEASE')
    if release not in ('0', '1'):
        bb.fatal('ZION_RELEASE must be "0" or "1", not "%s"' % release)
    if release == '1':
        # What the recipe really uses, whoever set it.
        for name in ('SRCREV', 'SRCREV_client', 'SRCREV_hal'):
            rev = d.getVar(name)
            if rev in (None, 'INVALID'):
                continue
            if not re.fullmatch('[0-9a-f]{40}', rev):
                bb.fatal('%s: %s is "%s", but a release build needs a fixed commit. '
                         'Run scripts/pin-release-revisions.sh in meta-zion.'
                         % (d.getVar('PN'), name, rev))
}
