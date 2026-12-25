#!/bin/sh
# The HAL's test programs and hal_server are in a package of their own that
# only the IV&V image installs, and nothing that every image runs needs them.
cd "$(dirname "$0")" || exit 2
RECIPE=../recipes-bsp/zion-hal/zion-hal_git.bb
images=../recipes-core/images
fail() { echo "  $*"; exit 1; }

# Before ${PN}, which would otherwise take everything in /usr/bin.
grep -qx 'PACKAGES =+ "${PN}-tests"' $RECIPE || fail "no package ${PN}-tests before \${PN}"
globs=$(sed -n 's/^FILES:${PN}-tests = "\(.*\)"/\1/p' $RECIPE | sed 's|${bindir}|/usr/bin|g')
set -f
for f in /usr/bin/test_cpu /usr/bin/test_zynq_usb /usr/bin/test_metrics_gpu /usr/bin/hal_server; do
    found=0
    for g in $globs; do case $f in $g) found=1;; esac; done
    [ $found = 1 ] || fail "$f is not in the tests package"
done
set +f

users=$(grep -l '^[^#]*zion-hal-tests' $images/*.bb $images/*.inc ../recipes-core/packagegroup*/*.bb)
[ "$users" = $images/zion-image-ivv.bb ] || fail "the tests package must be in the IV&V image only: $users"
grep -q '^ZION_VALIDATION_PACKAGES = "zion-client zion-hal-tests"' $images/zion-image-ivv.bb || fail "IV&V lost a package"

# With only libraries left, debian.bbclass would rename both packages.
for p in '${PN}' '${PN}-tests'; do
    grep -qxF "DEBIAN_NOAUTONAME:$p = \"1\"" $RECIPE || fail "package $p is renamed after its library"
done

# The health check looks for the HAL: a file that production has too.
hal=$(sed -n 's/^HAL=${ZION_HAL:-\(.*\)}/\1/p' ../recipes-core/zion-services/files/zion-healthcheck.sh)
case $hal in
    /usr/lib/libacu_full_test_shared.so.1) ;;
    *) fail "the health check needs $hal, which production lacks" ;;
esac
exit 0
