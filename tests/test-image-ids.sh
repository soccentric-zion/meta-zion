#!/bin/sh
# zion_check_ids of zion-image.bb: accepts the ids that the recipes set and
# stops the build on a changed, missing or unlisted one.
cd "$(dirname "$0")" || exit 2
IMAGE=../recipes-core/images/zion-image.bb
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail() { echo "  $*"; exit 1; }
ids=$(sed -n '/^ZION_FIXED_IDS = /,/^"/p' $IMAGE | sed -e '1d' -e '$d' -e 's/\\$//' | tr -s ' \n' ' ')
r=$tmp/1.0-r0; mkdir -p "$r/etc/sysusers.d"

fresh() {
    echo 'root:x:0:0::/root:/bin/sh' > "$r/etc/passwd"
    printf 'root:x:0:\ninput:x:19:instr-hardware\ndialout:x:20:instr-hardware,zion\n' > "$r/etc/group"
    for e in $ids; do
        n=${e%%:*}; rest=${e#*:}; u=${rest%%:*}; g=${rest#*:}
        if [ -n "$u" ]; then echo "$n:x:$u:$g::/:/sbin/nologin" >> "$r/etc/passwd"; else echo "$n:x:$g:" >> "$r/etc/group"; fi
    done
    printf '# x\ng instr - -\ng input - -\nu instr-istate -:instr "x" -\nm instr-hardware input\n' > "$r/etc/sysusers.d/instrumentation.conf"
}
check() { # require-all
    { echo 'bbfatal() { echo "$*" >&2; exit 1; }'
      sed -n '/^zion_check_ids () {/,/^}/p' $IMAGE | sed -e "s|\${IMAGE_ROOTFS}|$r|g" -e "s|\${ZION_FIXED_IDS}|$ids|g" \
          -e "s|\${ZION_REQUIRE_ALL_IDS}|$1|g" -e 's|${sysconfdir}|/etc|g'
      echo zion_check_ids; } > "$tmp/run.sh"
    sh "$tmp/run.sh" > "$tmp/out" 2>&1
}
fresh; check 1 || fail "good ids refused: $(cat "$tmp/out")"
sed -i 's/^instr-ota:x:718/instr-ota:x:983/' "$r/etc/passwd"; check 0 && fail "a changed uid was accepted"
fresh; sed -i 's/^zion-ota:x:720/zion-ota:x:995/' "$r/etc/group"; check 0 && fail "a changed gid was accepted"
fresh; sed -i '/^webconfig:/d' "$r/etc/passwd"; check 1 && fail "a missing user was accepted"
check 0 || fail "an image without WebConfig was refused: $(cat "$tmp/out")"
fresh; echo 'instr-new:x:950:700::/:/sbin/nologin' >> "$r/etc/passwd"; check 0 && fail "a user without a fixed id was accepted"
fresh; sed -i '/^input:/d' "$r/etc/group"; check 0 && fail "a missing group was accepted"
fresh; sed -i 's/^input:.*/input:x:19:instr-hardware2/' "$r/etc/group"; check 0 && fail "a missing membership was accepted"

# No id twice, and the recipes say the same as the list.
for kind in u g; do
    dup=$(for e in $ids; do rest=${e#*:}; u=${rest%%:*}; if [ $kind = u ]; then echo "$u"; elif [ -z "$u" ]; then echo "${rest#*:}"; fi; done | grep . | sort | uniq -d)
    [ -z "$dup" ] || fail "id used twice: $dup"
done
cat ../recipes-apps/instrumentation/instrumentation.bb ../recipes-apps/webconfig/webconfigd.bb ../recipes-bsp/zion-ota-agent/zion-ota-agent_git.bb $IMAGE |
    sed -e 's/${WEBCONFIG_\(USER\|GROUP\)}/webconfig/g' | tr -d '"\\' | tr ';' '\n' > "$tmp/recipes"
for e in $ids; do
    n=${e%%:*}; rest=${e#*:}; u=${rest%%:*}; g=${rest#*:}
    if [ -n "$u" ]; then grep -qE -- "(--uid|-u) $u .*$n *\$" "$tmp/recipes" || fail "no recipe creates user $n with id $u"
    else grep -qE -- "(--gid|-g) $g $n *\$" "$tmp/recipes" || fail "no recipe creates group $n with id $g"; fi
done
exit 0
