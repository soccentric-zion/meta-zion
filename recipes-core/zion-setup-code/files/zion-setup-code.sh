#!/bin/sh
# zion-setup-code: the code that proves an operator is at the device.
#
# Creates a random code once, and shows it above the login prompt of the local
# consoles until webconfigd deletes it (the first administrator exists). It is
# never written to stdout, stderr or the journal.
#
# Runs as user webconfig. zion-setup-code.path runs it again whenever the code
# file appears, changes or disappears.
set -eu
umask 077

CODE_FILE=${WEBCONFIG_SETUP_CODE_FILE:-/pst/webconfig/setup-code}
ISSUE_FILE=${ZION_SETUP_ISSUE_FILE:-/run/issue.d/50-zion-setup-code.issue}
# Exists once a code was made. A missing code file then means "used", so a
# claimed device never gets a new code. A factory reset clears both.
MARKER=$(dirname "$CODE_FILE")/.setup-code-made

LENGTH=10
# 32 symbols without the pairs 0/O and 1/I, which look alike.
ALPHABET=ABCDEFGHJKLMNPQRSTUVWXYZ23456789

# Replaces $1 with stdin, so that a power cut leaves the old file or the new one.
write_file() {
    cat > "$1.tmp"
    sync "$1.tmp"
    mv "$1.tmp" "$1"
    sync "$(dirname "$1")"
}

if [ ! -e "$CODE_FILE" ] && [ ! -e "$MARKER" ]; then
    # tr drops every byte outside the alphabet, so all symbols are equally likely.
    code=$(LC_ALL=C tr -dc "$ALPHABET" < /dev/urandom | head -c $LENGTH)
    [ ${#code} -eq $LENGTH ] || { echo "cannot read random data" >&2; exit 1; }
    printf '%s\n' "$code" | write_file "$CODE_FILE"
    echo "Setup code created"
fi

code=
if [ -r "$CODE_FILE" ]; then
    # Written after the code: a power cut in between only shows the code again.
    [ -e "$MARKER" ] || : | write_file "$MARKER"
    # The code may have been used and deleted in the meantime.
    code=$(cat "$CODE_FILE" 2>/dev/null) || code=
    # agetty expands backslashes in this text, so print plain codes only.
    case $code in
        *[!A-Z0-9]*)
            : > "$ISSUE_FILE"
            echo "The setup code file holds unexpected characters" >&2
            exit 1
            ;;
    esac
fi

if [ -n "$code" ]; then
    cat > "$ISSUE_FILE" <<END
This device has no administrator yet.
  Web page:   https port 8443, address \\4
  Setup code: $code

END
else
    : > "$ISSUE_FILE"
fi
