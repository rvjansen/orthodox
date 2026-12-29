#!/bin/sh
set -eu
# Compile the timestamp into each executable so a running app keeps its
# original identity even when another build replaces the bundle on disk.
tmp=$(mktemp -d build/stamp.XXXXXX)
trap 'rm -f "$tmp/BuildStamp.swift"; rmdir "$tmp"' EXIT
printf 'let buildStamp = "%s"\n' "$(date -u '+%Y-%m-%d %H:%M:%S UTC')" > "$tmp/BuildStamp.swift"
swiftc "$tmp/BuildStamp.swift" "$@"
