# Building the editor books

The three publications share the layout in `doc/boilerplate/preamble.tex`,
adapted from the cREXX Programming Guide. Each publication has a Markdown
manuscript, a master TeX file named after its directory and a generated
`manual.pdf`. The nx2 keyboard card lives in [card.md](nx2/card.md). The two terminal books share a keyboard drawing with different
function labels. NEPM uses the application screenshots in `docs/screenshots`.

## Build from the repository root

    sh doc/build.sh
    sh doc/build.sh t2
    sh doc/build.sh nx2 nepm

The script runs the ooRexx entry point in `~/apps/TextTools`. Set
`TEXTTOOLS` to use another checkout. Install ooRexx (`rexx`), Pandoc with
`--syntax-highlighting=none` support, XeLaTeX, MakeIndex, Biber and
xdvipdfmx. The original book fonts are Minion Pro, Avenir Next, IBM Plex
Mono, Bodoni URW Light and TeX Gyre Pagella. Make sure XeLaTeX can see
the system and user fonts. TextTools runs XeLaTeX with shell escape, so
build trusted sources only.

The script leaves working files in each publication's ignored `tex/book`
directory. After a successful build it copies the named PDF to
`doc/nx2/manual.pdf`, `doc/t2/manual.pdf` or `doc/nepm/manual.pdf`.

## Work directly in TextTools

For example, to work on T2 from the repository root, run

    mkdir -p doc/t2/tex/book
    cd doc/t2/tex/book
    rexx ~/apps/TextTools/build.rexx prepare
    rexx ~/apps/TextTools/build.rexx

The first command after changing directories stops after conversion. The
second builds `t2.pdf` there. Use the wrapper to refresh the published copy.
For another book replace `t2` with `nx2` or `nepm`.

Edit the Markdown in the publication root. TextTools turns hidden
`<!--index:Command line-->` entries into page references. For additional
chapter files use a new Markdown basename and add the corresponding
`\input{basename}` to the master before `\backmatter`.

The nx2 captures use the terminal colors and cell positions from live tmux
sessions, with temporary directory names shortened to `/work`. The common
cell layout and colors are in `nx2/terminal.tex`. Individual captures are in
`nx2/screen.tex`, `nx2/hex.tex` and `nx2/images/`.

Run `sh doc/figures.sh` after changing the keyboard or screen drawing,
then rebuild the books. This step uses TikZ, the standalone class and
Poppler's pdftocairo. The PNG files are included for normal book builds.
