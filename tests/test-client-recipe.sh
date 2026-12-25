#!/bin/sh
# The image build does not compile the client's own tests.
cd "$(dirname "$0")" || exit 2
sed -n '/^EXTRA_OECMAKE = /,/"$/p' ../recipes-bsp/zion-client/zion-client_git.bb | grep -q -- '-DBUILD_TESTS=OFF' ||
    { echo "  zion-client builds its tests"; exit 1; }
exit 0
