#!/bin/sh
set -eu
bin=$(cd "$(dirname "$0")" && pwd)
if [ "${1:-}" = --help ]; then
    if [ "${0##*/}" = nx2b-console ]; then
        echo "nx2b-console FILE    F2 save    F3 quit    Enter split line"
        exit 0
    fi
    cat "$bin/../src/terminal/help.txt"
    exit 0
fi
if [ ! -t 0 ] || [ ! -t 1 ]; then
    echo "${0##*/} needs an interactive terminal" >&2
    exit 1
fi
# Restore the tty even if the VM aborts before endwin().
saved=$(stty -g)
restore() {
    stty "$saved"
    printf '\033[?2004l'
}
trap restore EXIT
if [ "${0##*/}" = nx2b-console ]; then
    rxvm "$bin/nx2b_console.rxbin" -a "$@"
    exit $?
fi
printf '\033[?2004h'
export NX2_BIN="$bin"
export NEPMHOME="${NEPMHOME:-$(cd "$bin/.." && pwd)}"
export ESCDELAY="${ESCDELAY:-35}"
rxvme "$bin/nx2b" "$bin/curses-build/rxcurses" "$bin/rxnxnative" -a "$@"
