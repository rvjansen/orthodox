#!/bin/sh
set -eu
cd "$(dirname "$0")"
tools=${TEXTTOOLS:-"$HOME/apps/TextTools"}
tools=$(cd "$tools" && pwd)
# Prefer ooRexx when Homebrew's Regina is first on PATH.
if [ -x "$HOME/apps/oorexx_release/bin/rexx" ] && ! rexx -v 2>&1 | grep -qi 'Open Object Rexx'; then
  PATH="$HOME/apps/oorexx_release/bin:$PATH"
fi
export PATH="$tools:$PATH"
if [ "$#" -eq 0 ]; then set -- nx2 t2 nepm; fi
for name do
  case "$name" in nx2|t2|nepm) ;; *) echo "Unknown book $name" >&2; exit 2;; esac
  (
    cd "$name"
    mkdir -p tex/book
    cd tex/book
    : > expected-index
    for source in ../../*.md; do
      file=${source##*/}
      stem=${file%.md}
      # TextTools appends to existing intermediate files on some versions.
      : > "$file"
      : > "$stem.tex"
      rexx "$tools/preprocessMD.rexx" "$file"
      # Convert complete markers before Pandoc can wrap a multiword entry.
      # Only accept plain index terms, never interpolated TeX commands.
      sed -nE 's/^<!--index:([[:alnum:] .-]+)-->$/\1/p' "$source" >> expected-index
      sed -E 's/^%indexm%([[:alnum:] .-]+)-->$/\\index{\1}/' "$file" > "$stem.indexed.md"
      if grep -nE '^(%indexm%|<!--index:)' "$stem.indexed.md"; then
        echo "Invalid index entry in $source" >&2
        exit 1
      fi
      pandoc -f markdown+latex_macros -t latex --top-level-division=chapter \
        --syntax-highlighting=none "$stem.indexed.md" -o "$stem.texin"
      rexx "$tools/preprocessTEX.rexx" "$stem"
    done
    rexx "$tools/copyassets.rexx" "$name"
    typeset_book() {
      xelatex --no-pdf -shell-escape -halt-on-error -interaction=nonstopmode "$name.tex"
    }
    typeset_book
    biber "$name"
    makeindex "$name"
    typeset_book
    makeindex "$name"
    typeset_book
    # Match terms including repeated entries, independent of page order.
    sort expected-index > expected.sorted
    sed -nE 's/^\\indexentry\{([^}|]*)([|]hyperpage)?\}\{[^}]+\}.*/\1/p' "$name.idx" | sort > actual.sorted
    diff -u expected.sorted actual.sorted
    test -s "$name.ind"
    xdvipdfmx -V 1.7 "$name.xdv"
    cp "$name.pdf" ../../manual.pdf
  )
done
