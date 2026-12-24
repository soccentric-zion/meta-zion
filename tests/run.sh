#!/bin/sh
# Runs every tests/test-*.sh. They need only a POSIX shell and common tools, except
# test-swupdate.sh, which needs Docker and takes some minutes.
cd "$(dirname "$0")" || exit 2
failed=0
for t in ./test-*.sh; do
    if sh "$t"; then echo "PASS $t"; else echo "FAIL $t"; failed=1; fi
done
exit $failed
