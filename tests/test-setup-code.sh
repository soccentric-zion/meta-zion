#!/bin/sh
# The setup code is made once, survives reboots until used, and never reaches
# stdout or stderr (which go to the journal).
cd "$(dirname "$0")" || exit 2
SCRIPT=../recipes-core/zion-setup-code/files/zion-setup-code.sh
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail() { echo "  $*"; exit 1; }
export WEBCONFIG_SETUP_CODE_FILE="$tmp/setup-code" ZION_SETUP_ISSUE_FILE="$tmp/issue"
run() { sh $SCRIPT >> "$tmp/log" 2>&1; }

run || fail "first run failed: $(cat "$tmp/log")"
code=$(cat "$tmp/setup-code")
echo "$code" | grep -qxE '[A-HJ-NP-Z2-9]{10}' || fail "unexpected code format"
[ "$(stat -c %a "$tmp/setup-code")" = 600 ] || fail "the code file is not 0600"
grep -q "Setup code: $code\$" "$tmp/issue" || fail "the console text lacks the code"

run || fail "second run failed"
[ "$(cat "$tmp/setup-code")" = "$code" ] || fail "the code changed after a reboot"

# Power cut between the code and the marker: same code, marker repaired.
rm "$tmp/.setup-code-made"; run
[ "$(cat "$tmp/setup-code")" = "$code" ] || fail "the code changed without a marker"

# webconfigd deletes the file when the administrator exists.
rm "$tmp/setup-code"; run || fail "run after use failed"
[ ! -e "$tmp/setup-code" ] || fail "a claimed device got a new code"
[ ! -s "$tmp/issue" ] || fail "the console still shows a used code"

# webconfigd writes a new code when the owner releases the device.
echo ABCDEFGH23 > "$tmp/setup-code"; run
grep -q ABCDEFGH23 "$tmp/issue" || fail "a renewed code is not shown"

# A damaged or empty file is left for webconfigd: no error, nothing shown.
for bad in '\\d\033[2J' '' 'ABCDEFGH2' 'abcdefgh23' 'ABCDEFGH23\nX' 'ABCDE FGH23' 'ABCDEFGH23\\4'; do
    printf "$bad" > "$tmp/setup-code"; cp "$tmp/setup-code" "$tmp/before"
    run || fail "'$bad': the script failed"
    [ ! -s "$tmp/issue" ] || fail "'$bad' reached the console"
    cmp -s "$tmp/setup-code" "$tmp/before" || fail "'$bad' was replaced"
done
echo KLMNPQRS45 > "$tmp/setup-code"; run
grep -q 'Setup code: KLMNPQRS45$' "$tmp/issue" || fail "the replaced code is not shown"
! grep -q 'ABCDEFGH23\|KLMNPQRS45' "$tmp/log" || fail "a code was logged"

grep -q "$code" "$tmp/log" && fail "the code was logged"

# Every symbol of the alphabet appears about equally often (3200 samples).
i=0; : > "$tmp/all"
while [ $i -lt 320 ]; do
    rm -f "$tmp/setup-code" "$tmp/.setup-code-made"; run || fail "run $i failed"
    cat "$tmp/setup-code" >> "$tmp/all"; i=$((i+1))
done
[ "$(sort -u "$tmp/all" | wc -l)" = 320 ] || fail "codes repeat"
fold -w1 "$tmp/all" | sort | uniq -c | awk '$2 != "" { n++; if ($1 < 50 || $1 > 160) bad = 1 }
    END { exit !(n == 32 && !bad) }' || fail "the symbols are not evenly spread"
exit 0
