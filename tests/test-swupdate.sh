#!/bin/sh
# The update scripts under the real swupdate. Needs Docker (privileged, for loop
# devices); the first run builds the image.
exec sh "$(dirname "$0")/disk/run.sh" test-swupdate.sh
