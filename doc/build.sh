#!/bin/sh
set -eu
cd "$(dirname "$0")"
tools=${TEXTTOOLS:-"$HOME/apps/TextTools"}
tools=$(cd "$tools" && pwd)
if [ "$#" -eq 0 ]; then set -- nx2 t2 nepm; fi
for name do
  case "$name" in nx2|t2|nepm) ;; *) echo "Unknown book $name" >&2; exit 2;; esac
  (
    cd "$name"
    mkdir -p tex/book
    cd tex/book
    rexx "$tools/build.rexx"
    cp "$name.pdf" ../../manual.pdf
  )
done
