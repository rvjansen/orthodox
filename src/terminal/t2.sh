#!/bin/sh
set -eu
bin=$(cd "$(dirname "$0")" && pwd)
case "${1:-}" in
    --help) echo "t2 [--profile FILE] [FILE ...]    F1 help    Esc command/data    F2 save    F3 quit"; exit 0 ;;
    --profile) export T2_PROFILE="${2:?Expected definition file}"; shift 2 ;;
    --) shift ;;
esac
if [ ! -t 0 ] || [ ! -t 1 ]; then
    echo "T2 needs an interactive terminal" >&2
    exit 1
fi
saved=$(stty -g)
restore() {
    # A disconnected PTY cannot be restored. Preserve the VM exit status.
    stty "$saved" 2>/dev/null || return 0
    printf '\033[0m\033[?25h\033[?2004l'
}
trap restore EXIT
rxvm "$bin/t2.rxbin" -a "$@"
