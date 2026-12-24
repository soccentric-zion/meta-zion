#!/bin/sh
# Tests of the scripts that touch disks, on loop devices in a privileged
# container of their own: make test-disk
set -e
here=$(cd "$(dirname "$0")" && pwd)
image=${ZION_DISK_TEST_IMAGE:-zion-disk-test}
[ -n "${ZION_DISK_TEST_IMAGE:-}" ] || docker build -q -t "$image" "$here" > /dev/null
failed=0
[ $# -gt 0 ] || set -- "$here"/test-*.sh
for t in "$@"; do
    name=$(basename "$t")
    if docker run --rm --privileged --name "zion-disk-test-$$" -v /dev:/dev \
        -v "$here/../..:/layer:ro" --tmpfs /work:exec "$image" bash "/layer/tests/disk/$name"
    then echo "PASS $name"; else echo "FAIL $name"; failed=1; fi
done
exit $failed
