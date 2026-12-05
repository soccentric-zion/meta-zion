#!/bin/bash
# swupdate-start.sh — starts swupdate with RSA signed-image verification.
# Called by swupdate.service.d/webui.conf drop-in instead of /usr/bin/swupdate directly.
# swupdate is built with CONFIG_SIGNED_IMAGES=y, so a missing or unreadable
# public key is a fatal configuration error: refuse to start rather than run
# without verification or fail later inside swupdate with a vaguer message.
#
# T-P14 (F12): the Mongoose web UI is GONE from production (plain-HTTP :8080
# with a printed per-boot password was a duplicate OTA path — OS-006..008).
# Only the signed-install daemon runs; OTA paths are WebConfig (K06) and HQ
# (K09). The file name keeps the drop-in contract stable.

set -euo pipefail

CFG=/etc/swupdate/swupdate.cfg
KEY=/etc/swupdate/swupdate-public.pem

die() { echo "swupdate-start: $*" >&2; exit 1; }

# RSA signed-image verification (C2)
[[ -f "${KEY}" ]] || die "public key ${KEY} missing; refusing to start without signature verification"
openssl pkey -pubin -in "${KEY}" -noout 2>/dev/null \
    || die "public key ${KEY} is not a valid PEM public key"

exec /usr/bin/swupdate \
    -f "${CFG}" \
    -k "${KEY}"
