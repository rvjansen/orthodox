#!/bin/sh
# Recent rxc builds resolve local plugin imports through RXBIN contracts.
set -eu
. "$(dirname "$0")/crexx-paths.sh"
[ -x "$bin/rxpa-contract" ] || exit 0
for provider in build/curses-build/rxcurses build/rxnxnative; do
    "$bin/rxpa-contract" --rxbin "$provider.rxplugin" -o "$provider.rxbin"
done
