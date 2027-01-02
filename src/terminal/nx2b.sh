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
    # A disconnected PTY cannot be restored. Preserve the VM exit status.
    stty "$saved" 2>/dev/null || return 0
    printf '\033[?2004l'
}
trap restore EXIT
if [ "${0##*/}" = nx2b-console ]; then
    rxvm "$bin/nx2b_console.rxbin" -a "$@"
    exit $?
fi
case "${1:-}" in
    --profile|/P)
        [ "$#" -ge 2 ] || { echo "Expected profile filename" >&2; exit 2; }
        export NX2_PROFILE="$2"
        shift 2 ;;
    --no-profile) export NX2_PROFILE="" ; shift ;;
    --) shift ;;
esac
if [ -z "${NX2_PROFILE+x}" ] && [ -f "$HOME/.nx2.pro" ]; then
    export NX2_PROFILE="$HOME/.nx2.pro"
fi
printf '\033[?2004h'
export NX2_OS_NAME="$(uname -s)"
export NX2_OS_RELEASE="$(uname -r)"
export NX2_BIN="$bin"
export NEPMHOME="${NEPMHOME:-$(cd "$bin/.." && pwd)}"
export ESCDELAY="${ESCDELAY:-35}"
rxvme "$bin/nx2b" "$bin/curses-build/rxcurses" "$bin/rxnxnative" -a "$@"
