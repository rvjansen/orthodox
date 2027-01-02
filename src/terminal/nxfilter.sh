#!/bin/sh
# fd 3 carries the hex line from the editor and one terminated response.
set -eu
if [ -n "${NX2_BIN:-}" ] && [ -x "$NX2_BIN/nepm.app/Contents/MacOS/rxc" ]; then
    export PATH="$NX2_BIN/nepm.app/Contents/MacOS:$PATH"
elif [ -n "${NX2_BIN:-}" ] && [ -x "$NX2_BIN/rxc" ]; then
    export PATH="$NX2_BIN:$PATH"
fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
IFS= read -r data <&3
case "$1" in
    /*) source=$1 ;;
    *) source=$PWD/$1 ;;
esac
cp "$source" "$tmp/filter.rexx"
cd "$tmp"
rxc filter.rexx
rxas filter.rxas
printf '%s\n' "$data" | rxvm filter.rxbin >output
printf D >&3
tr -d '\r\n' <output >&3
printf '\000' >&3
