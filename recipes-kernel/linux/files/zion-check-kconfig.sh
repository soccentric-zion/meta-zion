#!/bin/sh
# zion-check-kconfig.sh FINAL_CONFIG FRAGMENT...
# Fails when the final kernel .config does not hold exactly what the fragments
# ask for. Kconfig drops an option silently when it is misspelt or when one of
# its dependencies is missing.
set -u

[ $# -ge 2 ] || { echo "usage: $0 FINAL_CONFIG FRAGMENT..." >&2; exit 2; }
config=$1
shift
[ -r "$config" ] || { echo "cannot read $config" >&2; exit 2; }

bad=0
for fragment in "$@"; do
    [ -r "$fragment" ] || { echo "cannot read $fragment" >&2; exit 2; }
    while IFS= read -r line || [ -n "$line" ]; do
        case $line in
            CONFIG_*=n)
                name=${line%%=*}
                if grep -q "^$name=" "$config"; then
                    echo "$name: wanted off, got $(grep "^$name=" "$config")" >&2
                    bad=1
                fi
                ;;
            CONFIG_*=*)
                if ! grep -qxF -- "$line" "$config"; then
                    name=${line%%=*}
                    got=$(grep "^$name=" "$config" || echo "not set")
                    echo "wanted $line, got $got" >&2
                    bad=1
                fi
                ;;
            "# CONFIG_"*" is not set")
                name=${line#"# "}
                name=${name%" is not set"}
                if grep -q "^$name=" "$config"; then
                    echo "$name: wanted off, got $(grep "^$name=" "$config")" >&2
                    bad=1
                fi
                ;;
        esac
    done < "$fragment"
done
exit $bad
