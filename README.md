# Eastern Orthodox that is

Before the demise of OS/2 at the workplace forced me to go to Emacs
for all Personal Computer editing, I used the E3, T2, X2 and EPM editors.

This repository contains cross-platform versions of EPM, X2 and T2, built on
a [crexx](https://github.com/adesutherland/CREXX) core with a native GUI
for EPM, crxcurses for X2 and rxconsole for T2. I did some good work on them in the day (the nineties)
and I am happy to have them available again.

These are reverse engineered versions written in Rexx, but I want to
acknowledge the work of Tim Baldwin (XE, TC), Clark Maurer, Bryan Lewis, 
Jean Christophe Bandini, Richard Redpath, Davis Foulger, and Larry Margolis, who did
work on the originals, E, E3, and EOS2. Larry Margolis and Clark Maurer made EPM,
which was eventually included in OS/2 as its Programmer's Editor.

E in turn was influenced by IBM's Personal Editor, by Jim Wyllie.

X2 also includes some features from VM's XEDIT editor, which was originally written by Xavier de Lamberterie.

Both NEPM and NX2 here are programmable by Rexx, CREXX and the E macro language. As they share
the same CREXX engine, there was no reason to leave E macro's out of NX2.

## Editor books

| User’s Guide and Reference | Markdown | PDF |
| --- | --- | --- |
| nx2 | [Source](doc/nx2/manual.md) | [Book](doc/nx2/manual.pdf) |
| T2 | [Source](doc/t2/manual.md) | [Book](doc/t2/manual.pdf) |
| NEPM | [Source](doc/nepm/manual.md) | [Book](doc/nepm/manual.pdf) |

Run `sh doc/build.sh` to rebuild all three with TextTools. See the
[book build instructions](doc/BOOKS.md) for individual volumes and fonts.

# nepm — new EPM

A graphical editor inspired by OS/2 EPM. The command processor lives in
`nepm.rexx`. Swift and AppKit provide native document windows, text editing,
undo, file panels and highlighting. Each command runs in a fresh cREXX VM.

![nepm on macOS editing its own nepm.rexx command processor in Solarized Dark](docs/screenshots/nepm-macos.png)

## T2

A small terminal editor inspired by Tim Baldwin’s T 2.20 for DOS and OS/2.
Build with `ninja t2` or `make t2` and run `./build/t2 README.md`. Press Esc
to switch between the command line and the document, F1 for help and F3 to
quit. See the [T2 guide](doc/t2.md) for keys, profiles and Windows builds.

## Build

For the terminal editor, see [Linux](#building-nx2-on-linux) or
[Windows](#building-nx2-on-windows) build instructions.
The original graphical nepm app uses macOS AppKit. See the
[GTK4 and WinUI 3 prototypes](#gtk4-and-winui-3-prototypes) for other platforms.

Install the Xcode command line tools, Ninja 1.10 or later and CMake. Put
a matching set of cREXX `rxc`, `rxas`, `rxvm` and `rxforge` tools on PATH.
nx2 and nepm use the cREXX headers and libraries described in the
[terminal build notes](#building-nx2). Terminal tests use Expect.
From the project directory run

```sh
ninja
open -n build/nepm.app
./build/nx2 nepm.rexx
```

| Ninja command | Product or check |
| --- | --- |
| `ninja` | All three editors and their shared runtime components |
| `ninja nepm` | Build and ad hoc sign `build/nepm.app` |
| `ninja nx2` | Build `build/nx2` and `build/nx2b` without Swift |
| `ninja nx2b-console` | Build the single-file rxconsole fallback |
| `ninja t2` | Build T2 with the standard rxconsole and rxfs providers |
| `ninja test-t2` | Exercise T2 in a pseudo-terminal |
| `ninja test` | Run all three editor test suites |
| `ninja smoke` | Run the standalone AppKit document smoke test |
| `ninja -t clean` | Remove Ninja outputs. Local compiler and CMake caches can remain. |

### Managing development instances

| Command | Behaviour |
| --- | --- |
| `make run` | Build and open a fresh instance, keeping current sessions open |
| `make stop` | Request a normal Quit from each running nepm app in this checkout |
| `make restart` | Wait for Quit to succeed, then run `make run` |

These commands target the app in `build/nepm.app` and the standalone
`build/check` executable. Other checkouts and nx2 stay open. Respond to
any save prompts. If an instance remains open after 60 seconds, including
when you cancel Quit, the command fails without forcing it to exit or
launching a replacement.

Choose **nepm → About nepm** to see when that executable was compiled
in UTC. The timestamp stays with the running instance across rebuilds.

From the repository root, add the build directory to your shell PATH to use nx2 from any directory.

```sh
export PATH="$PWD/build:$PATH"
```

Run `nx2 .` or enter `E directory` in nx2 to browse a directory in FILELIST.
Use the arrow keys to select a row and Enter or E to open it. Backspace
goes up one directory. F7 and F8 page through the list. Closing a file
opened from FILELIST returns to its directory with the file selected.
Saving alone keeps the file open. F3 or Esc from FILELIST returns
to the editor, or exits if no files are open.

Both editors locate the shared resources automatically. Set `NEPMHOME` to
the absolute project directory only if you want to override the resource
root for `nepm.pro`, `keywords/`, `macros/` and `xmacros/`.
File arguments still resolve from the launching directory in nx2. Keep the
project tree and build products together. The app records the local tool
and project paths. Rebuild after moving them.

X2 macros require a recent macOS cREXX build with `libcrexxsaa.dylib`,
`library.rxbin`, `llcdynamic` and Classic host support beside `rxvm`.
The original Make targets remain available, including `make run`, `make nx2`,
`make test`, `make test-nx2` and `make smoke`.

## GTK4 and WinUI 3 prototypes

Both ports use the same C++ keyword scanner, profiles, E interpreter and
X2 command implementation as AppKit. Each window edits one UTF-8 document.
Windows saves using one line ending style per file. Keep the matching
`rxc`, `rxas` and `rxvm` on PATH. The optional Swift command-line helper
runs external macros without AppKit. Use only trusted macros. They run
with your account's permissions.

Press Escape to switch between the editor and command field. Use the
arrow keys to recall commands. Try `syntax reload`, `f words`, `g 12`,
`upper`, `s`, `n`, `p` or `q`. Type `menu` to restore a hidden menu row.
Use View and Palette for persistent font, appearance and syntax colours.
The personal syntax profile is `~/.nepm.pro` (on Windows, HOME or
USERPROFILE). Set NEPMHOME to the project root to use a different
resource tree. See [Syntax profile](#syntax-profile) below.

Use Macro → Link E to load `macros/lines.e`, then type `duplicate` or
`pre Hello`. Macro → Run accepts `.e`, `.rexx` and `.x` files. Try
`macro xupper`, `longest`, `chooser red green blue` or `datemenu`.
Type `resetmenu` to remove macro menus. The helper sends a snapshot to
the macro and applies changes only after success. Linked commands and
macro menus last for the current editor session.

### Linux graphical editor

![GTK4 nepm on Ubuntu showing the longest.x macro in Solarized Dark with a search for best_line in the command field](docs/screenshots/nepm-gtk.png)

Use GTK 4.10 or later, PyGObject, Swift 6 and the cREXX source and build
trees described in [Building nx2 on Linux](#building-nx2-on-linux).
From the repository on Ubuntu 24.04 run

```sh
sudo apt install python3-gi gir1.2-gtk-4.0 make cmake g++
cmake -S gui -B build/syntax -DCMAKE_INSTALL_PREFIX="$PWD/build"
cmake --build build/syntax --target install
make nepm-helper
/usr/bin/python3 linux/nepm.py
```

For editing and commands without external macros, replace `make nepm-helper`
with `make build/nepm.rxbin`. CMake detects a sibling
`DSL-Syntax-Highlighter` checkout. To specify another checkout, add
`-DDSLSH=/path/to/DSL-Syntax-Highlighter` to the configure command.
With `xvfb` and `xauth` installed, run
`xvfb-run -a /usr/bin/python3 linux/smoke.py`. With cREXX and the
helper built, run `python3 gui/test_helper.py` for the macro checks.

### Windows graphical editor

Use x64 Windows, .NET 8, Visual Studio 2022 with the C++ and WinUI
workloads, CMake and Swift 6 for Windows. Put the matching cREXX bin
directory (including the SAA DLL and library.rxbin) on PATH. From a
Developer PowerShell in the repository, adjust the source path and run

```powershell
$env:NX2_TOOLS = Split-Path (Get-Command rxvm.exe).Source
cmake -S gui -B build/syntax -A x64 "-DCMAKE_INSTALL_PREFIX=$PWD/build" -DCREXX_SOURCE_DIR=C:/apps/crexx
cmake --build build/syntax --config Release --target install
swiftc -DNEPM_HELPER -import-objc-header keywords.h gui/main.swift XHost.swift EPM.swift build/syntax/Release/nepm_syntax.lib -o build/nepm-helper.exe
Copy-Item nepm.rexx,xhost.rexx build
Push-Location build
rxc nepm.rexx
rxas nepm.rxas
rxc xhost.rexx
rxas xhost.rxas
Pop-Location
dotnet run --project windows/Nepm.csproj -p:Platform=x64
```

The unpackaged project copies the scanner, available helper binaries,
bytecode, sample macros, profile and keyword tables beside the executable.
Rebuild after changing resources. For a build without external macros,
omit `-DCREXX_SOURCE_DIR=...`, the Swift command and both xhost compilation
steps. Pass `-- --smoke` to the dotnet run command to exercise the editor
in a temporary directory. The following editing guide describes AppKit's
menus and shortcuts.

## Editing

Use **View → Font…** (⌘T) to choose a proportional or monospaced editor font.
⌘+ and ⌘− adjust the size by one point. **Reset Font** (⌘0) restores the
15-point system monospaced font. The choice applies to all nepm documents
and persists across launches. It leaves file contents and nx2 unchanged.

Use **View → Appearance** to select **Follow System** (the default),
**Light** or **Dark**. The choice applies to all nepm windows and persists
across launches. **View → Toggle Syntax Colours** controls highlighting
separately.

**View → Syntax Palette** selects EPM (the default), four classic LPEX
palettes or Solarized across all nepm windows. nepm remembers the choice.
Solarized follows the selected appearance, switching between a cream and
a deep blue-green background. It uses the same syntax rules as EPM.

Every palette follows **View → Appearance**. LPEX Default and Gray keep
their original OS/2 colours in Light mode and use charcoal in Dark mode.
LPEX Black and Indigo keep their original colours in Dark mode and use
white and pale lavender backgrounds respectively in Light mode.

LPEX uses nepm’s existing keyword tables and optional DSLSH parser.
Recognised tokens follow the classic language profiles where possible,
including underlined REXX labels and C preprocessor directives. Token
classification can differ from IBM's parsers. The palettes are built in
and require no VisualAge installation.

Uncheck **View → Show Menu Row** to use just the macOS menu bar.
Check it again to restore the row in every editor window. The row is
shown by default and nepm remembers the setting across launches.

In the OS/2 row, click a heading to open its menu, then move the pointer
across other headings to switch menus. Press Escape to dismiss the menu.
The macOS menu bar and toolbar remain available in either mode.

The toolbar provides file, clipboard, search, macro and file navigation actions. Hover over an icon for its name. Use Help → nepm Commands for a quick reference.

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

Both editors automatically colour **Simula 67** in `.sim` and `.simula` files.
The [Simula table](keywords/defaults/EPMKWDS.SIM) covers keywords, types,
standard procedures, operators and literals. The scanner recognises multiline
`COMMENT` and `!` comments, annotations after `END`, and `&` and `&&` exponents.
No Simula compiler is required.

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

On macOS and Linux, highlighting needs both the DSLSH editor library
and a compiler that supports `--syntaxhighlight`. If your regular `rxc`
lacks this option, build the separate parser from a matching cREXX source
tree that provides the `rxc-legacy` target.

```sh
make dslsh
ninja nx2
ninja nepm  # macOS only
```

Set `CREXX_SOURCE_DIR` if the cREXX build directory cannot identify its
source tree. The setup reuses an existing DSLSH checkout or downloads a
pinned revision into `build/DSL-Syntax-Highlighter`. It builds the parser
under `build/parser` and disables compiler exits only for that service.
Normal compilation and macros continue using the tools on PATH.

Make and Ninja first look for `DSL-Syntax-Highlighter` beside the
`orthodox` repository, regardless of the launch directory. They then try
`build/DSL-Syntax-Highlighter`. The cREXX build location comes from the
resolved path of `rxc` on PATH. The parser search checks the local parser,
then a parser-enabled `rxc-legacy` beside that `rxc`, then `rxc` itself.
Set `DSLSH` and
`NEPM_RXC` in the environment to override the checkout and parser paths.
Use `DSLSH= ninja nx2` for a build without the library.

The status shows **DSLSH…** while parsing and **DSLSH** when ready. Each
document uses a background parser process. The editors coalesce rapid edits
and send full UTF-8 snapshots. EPM colours appear during initial startup.
After the first parse, unchanged text keeps its colours while you type.
If middleware or the parser is unavailable, **EPM fallback** appears. Use
`syntax reload` to retry. Run `ninja smoke` followed by
`build/check --smoke --dslsh` for the AppKit parser test with the default profile.

## Shell commands in nx2 and nepm

Press Esc, enter `OS` followed by a command, and press Return. The
shorthand `!` accepts a command with or without a space.

```text
os git status
!pwd
! rxc program.crexx
```

nx2 runs the command in the directory where you started the editor.
When it finishes, press any key to return. nepm uses the current file's
directory (the application working directory for an untitled file)
and shows output and the exit code in a separate window. Use noninteractive
commands in nepm. On Windows use `!cd` to print the directory.

Each invocation uses a fresh shell (`/bin/sh` on macOS and Linux,
`cmd.exe` on Windows). Save first if the command needs your latest edits.
Only run trusted commands. The editor keeps command lines in its recall history.

## X2 macros in both editors

See the [macro manual](doc/macros.md) for the complete bundled command list,
lookup order and examples of writing each macro type.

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
| `longest` | Move to the first longest line and report its length |
| [`xkeep error`](xmacros/xkeep.x) | Keep lines containing error. Leave the text intact if none match |
| `noblanks` | Remove empty and spaces-only lines |
| `today` | Insert MM/DD/YY and keep the cursor at the start of the date |
| `date iso` | Insert YYYY-MM-DD. Also accepts REXX date codes, short (MM/DD/YYYY), long and full |
| `copydown` | Copy the top row of a block mark over the rows below it |
| `fillblck` | Tile a block mark using the rectangle from its upper left corner through the cursor |
| `back` | Backspace, joining to the previous line in column one |
| `rc top` | Execute TOP and report its return code |
| `m2f 1.88` | Insert a conversion from metres to feet and inches |
| `say 3+4` | Display the calculation in the message area |
| `sayin 4*5` | Insert the result into the text |

Try `chooser red green blue --t Pick a colour` to insert one item.
In nepm, choose from the menu and press OK. In nx2, use the arrow keys,
Home, End or Page Up/Down and press Enter. Escape cancels. This version
of chooser accepts a static list of words and an optional title.

X2 macros can use `WINDOW rows cols maxlines title`, add entries such as
`'WINLINE Green\nSETRESULT green'`, optionally set the initial row with
`WINSELECT 2`, then call `WINWAIT`. On selection, the row command runs
and the macro resumes with RC 0. Escape returns RC 17. Check RC before
using RESULT. Without WINWAIT, the editor shows the list on macro exit.
Use WINCLEAR to discard a pending list. Colour codes and selection
shortcuts are ignored.

For multi-row blocks in nx2, use `mark block` at each opposite corner.
For `fillblck`, then move to the bottom right of the pattern before running it.
Bare `date` uses cREXX `DATE()` (d Mon yyyy). Both `date` and `today`
accept Classic codes B, D, E, M, N, O, S, U and W. For example, `today e`
inserts DD/MM/YY and `date u` inserts MM/DD/YY. Classic uses fixed formats
independent of system regional settings.

In nx2, mark two lines containing 2 and 4 with `mark line` on each,
move to a blank line, then type `sum`. You can also use `avg`, `median` or `sdev`. Each calls
`markstat.x` with its own operation. For these numbers, `sum` inserts 6. Undo restores the previous text.

`xhost.rexx` runs the source in the cREXX Classic runtime with X as its
initial address environment. Both editors use `src/terminal/nxhost.c` and libcrexxsaa.
The editor commands live in `XHost.swift` and `src/terminal/xcommands.crexx`.
The macro receives its argument string, command RCs
and EXTRACT stems in its active REXX variable pool. Supported stems include
CURLINE, CURSOR, LINE n, LINETEXT, SIZE, FILENAME, MARK, MARKTEXT and INSERT (always on).
Editor commands include KEYIN, REPLACE, INPUT, DELETE 1, JOIN, BACKSPACE, MSG,
cursor movement, basic marking and nested MACRO. Unsupported commands
abort the edit. A successful text change is applied as one editor edit.

This is partial X2 compatibility. Screen and visibility fields are approximate.
nepm exposes a single-line selection as a block and multiline selections as
line marks. It returns a caret after execution. Popup keyboard interception (WINWAIT GETKEY), line hooks,
OS/2 services, .CMD execution and full file-ring control are unsupported.
Only run trusted macros. They run as your user, and discarding a failed
buffer edit cannot reverse external side effects.

## Interactive cREXX Level B macros

In either editor, run `colour` to try
[xmacros/colour.crexx](xmacros/colour.crexx). Green is selected initially.
Confirm to insert the colour at the cursor or cancel to leave the text alone.

Save your own macro in `xmacros/` or `macros/` with a lowercase
`.crexx` extension. Type the base name as a command. Built-ins take priority,
then Classic `.x` macros, then Level B `.crexx` macros. Use `macro colour.crexx`
to select the Level B version explicitly. An absolute path also works.
Both editors share a per-user cache of compiled Level B macros. The first
run of a new source version takes a few seconds while rxc and rxas run.
Subsequent runs reuse the binary and start a fresh VM with the same X
command handler as Classic macros.

The cache stores source snapshots and binaries in `nepm-macros-<uid>` under
`$TMPDIR` (default `/tmp`) or in `%LOCALAPPDATA%/nepm-macros` on Windows.
Changing the source or updating rxc, rxas or library.rxbin invalidates the
cached build. If you update other imported modules, clear the cache manually
with both editors closed.

Use `address X` for each editor command. To receive a value from the host,
initialize a variable and expose it on the command that returns the value.

```rexx
options levelb
main: procedure = .int
  result = ""
  address X "WINDOW 2 32 2 Pick a word"
  address X "WINLINE Yes\nSETRESULT yes"
  address X "WINLINE No\nSETRESULT no"
  address X "WINWAIT" expose result
  if rc = 17 then return 0
  if rc <> 0 then return rc
  address X "KEYIN" result
  return rc
```

Check RC before issuing another command. Returning zero commits the edits.
A nonzero macro return code discards the buffer changes. To read arguments,
declare `arg argv = .string[]` immediately after the procedure header.
The host supplies the source path in `argv[1]` and the argument string in
`argv[2]`.


### Line filters in macros

X2 macros in both editors can issue `X ALL`, `F 'text' ALL`, `ALL /text/`,
`EXCLUDE`, `SHOW`, `CHANGE`, `DEL ALL X`, `DEL ALL NX` and `RESET` through
`ADDRESS X`. A macro can leave a filter open for review. In nx2 use
`macro name` to invoke another macro while the filter is active. Macro
cursor positions count physical lines, including excluded lines.

This example changes every occurrence of old on lines containing TODO.
Check the return code before editing or deleting. A successful filter
returns 0, a search with no matches returns 1 and invalid filter options
return -6. A failed search leaves the previous filter in place.

```rexx
address X
'x all'
if rc <> 0 then exit
'f "TODO" all'
if rc = 0 then 'change /old/new/*'
'reset'
```

In nepm, E commands can use the same filter verbs directly or evaluate
a string with `command`. Link [filter.e](macros/filter.e), run
`showmatches TODO` to preview matches and `keeponlyvisible` to discard
the other lines. `keepmatches TODO` combines both steps.

```text
defc update_todos
   command 'all /TODO/'
   if rc == 0 then
      change 'old' 'new' all nx
   endif
   reset
```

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

### Custom menus in nepm

Choose **Macro → Run Macro…** and open [tools.e](macros/tools.e).
The new **Tools** menu offers **Insert ISO Date** and **Longest Line**.
**Macro → Hide Tools** restores the default set. If you use **Link E Commands…**
instead, enter `toolsmenu` to install it after linking.

![nepm on macOS showing tools.e and the Tools menu it added between Window and Help](docs/screenshots/nepm-tools.png)

```rexx
defc mymenu
   buildsubmenu 'mine', 10, 'Tools', '', 0, 0
   buildmenuitem 'mine', 10, 1001, 'Insert ISO Date', 'date iso', 0, 0
   showmenu 'mine'
```

The first argument names a set of additions. `showmenu` activates one set
across the application's menu bar and document windows until you switch
sets or quit. Use an existing title such as `Edit` to extend that menu.
Reusing a submenu ID within a set or an item ID within a submenu updates
the entry. Item commands run in the active document, including linked E
commands. Use style 4 for separators. nepm ignores OS/2 help IDs, other
styles and mnemonic markers (~).

For cREXX Classic, type `datemenu` to add two entries to **Edit** and
`resetmenu` to switch back to the default set. See [datemenu.x](xmacros/datemenu.x)
for the comma-separated `ADDRESS X` syntax. Use double quotes around
fields containing commas. These commands require the graphical editor.

## Building nx2

The standard nx2 terminal editor uses cREXX Level B and [crxcurses](https://github.com/adesutherland/crxcurses)
with the [current RXPA and raw input fixes](https://github.com/adesutherland/crxcurses/pull/1).
The `nx2b` target remains an alias for the same editor.

```sh
ninja nx2
./build/nx2 scratch.rexx
```

The first build clones the pinned crxcurses revision into
`build/crxcurses-work` and uses CMake and system ncurses to build the plugin.
Set `CRXCURSES_SOURCE_DIR` to an existing patched checkout to build offline.
On macOS, both `ninja` and `make` build the same native editor under
two names, `build/nx2` and `build/nx2b`. Run either directly to skip the
development launcher's build check. The build uses `rxforge` beside `rxc`,
the Forge standard library, the static rxfs provider and the cREXX runtime
archives. It links crxcurses and the editor bridge into the executable.
Classic macros still use the separate macro host.

Linux uses `rxvme` to run the terminal editor. The plugin build
infers the cREXX build directory from `rxc` and the source directory from
CMakeCache.txt. Set `CREXX_SOURCE_DIR` and `CREXX_BUILD_DIR` explicitly
for other layouts. Rebuild the plugin if the runtime ABI changes.

The crxcurses build needs libcrexxsaa and the matching interpreter headers.
It uses the shared EPM and optional DSLSH highlighter. The editing commands,
file ring, marks, search, undo and popup handling are written in Level B.
The native bridge connects the highlighter and runs Classic X macros in
separate processes. Only run trusted macros. They have access to your files.

Open multiple files with `./build/nx2 first.rexx second.crexx`. Use the
[nx2 key bindings](#nx2--full-screen-terminal-editor) below, including F1
for help, F2 for split/join and F4 for save. Press Esc to enter commands.
Try `syntax reload`, `mark block`, `c /old/new/*`, `macro macros/upper.rexx`,
`date iso` or `chooser red green blue --t Pick a colour`. Use F9 to undo
a macro as one edit. An unsupported ADDRESS X command cancels the edit.
The macro host allows eight nested invocations and waits up to 30 seconds
for a reply from each running macro. Graphical menu commands require nepm.

For a small single-file fallback, `ninja nx2b-console` builds
`./build/nx2b-console FILE` with the installed rxconsole provider.
It shares the UTF-8 file handling and keeps its original controls.
Enter splits a line, Tab inserts four spaces, F2 saves and F3 quits.
Both editors accept Ctrl-S and Ctrl-Q. Run `ninja test-nx2b` to exercise
both under Expect in real pseudo-terminals. Make supports the same targets.

Both Level B editors handle UTF-8 files with LF or CRLF and reject mixed
endings and symlinks. Saves replace the file after checking the previous
contents, so hard links, extended attributes and other metadata may change.
The file reader accepts up to 2,147,483,647 bytes. Practical limits depend
on memory. Edits rebuild the line index and undo stores whole buffers.
The crxcurses editor expands existing tabs at eight-column stops. Tab
inserts two spaces. Text rendering uses system character widths, which
can differ from terminal widths for complex emoji. Bracketed paste
accepts up to 16,384 characters. The console fallback retains its simpler
single-cell display.

### Building nx2 on Linux

Use a Linux checkout with its own `build/` directory and a UTF-8 terminal.
On Ubuntu, install the editor build and test dependencies with

```sh
sudo apt install build-essential cmake ninja-build git libncurses-dev expect
```

Build cREXX first. Use a matching Linux source and build tree with
`rxc`, `rxas`, `rxvm`, `rxvme`, `libcrexxsaa.so`, the Classic host libraries
and the rxfs plugin. With the cREXX bin directory on PATH, run

```sh
make nx2
make test-nx2
./build/nx2 scratch.sim
```

The equivalent Ninja targets are `ninja nx2` and `ninja test-nx2`.
Use an explicit nx2 target with Ninja because its default also builds
the macOS application. Both curses plugins must use the same wide-character
ncurses library. Set `DSLSH` to a matching DSL-Syntax-Highlighter checkout
for cREXX parsing, or set `DSLSH=` for keyword-table highlighting alone.

### Building nx2 on Windows

The Windows x64 console port uses the WinCon backend in crxcurses' PDCursesMod.
Both plugins link to one `nx2pdc.dll` so they share the screen and input queue.
Use a 64-bit MinGW-w64 compiler, CMake and Ninja. Put the matching Windows
cREXX `bin` on PATH. It must include rxvme, rxc, rxas, rxvm, rxfs, the SAA
DLL, library.rxbin and the Level C modules llcbrowser.rxbin, llccompiler.rxbin,
llcdynamic.rxbin and llctarget.rxbin. CMake caches the runtime path in
`NX2_RXVME`. Set it to the full path of rxvme.exe when switching SDKs.
Use a cREXX build with generated
RXPA headers and the corresponding source checkout.

From the project directory in PowerShell, adjust the two cREXX paths and run

```powershell
git clone https://github.com/rvjansen/crxcurses.git build/crxcurses-work
git -C build/crxcurses-work checkout --detach 320290279674235fae12c0abd52e62efba903d06
cmake -S tools/windows -B build-win -G Ninja -DCMAKE_BUILD_TYPE=Release `
  -DCREXX_SOURCE_DIR=C:/apps/crexx -DCREXX_BUILD_DIR=C:/apps/crexx/build `
  "-DCRXCURSES_SOURCE_DIR=$PWD/build/crxcurses-work"
cmake --build build-win
ctest --test-dir build-win --output-on-failure
.\build-win\nx2.exe scratch.sim
```

Keep the output directory directly under the project root. The launcher
locates the shared keyword tables, profiles, help and X macros there.
Windows uses the same profile lookup as macOS. To try EOS2 keys with
syntax highlighting on a black background, run
`.\build-win\nx2.exe --profile windows/nx2.pro scratch.sim`.
Use `--no-profile` to skip the personal profile. The smoke test opens a
private console, edits a CRLF file with spaces in its name, runs `xupper`,
saves, quits and checks the resulting bytes.

By default the Windows build uses EPM keyword tables. For DSLSH, add
`-DDSLSH=C:/apps/DSL-Syntax-Highlighter` to the CMake configuration
for nx2 or the GUI syntax DLL. Use a matching compiler with
`--syntaxhighlight` enabled. If your runtime lacks that switch, add
`-DDSLSH_RXC=C:/apps/parser/bin/rxc.exe` to select a separate syntax
server. Keep that executable available after building. By default nx2
looks beside rxvme.exe and the GUI uses NX2_TOOLS or the executable search path.
Rebuild the plugin or DLL used by your launcher and restart the editor.

Cross-compiling builds the native components only. Compile the two
bytecode files with the matching Windows cREXX tools.

## nx2 — full-screen terminal editor

The [X2 manual](http://www.tangbu.com/#/docs)
is the historical reference for compatibility work. The keys and commands
below describe the current nx2 implementation.

![nx2 editing nepm.rexx with syntax highlighting, line numbers and two files in the ring](docs/screenshots/nx2.png)

Run `./nx2 nepm.rexx macros/upper.rexx` from Terminal. The optional file
arguments open in a ring. For a blank document use `./nx2`.
The launcher checks the build before starting `build/nx2`. Paths can
include spaces and a leading `~/`.

The X2 manual in the ignored archive `orig/x2doc.zip` supplied the
function keys and marking commands. Use Esc for command input. On a Mac
you may need Fn to send function keys. F1 opens a TC-style help index.
Use 1–5 to jump to a topic, PgUp/PgDn to turn pages, Home for the index
and Esc to return to the file. Narrow terminals stack the panels. Scroll
with Up and Down. The command `help 4` opens the marking page directly.
Run `./nx2 --help` to print all five pages.

![nx2 F1 help showing the contents and first steps side by side](docs/screenshots/nx2-help.png)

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

Use `FILE` to save and close. `F` alone repeats a search and never writes a file.
Try `/hello/` or `F hello` to locate text, `/Hello/e` for exact case, Ctrl-F to repeat,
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
For .x macros see the shared X2 interface above.
Rectangle columns count characters, so tabs and wide glyphs may not align.
Undo groups consecutive typing and stores up to 150 snapshots. This version
targets modest UTF-8 files with LF or CRLF. Run `make test-nx2` for tests.

### Split and reflow text in nx2 and nepm

Use `KEY F2 = SPLITJ` to split at the cursor and press F2 again to
rejoin at the same position. The default nx2 F2 binding stays unchanged
until you reassign it. For paragraph editing, `TS` makes room for new
text and `TF` reflows from the current line to the next blank line.
See [Split, join and reflow text](doc/line-commands.md#split-join-and-reflow-text)
for spacing, indentation and margin options.

### Column ruler in nx2 and nepm

Enter `COLUMNS ON` above the text, `COLUMNS MIDDLE` for a ruler halfway
down the window, or `COLUMNS OFF` to remove it. `COLS` is the short form.
With no argument the command toggles the ruler. `TOP` and `MID` also work.
The setting belongs to the current file or window. Use a monospaced font
for accurate alignment. The ruler follows horizontal scrolling. In nx2 it
occupies a separate display row and counts bytes in HEX. In NEPM the middle
ruler overlays the scrolling document.

### Editing hexadecimal digits in nx2 and nepm

Enter `HEX ON` to see each line followed by its high and low hexadecimal
digits. `HEX OFF` restores the text view. Bare `HEX` toggles the display.
The same commands work in X2 macros through `ADDRESS X` and in nepm E
commands. Use `RESET` to leave a line filter before switching to HEX.

For example, the first column below represents A (hex 41).

```text
ABC
444
123
```

Move to a digit with the arrow keys and type 0–9 or A–F to overwrite it.
Changing the first 4 to 6 changes A to a (hex 61). Undo restores the previous
text. Save writes only the document, never the displayed digit rows.

Each digit column represents one UTF-8 byte, so a character like é uses
two columns (C3 A9). Control characters appear as dots. Line endings are
preserved separately. HEX rejects changes that would introduce a NUL,
a line break or invalid UTF-8. Use the normal text view to insert or delete
characters or change the length of a multibyte character.

### Filtering lines in nx2 and nepm

Enter these commands one at a time to keep only errors and warnings.

```text
X ALL
F 'error' ALL
F "warning" ALL
DEL ALL X
```

`X ALL` excludes every line. Each find shows additional matching lines.
Check the results before deleting. `DEL ALL X` deletes excluded lines,
while `DEL ALL NX` deletes visible lines. Both return to the full editor.
Use **RESET** or bare **ALL** to reveal all lines. Saving a filtered
document writes the full text. RESET keeps edits already made.

To change only visible lines, run `ALL /TODO/` and check the matches,
then enter `C /old/new/*` or `CHANGE 'old' 'new' ALL NX`. Both replace
every visible occurrence and leave hidden lines untouched. The filter
stays on the same records even when their text no longer matches.
Omit `*` or `ALL` to replace one occurrence starting at the current row.
Use `C /old/new/*e` for exact case. Use `ALL ~` before CHANGE to target
the other lines. Direct typing in the preview is disabled.

See [line filters in macros](#line-filters-in-macros) for X2 and E examples.

Use the first and last matching delimiters around a literal. For example,
`F 'O'Brien' ALL`, `F "say "hi"" ALL` and `ALL /src/lib/` need no escaping.
Without an active filter, `F 'error' ALL` starts a filter and `F 'error'`
finds one occurrence. Filters ignore ASCII case by default.

| Command | Effect |
| --- | --- |
| `ALL /error/` | Show only matching lines |
| `ALL /warn/+` or `ALL /debug/-` | Add or exclude matches |
| `ALL ~` | Swap visible and excluded lines |
| `ALL /TODO/es` | Match exact case and whole words |
| `ALL /abc/f`, `ALL /abc/l`, `ALL /abc/m` | Match at the start, at the end, or within marked rows |
| `EXCLUDE 3`, `EXCLUDE *`, `EXCLUDE LINE 7` | Hide three lines, through EOF, or physical line 7 |
| `SHOW` | Reveal the group under the cursor |
| `MARK COPY`, `MARK DELETE` | Copy or delete visible lines in a filtered selection |

Each hidden group appears as one row with a count. In nx2 use `MARK LINE`
and move to the other end of the range. In nepm select rows in the preview.

### nx2 profiles and keys

Try the supplied [example](nx2.pro.example) without changing your defaults.

```sh
./nx2 --profile nx2.pro.example notes.txt program.crexx
```

nx2 reads `~/.nx2.pro` on startup if present. `NX2_PROFILE` selects another
file. `--profile path` or `/P path` overrides that choice for one session.
Use `--no-profile` for built-in settings. These are plain text files using
a subset of X2 profile syntax. Keep shared syntax engine and token colour
settings in `nepm.pro` and `~/.nepm.pro`.

```text
* Settings for every file
INSERT = ON
WRAP = ON
SYNTAX = ON
TABSIZE = 2
KEY C-G = CmdText goto
KEY A-T = macro date iso
SYNONYM stamp = macro date

EXTENSION = txt
TABSIZE = 4
KEY F6 = macro xupper
```

`INSERT` selects insert or overwrite mode. `WRAP` controls whether a search
continues from the beginning of the file. `SYNTAX` controls highlighting.
`TABSIZE` sets how many spaces Tab inserts (1–32). Existing tab characters
still display at eight-column stops. `EXTENSION = txt` applies subsequent
settings to .txt buffers. `EXTENSION = *` resumes global definitions.
Extension settings take precedence over global values. Blank lines and
lines starting with `*` or `//` are ignored.

To follow the desktop appearance with nepm's Solarized colours, add
these lines before any `EXTENSION` section in `~/.nx2.pro`.

```text
PALETTE = SOLARIZED
APPEARANCE = SYSTEM
```

Use `profile reload` to apply changes. For a temporary change, enter
`set palette = solarized` then `set appearance = light` or
`set appearance = dark`. Solarized defaults to `SYSTEM`. The default
`PALETTE = EPM` keeps the classic blue screen. Explicit `COLOUR`
assignments override the corresponding screen areas in either palette.
Both palettes support EPM and DSLSH highlighting.

With a 256-colour ncurses entry, nx2 sends Solarized RGB colours directly
in iTerm2 and terminals advertising `COLORTERM=truecolor` or `24bit`.
Other terminals use the closest available indexed colours. In the main editor,
`SYSTEM` checks macOS appearance, the Windows app theme or the GNOME
colour scheme about once a second. On Linux, install the GIO development
files and pkg-config before building for GNOME support. When no desktop
setting is available, nx2 tries the terminal's `COLORFGBG` background
index and otherwise uses dark mode.

Press Esc to enter any of these commands.

| Command | Effect |
| --- | --- |
| `profile` | Show the active profile path |
| `profile ~/other.pro` | Load another profile |
| `profile reload` | Reread the active file and discard session overrides |
| `profile reset` | Restore built-in settings |
| `keys` | Browse active bindings. Use the arrows to scroll and Esc to close |
| `key F4` | Show a command binding |
| `key F13 = retrieve` | Bind Shift-F1. `S-F1` and `SHIFT-F1` are aliases for F13 |
| `pfline shift` | Show shifted bindings (F13–F24) or the profile’s custom shifted legend |
| `key F12 = retrieve` | Recall the last command for editing. Press again to go further back |
| `key F11 = retrieve +` | Move forward through the recalled commands |
| `pfline auto` | Show the live function-key legend, overriding custom profile text |
| `key F6 = macro xupper` | Bind F6 for this session |
| `key F6 = nop` | Disable F6 |
| `synonym stamp = macro date` | Allow `stamp iso` to run `macro date iso` |
| `set tabsize = 4` | Change the global Tab setting for this session |

A failed reload reports the offending line and retains the previous
settings. To persist changes, edit the profile and run `profile reload`.
Use trusted profiles because a binding can invoke a macro. Synonyms
expand once. Escape always opens the command line in the text area.

Bindings support F1–F12, arrows, Home, End, PgUp, PgDn, Insert, Delete,
Backspace, Tab, Enter, and terminal-delivered Ctrl and Alt letters.
Use `C-` or `Ctrl-` and `A-` or `Alt-`. Some terminals reserve combinations
or send Ctrl-I as Tab, Ctrl-M as Enter and Ctrl-H as Backspace.
On macOS, enable Option as Meta to send Alt combinations.

### Using the EOS2 profile in nx2

Load the included [EOS2 sample](eos2.pro) from the project directory.

```sh
./nx2 --profile eos2.pro test.crexx
```

You can also enter `profile eos2.pro` after pressing Esc. Use
`profile reset` for the standard nx2 layout. Loading the sample only affects the current nx2 session.

The screenshot uses the EOS2 bindings with the sample’s explicit colour assignments omitted so Solarized Dark stays visible.

![nx2 editing longest.x with EOS2 key bindings and Solarized Dark colours](docs/screenshots/nx2-eos2.png)

| EOS2 key | Action |
| --- | --- |
| F2 | Save |
| F4 | Save and close the current file |
| F5 / F6 | No action |
| F7 / F8 | Rename / prompt for EDIT |
| F10 / Alt-F10 | Next / previous file |
| Enter / Ctrl-Enter | Insert a line below / move to column one of the next line |
| Ctrl-Delete | Erase from the cursor to the end of the line |
| Alt-1 | Open the filename on the current line |
| Alt-B / Alt-L | Extend a block / line mark |
| PgUp / PgDn | Move a full page backward / forward |

The terminal must send distinct key sequences for modified keys. If your
terminal sends Return for Ctrl-Enter, use `cursor +1 0` or assign the
command to another key. The corresponding commands for Ctrl-Delete and
Alt-F10 are `eraseeol` and `previous_file`.

The profile accepts inline and multiline `/* ... */` comments, named PC
colours such as `COLOUR DATA = Light Grey on Blue`, and quoted PFLine
legends. By default nx2 displays as many of F1–F12 as fit the terminal,
using the active bindings. See [function keys and command history](doc/line-commands.md#function-keys-and-command-history)
for examples in both editors. Use `pfline shift`,
`pfline ctrl`, `pfline alt` or `pfline normal` to select a legend manually.
Terminals generally do not report changes to modifier keys alone.

nx2 approximates the PC palette with available terminal colours. The
sample's keyword reset starts buffers with plain text colours. Use
`syntax on` to enable the shared highlighter for the current file.
Settings for inactive X2 features such as browse mode, shadow lines
and comment formatting are accepted without adding those features.

### Transferring marks between files

1. Set both ends of a line or block mark in the source.
2. Switch files with F11 or F12, or open a destination with `e path`.
3. Position the cursor and use `mark copy` (Alt-C) or `mark move` (Alt-M).

Lines go below the current line, or into the first row of an empty file.
A rectangle starts at the cursor. Short rows are padded and missing rows
are created. The transferred text becomes the new mark. A move changes
both buffers in memory. Undo, redo and save apply separately in each
file. To reverse a move, undo in **both** files. Each keeps its own line
endings. `mark clear` cancels a pending transfer.

### Additional nx2 Classic macro support

The terminal host supports `EXTRACT` for KEY, OS, SCREEN, FLSCREEN,
FT, NAME, FILEINFO, RING, ALT, MARGINS, WRAP and MSGMODE. The returned
file information approximates historical fields such as margins, change
counts and autosave state. MARK.6 indicates whether a mark is in the
current file. MARKTEXT can read a mark in a different buffer.

Macros can inspect files with `NEXT_FILE` and `PREVIOUS_FILE`, returning
to the invoking buffer before editing. The host restores the invoking
file on exit. Search commands include `L`, `LOCATE`, `FIND REPEAT`,
`FIND RESTORE` and `C` with nx2's literal search options. Search state
is local to the macro. The original `remove /text/` and `markto text`
macros work when the optional archive is installed.

nx2 also searches `src/terminal/xmacros` before the private archive.
Its `totlines` counts nonempty lines across the ring. It keeps EXTRACT
stems at the top level because the current Classic host did not expose
SIZE.1 inside the original macro's local procedure.

In nx2, run `boxes` or `boxes 1` through `boxes 6` to choose single,
double, mixed (3 and 4), ASCII (5), or block (6) lines. Press F1 at
one corner, move to the opposite corner and press F2. Use the same
row or column for a straight line. F3 restores the usual keys.
Box mode belongs to the current buffer. Each drawing is one undo step.
