#!/bin/sh
# cmake.bbclass reads EXTRA_OECMAKE; any other name is silently ignored.
cd "$(dirname "$0")" || exit 2
bad=$(grep -rnE '^[A-Z_]*OECMAKE_EXTRA[A-Z_]*' ../recipes-* | grep -v '^[^:]*:[0-9]*:EXTRA_OECMAKE')
[ -z "$bad" ] || { echo "  variables that nothing reads:"; echo "$bad"; exit 1; }
for r in hal client; do
    sed -n '/^EXTRA_OECMAKE = /,/"$/p' ../recipes-bsp/zion-$r/zion-${r}_git.bb | grep -q -- '-DGRPC_CPP_PLUGIN=' ||
        { echo "  zion-$r: the gRPC plugin is not passed to cmake"; exit 1; }
done
exit 0
