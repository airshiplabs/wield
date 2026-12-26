#!/bin/sh
# Accept only the numeric components of a Wield release tag.
set -eu
case "${1:-}" in
    ''|*[!0123456789.]*) ;;
    *) if printf '%s\n' "$1" | grep -Eq '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'; then
           exit 0
       fi ;;
esac
echo "error: expected version X.Y.Z without leading zeros" >&2
exit 1
