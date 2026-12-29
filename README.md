# nepm — new EPM

A macOS prototype inspired by OS/2 EPM. The command processor lives in
`nepm.rexx`. Swift and AppKit provide native document windows, text editing,
undo, file panels and highlighting. Each command runs in a fresh cREXX VM.

## Build

Install the Xcode command line tools, Ninja 1.10 or later and Python 3.9+
with curses. Put a matching set of cREXX `rxc`, `rxas` and `rxvm` executables
in the same directory on PATH. The optional DSLSH middleware needs CMake.
From the project directory run

```sh
ninja
open build/nepm.app
./build/nx2 nepm.rexx
```

| Ninja command | Product or check |
| --- | --- |
| `ninja` | Both editors and their shared runtime components |
| `ninja nepm` | Build and ad hoc sign `build/nepm.app` |
| `ninja nx2` | Build the terminal editor `build/nx2` without Swift |
| `ninja test` | Run both product test suites |
| `ninja smoke` | Run the standalone AppKit document smoke test |
| `ninja -t clean` | Remove Ninja outputs. Local compiler and CMake caches can remain. |

To use nx2 from any directory, add the build directory to your shell PATH.

```sh
export PATH="$HOME/apps/nepm/build:$PATH"
```

Both editors locate the shared resources automatically. Set `NEPMHOME` to
the absolute project directory only if you want to override the resource
root for `nepm.pro`, `keywords/`, `macros/`, `xmacros/` and `xhost.py`.
File arguments still resolve from the launching directory in nx2. Keep the
project tree and build products together. The app records the local tool,
Python and project paths. Rebuild after moving them.

X2 macros require a recent macOS cREXX build with `libcrexxsaa.dylib`,
`library.rxbin`, `llcdynamic` and Classic host support beside `rxvm`.
The original Make targets remain available, including `make run`, `make nx2`,
`make test`, `make test-nx2` and `make smoke`.

## Editing

Each window has File, Edit, Search, View, Macro, Window and Help drop-down menus. The toolbar provides file, clipboard, search, macro and file navigation actions. Hover over an icon for its name. Use Help → nepm Commands for a quick reference.

Press Escape to enter the command field. Return runs a command, Escape returns
to the text, and the arrow keys recall previous commands.

| Command | Action |
| --- | --- |
| new | Create a document |
| e [path] | Open a file or show the file chooser |
| s, save | Save the current document |
| q, quit | Close the window with the usual save prompt |
| n, next / p, prev | Cycle through open documents |
| f words | Find the next occurrence, ignoring case and wrapping |
| g 42 | Go to line 42 |
| upper | Uppercase the selection or current line |
| macro ~/example.rexx | Compile and run a trusted macro |

Paths can contain spaces without quoting. Relative paths start at the
document directory or the home directory for untitled documents.

## Syntax profile

Both editors read [nepm.pro](nepm.pro) and then personal overrides in
`~/.nepm.pro`. The shipped profile sends only **.crexx** files to the
local cREXX syntax service. Other languages use the [EPM keyword
tables](keywords/README.md). Untitled buffers default to REXX.

For example, to enable the same parser for .rexx files and change keyword
colour, put these lines in `~/.nepm.pro`:

```text
syntax .rexx = DSLSH
colour keyword = 13
```

Press Esc and enter `syntax reload` in the document to reread the profiles
and keyword tables. Use `syntax off` or `syntax on` to toggle the current
document. `syntax .crexx = EPM` selects the keyword table instead, and
`syntax .crexx = OFF` disables the profile's highlighting for that extension.
The profile recognises syntax and colour settings only. It is not a full
XPROFILE implementation. `//` starts a comment. Names are case-insensitive.

Comments default to light green (`colour comment = 10`) on the editor
background. This setting applies to DSLSH and the supplied EPM tables.
Custom EPM tables retain their own delimiter colours. Other DSLSH colours
apply to all extensions using that service. Each `colour`
entry names a token role from nepm.pro, then a foreground index and an
optional background index. For example, `colour comment = 0 14` gives
black on yellow. Indices use the EPM palette, with -1 for the default.

### Building with DSL Syntax Highlighter

Ninja and Make detect `~/apps/DSL-Syntax-Highlighter` and use CMake to build
only its editor library under `build/`. Override the checkout path
with `DSLSH=/path/to/DSL-Syntax-Highlighter ninja`. The parser is the
local `rxc --syntaxhighlight` executable selected at build time. The profile
does not run arbitrary shell commands. Use `DSLSH= ninja` for a build
without the library.

The status shows **DSLSH…** while parsing and **DSLSH** when ready. Each
document uses a background parser process. The editors coalesce rapid edits
and send full UTF-8 snapshots. EPM colours appear during initial startup.
After the first parse, unchanged text keeps its colours while you type.
If middleware or the parser is unavailable, **EPM fallback** appears. Use
`syntax reload` to retry. Run `ninja smoke` followed by
`build/check --smoke --dslsh` for the AppKit parser test with the default profile.

## X2 macros in both editors

Press Esc, type `xupper` or `macro xupper`, and press Return. The example
[xmacros/xupper.x](xmacros/xupper.x) reads the current line through EXTRACT
and replaces it using Classic REXX. In nepm you can also choose an .x file
in Macro → Run Macro.

Both editors search [xmacros/](xmacros/) first, then `macros/`, then
the private `orig/xmacros/` directory. The latter contains the unpacked local package and its
`xmacros.lst` catalogue. It is optional and ignored by Git. Built-in
commands take priority over implicit macro names. Use `macro name args`
to explicitly select a macro. An absolute .x path also works. Unknown
editor commands do not fall through to the shell.

Try these on a scratch file. The copies in `xmacros/` work without the archive.

| Command | Result |
| --- | --- |
| `underl 0` | Underline a heading with equals signs |
| `back` | Backspace, joining to the previous line in column one |
| `rc top` | Execute TOP and report its return code |
| `m2f 1.88` | Insert a conversion from metres to feet and inches |
| `say 3+4` | Display the calculation in the message area |
| `sayin 4*5` | Insert the result into the text |

In nx2, mark two lines containing 2 and 4 with `mark line` on each,
move to a blank line, then type `sum`. You can also use `avg`, `median` or `sdev`. Each macro calls
`markstat.x` to insert 6. Undo restores the previous text.

`xhost.rexx` runs the source in the cREXX Classic runtime with X as its
initial address environment. The shared `xhost.py` adapter registers X
through libcrexxsaa. The macro receives its argument string, command RCs
and EXTRACT stems in its active REXX variable pool. Supported stems include
CURLINE, CURSOR, LINE n, LINETEXT, SIZE, FILENAME, MARK and MARKTEXT.
Editor commands include KEYIN, REPLACE, INPUT, JOIN, BACKSPACE, MSG,
cursor movement, basic marking and nested MACRO. Unsupported commands
abort the edit. A successful text change is applied as one editor edit.

This is partial X2 compatibility. Screen and visibility fields are approximate.
nepm exposes a single-line selection as a block and multiline selections as
line marks. It returns a caret after execution. X2 popups, line hooks,
OS/2 services, .CMD execution and full file-ring control are unsupported.
Only run trusted macros. They run as your user, and discarding a failed
buffer edit cannot reverse external side effects.

## cREXX filters

Start with [upper.rexx](macros/upper.rexx). Standard input contains one
line of hex-encoded UTF-8. Decode it with x2c, transform the text and
print one hex-encoded replacement with c2x. The encoding keeps embedded
line breaks intact. Use only trusted scripts. Macros run with your user
permissions and have no timeout. The source is compiled in a temporary
directory. This cREXX filter interface does not emulate the OS/2 EPM REXX host.

## Background

The [Netlabs EPM distribution](https://trac.netlabs.org/nepmd) describes
the EPM macro ecosystem, mode settings and command histories. Local references
included the tc command table and the EPM keyword files. The private
`orig/` directory is ignored and is unnecessary for building or running nepm.

If Launch Services cannot open the bundle, make run falls back to the
standalone executable. You can also use `make standalone` directly.

## EPM E source compatibility

Choose **Macro → Link E Commands…** and select [lines.e](macros/lines.e).
Press Esc and enter `duplicate` to copy the current line, or `prefix //`
to prepend two slashes. The alias `pre` also works. Alternatively,
`link /path/to/lines.e` registers commands across open windows until quit.
Link again after changing the source. Linked names take precedence over
built-ins. Run Macro on an E file invokes its first command without arguments.

The Swift interpreter supports a subset of E source including defc aliases,
arg(1), variables, .line, .col, .last, .filename (read only), getline,
replaceline, insertline, deleteline, keyin, sayerror, return, multiline
if/else/endif, concatenation, simple arithmetic, comparisons, upcase,
lowcase, length, strip and substr. Use explicit || for concatenation.
Line and column numbers start at one. Use UTF-8 and consistent line endings.

Linking discovers commands without validating their bodies. Unsupported
statements encountered at execution report a source line and discard pending
edits. This subset does not implement compiled .EX files, defproc, startup
hooks, loops, key definitions, marks, PM calls or the full EPM command set.

## nx2 — full-screen terminal editor

The [archived X2 manual](https://web.archive.org/web/20080210142603/http://www.tangbu.com/x2doc.htm)
is the historical reference for compatibility work. The keys and commands
below describe the current nx2 implementation.

Run `./nx2 nepm.rexx macros/upper.rexx` from Terminal. The optional file
arguments open in a ring. For a blank document use `./nx2`. This is a
separate X2-inspired front end built with Python 3.9+ and curses. It uses
the same cREXX command processor and hex filter protocol as the Mac editor.
Run `ninja nx2` after changing the terminal source in `src/terminal/nx2.py`
or shared cREXX sources. The compatibility launcher `./nx2` checks the
build before starting `build/nx2`. The shared highlighter builds with Apple clang++. No graphical session or Swift build is needed.

The X2 manual in the ignored archive `orig/x2doc.zip` supplied the
function keys and marking commands. Use Esc for command input. On a Mac
you may need Fn to send function keys. F1 opens a TC-style help index.
Use 1–5 to jump to a topic, PgUp/PgDn to turn pages, Home for the index
and Esc to return to the file. Narrow terminals stack the panels. Scroll
with Up and Down. The command `help 4` opens the marking page directly.
Run `./nx2 --help` to print all five pages.

| Key | Action |
| --- | --- |
| F1 | Help |
| F2 | Split at cursor or join at end of line |
| F3 | Quit current file. Y discards, N or Esc cancels, W writes and closes |
| F4 | Save |
| F5 / F6 | Edit current filename / open another file |
| F7 / F8 | Page up / down |
| F9 / F10 | Undo / redo |
| F11 / F12 | Previous / next file |

Enter moves to the next line, creating one at EOF. Ctrl-J inserts a blank
line. Ctrl-S and Ctrl-Q remain convenience aliases. Use `save name` for
Save As, or `save -LF` and `save -CRLF` to choose line endings. nx2 refuses
to overwrite an existing Save As destination or externally changed contents.

Try `/hello` to locate text, `/Hello/e` for exact case, Ctrl-F to repeat,
a bare line number to jump, or `c /old/new/*` to replace from the cursor.
Locate and change ignore case by default.

Use `mark block` at each corner of a rectangle or `mark line` on the first
and last lines. Move the cursor to the destination and use `mark copy`
or `mark move`. Other options include clear, delete, upper and lower.
Alt-B/L/C/M/D/U invoke block, line, copy, move, delete and clear when your
terminal sends Alt as an Escape prefix. On macOS enable Option as Meta
or type the commands. Ctrl-K retains the moving line selection.

Run `upper` or `macro /path/to/filter.rexx` on a mark or the current line.
Only run trusted macros. Paths are relative to the launch directory.
For .x macros see the shared X2 interface above. Profiles and cross-file
mark transfers are not yet implemented.
Rectangle columns count characters, so tabs and wide glyphs may not align.
Undo groups consecutive typing and stores up to 150 snapshots. This version
targets modest UTF-8 files with LF or CRLF. Run `make test-nx2` for tests.
