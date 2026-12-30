# Line commands

In nx2 and nepm, press **Esc** to enter a command, then **Enter** to run it.
Use the command line for the examples below. The numbers beside the text
in nx2 are line numbers, not command fields.

Commands apply to both editors unless a section names one. Command names
ignore case. Line numbers start at 1.

## Find a line

| Command | Effect |
| --- | --- |
| `G 42` or `GOTO 42` | Go to line 42 in the full document. |
| `F 'error'` or `FIND "error"` | Find one occurrence in the full document. In a filtered view, reveal one matching line. |
| `F 'error' ALL` | Show every matching line. If a filter is active, add the matches to the visible lines. |
| `ALL /error/` | Start a new view showing only matching lines. |

In nx2, `42` and `LINE 42` also go to line 42. Use `TOP` and `BOTTOM` to
move to the first and last rows. In the full document, `/error/` finds
text, and `F` alone or **Ctrl-F** repeats the last search. Use `FILE` to
save and close.

For a delimited search, the first delimiter and its last matching occurrence
enclose the literal text. For example, `F 'O'Brien' ALL` searches for
`O'Brien`, and `ALL /src/lib/` searches for `src/lib`.

## Exclude and reveal lines

Excluding a line hides it. A single row shows the number of consecutive
hidden lines. This row is called a *shadow*. Saving writes the entire
document, including hidden lines. Use `RESET` to return to ordinary typing.

| Command | Effect |
| --- | --- |
| `X ALL` or `EXCLUDE ALL` | Hide every line. |
| `X` or `EXCLUDE TOGGLE` | Hide the current line, or reveal the group under the cursor on a shadow. |
| `X 3` | Hide three physical lines, starting with the current line. |
| `X *` | Hide from the current line through the end of the document. |
| `X LINE 7` | Hide physical line 7, regardless of the number of shadows above it. |
| `X AREA` | Hide the current line and following lines up to the first less-indented line. |
| `X 'debug' ALL` | Hide matching lines while leaving other lines as they were. |
| `SHOW` | Reveal the group at the current shadow. |
| `SHOW 3`, `SHOW *`, `SHOW LINE 7`, `SHOW AREA` | Reveal the corresponding range. A shadow starts at its first hidden line. |
| `SHOW ALL` | Reveal every line while keeping the filtered view open. |
| `ALL ~` | Exchange visible and excluded lines. |
| `RESET` or `ALL` | Leave the filtered view. Edits already made remain in the document. |

### Refine a filter

Append flags after the closing delimiter. Filters ignore ASCII case by
default. Combine flags such as `es` for an exact-case whole word.

| Example | Effect |
| --- | --- |
| `ALL /warning/+` | Add matching lines to the current view. |
| `ALL /debug/-` | Exclude matching lines from the current view. |
| `ALL /TODO/e` | Match the exact case. Use `c` to ignore ASCII case. |
| `ALL /cat/s` | Match the word cat, skipping words such as catalog. |
| `ALL /BEGIN/f` | Match at the start of a line. |
| `ALL /END/l` | Match at the end of a line. |
| `ALL /TODO/m` | Search only the marked or selected rows. |

## Change visible text

To replace `old` only on lines containing `TODO`, run these commands
one at a time. Check the visible lines after the first command.

```text
ALL /TODO/
CHANGE 'old' 'new' ALL NX
RESET
```

With a filter active, `C /old/new/*` does the same replacement. Both forms
skip hidden lines. The same lines stay visible even if the replacement
removes the text used to find them.

| Command in a filtered view | Effect |
| --- | --- |
| `C /old/new/` | Replace one visible occurrence starting at the current row. |
| `C /old/new/*e` | Replace every visible occurrence with exact case. |
| `C /old//*` | Remove the matching text from visible lines. Keep the lines themselves. |

## Delete whole lines

`X` means excluded and `NX` means non-excluded (visible). Both deletion
commands require an active filter and return to the full document after
deleting lines. `DELETE` is an alias for `DEL`.

| Command | Delete | Keep |
| --- | --- | --- |
| `DEL ALL X` | Hidden lines | Visible lines |
| `DEL ALL NX` | Visible lines | Hidden lines |

For example, to keep only errors and warnings, first build the view.

```text
X ALL
F 'error' ALL
F 'warning' ALL
```

**Check the matches before deleting.** A search that finds nothing leaves
the previous view unchanged. If every line is still hidden, `DEL ALL X`
will delete the entire document. Use `RESET` to cancel the filter.

When the view contains the lines you want to keep, run `DEL ALL X`.
Use Undo to restore deleted lines. `RESET` does not undo a deletion.

## Work with a range

In a filtered view, use `MARK LINE` in nx2 at the first row and move the
cursor to the last row. In nepm, select the rows with the mouse or keyboard.
`MARK COPY` copies the visible lines to the clipboard. `MARK DELETE`
deletes only visible lines in the range. Both skip shadows.

### Ordinary editing in nx2

In the full document, enter `MARK LINE` at **both** ends of a range.
For a rectangle, use `MARK BLOCK` at opposite corners instead.

| Command | Effect |
| --- | --- |
| `MARK CLEAR` | Remove the mark without changing the text. |
| `MARK COPY` or `MARK MOVE` | Copy or move marked lines below the current line. A block starts at the cursor. |
| `MARK DELETE` | Delete the marked text. |
| `MARK UPPER` or `MARK LOWER` | Change the case of the marked text. |
| `COPY`, `CUT`, `DELETE` | Act on the mark, or on the current line if there is no mark. |
| `PASTE` | Insert the editor clipboard above the current line. |
| `INPUT text` | Insert a line containing text below the current line. |
| `SPLIT` or `JOIN` | Split at the cursor or join the current line to the next. |
| `ERASEEOL` | Remove text from the cursor to the end of the line. |
| `UNDO` or `REDO` | Reverse or reapply an edit. |

## Inspect and edit bytes

Leave any line filter with `RESET`, then use `HEX ON`. Each text line
has two rows of hexadecimal digits beneath it. Read each byte vertically,
high digit first.

```text
ABC
444
123
```

The first column is hexadecimal 41. Overtype the first 4 with 6 to change
A to a (61). Each digit column represents one UTF-8 byte. A character can
occupy several bytes. The editor rejects changes that would create invalid
UTF-8, a NUL or a line break.

Use `HEX OFF` to return to text editing. Bare `HEX` toggles the display.
Saving writes the document without the digit rows.
