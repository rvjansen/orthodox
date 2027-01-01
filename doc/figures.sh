#!/bin/sh
set -eu
cd "$(dirname "$0")"
for asset in nx2/keyboard.tex nx2/screen.tex nx2/hex.tex t2/keyboard.tex nx2/images/*.tex; do
  (
    book=${asset%%/*}
    cd "$book"
    source=${asset#*/}
    figure=${source##*/}
    figure=${figure%.tex}
    out=../../build/manual/$book
    mkdir -p "$out"
    xelatex -halt-on-error -interaction=batchmode -output-directory="$out" "$source"
    pdftocairo -png -singlefile -r 300 "$out/$figure.pdf" "$out/$figure"
    cp "$out/$figure.png" "${source%.tex}.png"
  )
done
