#!/bin/sh
set -eu
cd "$(dirname "$0")/nx2"
out=../../build/manual/nx2
mkdir -p "$out"
for asset in screen.tex hex.tex help-index.tex images/*.tex; do
    xelatex -halt-on-error -interaction=batchmode -output-directory="$out" "$asset"
done
for name in screen help-index eos2; do
    xelatex -halt-on-error -interaction=batchmode -output-directory="$out" \
        -jobname="dark-$name" "\\def\\darkmode{}\\input{$name.tex}"
done
