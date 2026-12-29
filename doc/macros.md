# Writing and running macros in nepm and nx2

Press **Esc**, type `colour`, then press **Enter**. Choose a colour and confirm
to insert it at the cursor. Cancel to leave the text alone. In nepm use the
dropdown and **OK**. In nx2 use the arrow keys and **Enter**.

Try the examples in a scratch file. Run only trusted macros. They run with
your permissions, and undo cannot reverse changes to other files or programs.

- [Choose a macro type](#choose-a-macro-type)
- [Find a command](#find-a-command)
- [Browse the bundled macros](#browse-the-bundled-macros)
- [Write an interactive Level B macro](#write-an-interactive-level-b-macro)
- [Write a Classic macro](#write-a-classic-macro)
- [Write a text filter](#write-a-text-filter)
- [Define E commands in nepm](#define-e-commands-in-nepm)
- [Troubleshooting](#troubleshooting)

## Choose a macro type

| Goal | File | How to run it | Editor |
|---|---|---|---|
| Write compiled cREXX Level B code that calls editor commands or opens a popup | [colour.crexx](../xmacros/colour.crexx) | `colour` | Both |
| Use Classic REXX and X2 commands such as `EXTRACT` | [xupper.x](../xmacros/xupper.x) | `xupper` | Both |
| Transform the selection or current line using standard input and output | [upper.rexx](../macros/upper.rexx) | `macro /absolute/path/to/upper.rexx` | Both |
| Define several named EPM commands, aliases or menus in one source file | [lines.e](../macros/lines.e) | Link once, then type `duplicate` | nepm |

The extension selects the interface. Both `.crexx` and `.rexx` can contain
Level B code. Only the interactive interface provides `ADDRESS X`.
The root files `nepm.rexx` and `xhost.rexx` are editor infrastructure.

## Find a command

### Bare names and explicit macro commands

Use lowercase filenames made of letters, digits and underscores, followed by
the extension. Save `greet.crexx` in [xmacros](../xmacros/) and type
`greet Ada`. The macro receives `Ada` as its argument string. No linking,
editor restart or manual compilation is needed.

1. In nepm, a linked E command wins, even over a built-in. In nx2, a profile
   synonym can rewrite the request first. For example, `SYNONYM stamp = macro date`
   makes `stamp iso` run `macro date iso`.
2. The editor tries its built-in commands.
3. For an unrecognised name, the editor searches **all** the folders below
   for `name.x`, then searches them again for `name.crexx`. The first match wins.
   A Classic file in a later folder can therefore hide a Level B file in an earlier one.

| Search order | nepm | nx2 |
|---|---|---|
| 1 | `xmacros/` | `xmacros/` |
| 2 | `macros/` | `macros/` |
| 3 | `orig/xmacros/` | `src/terminal/xmacros/` |
| 4 | — | `orig/xmacros/` |

These folders are relative to the editor root. Set `NEPMHOME` before launch
to override it. By default nepm uses the project path recorded at build time
and the nx2 shell launcher uses the parent of its binary directory.

| Command | What it selects |
|---|---|
| `colour` | Normal command lookup |
| `macro colour` | Macro lookup by name, skipping a built-in named `colour` |
| `macro colour.crexx` | Only the Level B version |
| `macro xupper.x` | Only the Classic version |
| `macro ~/work/greet.crexx Ada` | A particular file with an argument |

For an explicit `.x` or `.crexx` filename, nx2 checks the current working
directory before the table. nepm uses the table for simple filenames.
Use an absolute path to select an exact copy in either editor. If a path
contains spaces, use the full path without arguments. When passing arguments,
use a simple name or a path without spaces.

### Filters and E files

Give `macro` a path ending in `.rexx` to run a filter. In nepm, give `link` or
`macro` a path ending in `.e` to load E code. Neither type uses the folder
search above. Relative paths here start at the document's folder in nepm
(the home folder for an unsaved document) and the working directory in nx2.
Both expand `~/`. In nepm, **Macro → Run Macro…** also lets you choose a file.

## Browse the bundled macros

The tables cover the source tree shipped with the editors. An optional local
archive may add more commands. If present, open `orig/xmacros/xmacros.lst`
for its descriptions. Some archived macros require original X2 or OS/2 features.

### Insert and edit text

| Try | Effect |
|---|---|
| [colour](../xmacros/colour.crexx) | Choose Red, Green or Blue. Inserts the lowercase word. |
| [chooser](../xmacros/chooser.x) `red green blue --t Pick a colour` | Build a popup from space-separated words. The title is optional. |
| [date](../xmacros/date.x) `iso` | Insert YYYY-MM-DD. Also accepts `short`, `long`, `full` or a Classic DATE code. Bare `date` gives day, month name and year. |
| [today](../xmacros/today.x) | Insert MM/DD/YY and keep the cursor at the start. Try `today e` for DD/MM/YY. |
| [xupper](../xmacros/xupper.x) | Uppercase the current line. This copy takes precedence over [macros/xupper.x](../macros/xupper.x). |
| [upper](../macros/upper.rexx) | Uppercase the selection or current line. nepm uses a bundled filter and nx2 implements `upper` internally. |
| [underl](../xmacros/underl.x) `0` | Underline the current heading with equals signs. Levels 0–4 select different characters. The default is 1. |
| [back](../xmacros/back.x) | Backspace, joining with the previous line in column one. |
| [noblanks](../xmacros/noblanks.x) | Delete empty and spaces-only lines throughout the file and move to the top. |
| [longest](../xmacros/longest.x) | Move to the first longest line and report its length in bytes. |
| [copydown](../xmacros/copydown.x) | Copy the top row of a rectangular mark down the block. |
| [fillblck](../xmacros/fillblck.x) | Tile a block with the pattern between its top left corner and the cursor. |

For a multi-row rectangle in nx2, issue `mark block` at each opposite corner.
For `fillblck`, then move to the bottom right corner of the pattern. nepm
exposes a single-line selection as a block and a multiline selection as a
line mark, so use nx2 for these multi-row operations.

### Calculate and inspect

| Try | Effect |
|---|---|
| [m2f](../xmacros/m2f.x) `1.88` | Convert metres to feet and inches and insert the result. |
| [say](../xmacros/say.x) `3+4` | Evaluate a Classic REXX expression and display the result. |
| [sayin](../xmacros/sayin.x) `4*5` | Evaluate the expression and insert the result. Both expression macros use INTERPRET, so use trusted input. |
| [rc](../xmacros/rc.x) `top` | Run an editor command and show its return code. |
| [sum](../xmacros/sum.x), [avg](../xmacros/avg.x), [median](../xmacros/median.x), [sdev](../xmacros/sdev.x) | Insert the sum, mean, median or standard deviation of marked numbers. |
| [markstat](../xmacros/markstat.x) `range` | The shared statistics macro. Accepts `sum`, `avg`, `median`, `sdev`, `range`, `count`, `mode`, `product` or `all`. |
| [totlines](../src/terminal/xmacros/totlines.x) | In nx2, count nonblank lines across the file ring. |

To try statistics in nx2, put `2` and `4` on separate lines followed by a
blank line. Issue `mark line` on each number, move to the blank line and type
`sum`. The result is `6`. Press **F9** to undo.

### nepm menus and E commands

| Source | Commands |
|---|---|
| [datemenu.x](../xmacros/datemenu.x) | `datemenu` adds ISO and European dates to **Edit**. |
| [resetmenu.x](../xmacros/resetmenu.x) | `resetmenu` restores the default menus. |
| [lines.e](../macros/lines.e) | After linking, `duplicate` copies a line and `prefix //` or `pre //` adds a prefix. |
| [tools.e](../macros/tools.e) | Run the file or link it and type `toolsmenu` to add **Tools** with date and longest-line commands. |

## Write an interactive Level B macro

Save the following as `xmacros/greet.crexx`. Type `greet Ada` to insert
`Hello, Ada!` or `greet` to use the default name.

```rexx
options levelb
main: procedure = .int
  arg argv = .string[]
  name = argv[2]
  if name = "" then name = "world"
  address X "KEYIN Hello," name || "!"
  return rc
```

The host supplies the source path in `argv[1]` and all argument text in
`argv[2]`. Each `address X` call sets `rc`. Check it before calling another
command. Return zero to commit the edit. A nonzero macro return code
discards pending buffer changes.

### Add a popup

Save this as `xmacros/answer.crexx` and run `answer`.

```rexx
options levelb
main: procedure = .int
  result = ""
  address X "WINDOW 2 32 2 Pick a word"
  address X "WINLINE Yes\nSETRESULT yes"
  address X "WINLINE No\nSETRESULT no"
  address X "WINSELECT 1"
  address X "WINWAIT" expose result
  if rc = 17 then return 0
  if rc <> 0 then return rc
  address X "KEYIN" result
  return rc
```

`WINDOW` takes visible rows, columns, maximum entries and a title.
Each `WINLINE` separates the label from its command with the literal
characters `\n`. The initial choice is numbered from one. `WINWAIT` runs
the chosen row's command. Use `expose result` so the host can write the
value from `SETRESULT` into your variable. Cancel returns 17. Returning zero
in that case finishes quietly. `WINCLEAR` discards a pending popup.
`WINWAIT GETKEY` is unsupported.

## Write a Classic macro

Save this as `xmacros/tagline.x`. Put the cursor on a line containing
`Buy milk` and enter `tagline TODO` to get `TODO Buy milk`.

```rexx
address X
parse arg tag
if tag = '' then tag = 'NOTE'
'extract /curline/'
if rc <> 0 then exit rc
'replace' tag curline.1
exit rc
```

Classic macros receive one argument string. `EXTRACT` places values in
stem variables such as `curline.1`. Quote the command text so REXX evaluates
only the variables you intend. Use `'macro date iso'` to call another macro.

| X command | Use |
|---|---|
| `EXTRACT /CURLINE/` | Read the current line into `curline.1`. |
| `EXTRACT /CURSOR/` | Read the row and column into `cursor.1` and `cursor.2`. |
| `EXTRACT /SIZE/` | Read the line count into `size.1`. |
| `CURSOR 3 1` | Move to line 3, column 1. |
| `KEYIN text` | Insert text at the cursor. |
| `REPLACE text` | Replace the current line. |
| `INPUT text` | Insert a line below the current line. |
| `MSG text` | Display a message. |

## Write a text filter

Save this as `~/caps.rexx`. Select some text and enter `macro ~/caps.rexx`.
With no selection, the filter receives the current line.

```rexx
options levelb
import rxfnsb
source = x2c(linein())
say c2x(translate(source))
```

The editor sends one line of hexadecimal UTF-8. Decode it with `x2c`,
transform the text and print exactly one hexadecimal replacement with
`c2x`. Extra output can invalidate the replacement. For editor commands
or a popup, use an interactive macro instead.

## Define E commands in nepm

Save this as `~/notes.e`. Enter `link ~/notes.e` or use **Macro → Link E
Commands…**. Type `note` or its alias `nt` to prefix the current line.

```text
defc note, nt =
   getline text
   replaceline 'NOTE ' || text
   return
```

Linking registers the commands across open windows until quit. Link again
after editing. To run just the first command without arguments, enter
`macro ~/notes.e`. See [E source compatibility](../README.md#epm-e-source-compatibility)
for the supported subset and menu examples.

## Troubleshooting

- **Unknown command** — Check the editor root, filename and extension.
  Try an absolute path with `macro`. For E commands, link the file first.
- **A different macro runs** — Check linked names, profile synonyms,
  built-ins and earlier copies in the search order. Try `macro name.crexx`.
- **The first run takes a few seconds** — The editors share a cache of
  compiled interactive Level B macros. Editing the source triggers a new
  compilation. See [cache locations and imported modules](../README.md#interactive-crexx-level-b-macros).
- **An older X2 macro stops** — The editors implement part of X2.
  OS/2 services, line hooks and popup keyboard interception are unavailable.
  Check the [compatibility notes](../README.md#x2-macros-in-both-editors).
