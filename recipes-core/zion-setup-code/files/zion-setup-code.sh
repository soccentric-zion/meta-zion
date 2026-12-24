#!/bin/sh
# zion-setup-code: the code that proves an operator is at the device.
#
# Creates a random code once, and shows it above the login prompt of the local
# consoles until webconfigd deletes it (the first administrator exists). It is
# never written to stdout, stderr or the journal.
#
# webconfigd knows whether an administrator exists, so it is the one that
# replaces a damaged file. Until then the console shows no code.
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
    code=$(LC_ALL=C tr -dc "$ALPHABET" < /dev/urandom 2>/dev/null | head -c $LENGTH)
    [ ${#code} -eq $LENGTH ] || { echo "cannot read random data" >&2; exit 1; }
    printf '%s\n' "$code" | write_file "$CODE_FILE"
    echo "Setup code created"
fi

# Prints the code, or nothing when the file is missing, empty or damaged. The
# same rule as in webconfigd (setup_code.cpp), so the console never shows a code
# that the web page refuses. It also keeps out backslashes, which agetty expands.
read_code() {
    [ -r "$CODE_FILE" ] || return 0
    # The code may be used and deleted at any moment.
    LC_ALL=C awk 'NR == 1 { sub(/^[ \t\r]+/, ""); sub(/[ \t\r]+$/, ""); code = $0; next }
        /[^ \t\r]/ { code = "" ; exit }
        END { if (length(code) >= '$LENGTH' && code !~ /[^A-Z0-9]/) print code }' \
        "$CODE_FILE" 2>/dev/null || return 0
}

show() {
    if [ -n "$1" ]; then
        cat > "$ISSUE_FILE" <<END
This device has no administrator yet.
  Web page:   https port 8443, address \\4
  Setup code: $1

END
    else
        : > "$ISSUE_FILE"
    fi
}

# Written after the code: a power cut in between only shows the code again.
[ ! -e "$CODE_FILE" ] || [ -e "$MARKER" ] || : | write_file "$MARKER"

# The path unit does not see a change made while this script runs, so look
# again until the console text and the file agree.
code=$(read_code)
while :; do
    show "$code"
    now=$(read_code)
    [ "$now" != "$code" ] || break
    code=$now
done

if [ -z "$code" ] && [ -e "$CODE_FILE" ]; then
    echo "The setup code file is damaged; webconfigd replaces it if no administrator exists" >&2
fi
