#!/bin/sh
# fd 3 carries the hex line from the editor and one terminated response.
set -eu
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
