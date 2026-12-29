#!/bin/sh
# See LICENSE.txt for licensing terms.
# Update the manual-page database after installing a manual page.
# Try mandb, makewhatis, /usr/libexec/makewhatis, and makemandb in
# that order until one succeeds.  Warn and continue if none exist
# or all attempts fail.
section=$1
case $# in
0) section=. ;;
esac
for command in mandb makewhatis /usr/libexec/makewhatis makemandb; do
    if command -v "$command" >/dev/null 2>&1; then
        if "$command" "$section" >/dev/null 2>&1; then
            exit 0
        fi
    fi
done
printf 'mandbwrapper: warning: no manual-page index tool available\n' >&2
exit 0
