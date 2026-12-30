# Line commands

In nx2 and nepm, press **Esc** to enter a command, then **Enter** to run it.
Use the command line for the examples below. The numbers beside the text
in nx2 are line numbers, not command fields.

Commands apply to both editors unless a section names one. Command names
ignore case. Line numbers start at 1.

## Function keys and command history

Use `KEYS` to see the current assignments or `KEY F5` to check a single
key. In nx2, use the arrows or Page Up and Page Down to scroll the list.
Press Esc to close it. The list includes bindings for the current file
extension and shows the full command even when the footer shortens it.

| Command | Effect |
| --- | --- |
| `RETRIEVE` or `RETRIEVE -` | Recall the preceding command for editing. |
| `RETRIEVE +` | Move forward through command history. |
| `KEY F12 = RETRIEVE` | Recall a command from the text area without pressing Esc. |
| `KEY F11 = RETRIEVE +` | Assign forward recall to F11. |
| `PFLINE AUTO` | Display live function-key assignments at the bottom of the window. |

After assigning those keys, press F12 repeatedly to go back and F11 to go
forward. Edit the recalled command and press Enter to run it, or press Esc
to cancel. Recall itself does not add a history entry.

In nx2 the example replaces Next file and Previous file for this session.
To keep the assignments, put the `KEY` lines in `~/.nx2.pro`. The automatic
footer fits as many keys as the terminal allows. If your profile supplies
a custom legend, `PFLINE NORMAL` restores it after `PFLINE AUTO`.

In nepm, function-key assignments last for the current window. The footer
appears when you assign a key. Use `KEY F12 = NOP` to remove that assignment.

### Shifted function keys

Shift-F1 through Shift-F12 correspond to F13 through F24. Add 12 to the
function-key number. For example, `KEY SHIFT-F5`, `KEY S-F5` and `KEY F17`
all query the same assignment. Shifted keys start unassigned.

To browse command history without changing the normal F11 and F12 bindings,
enter these commands or put the two KEY lines in your nx2 profile.

```text
KEY F13 = RETRIEVE
KEY F14 = RETRIEVE +
PFLINE SHIFT
```

Press Shift-F1 to recall older commands and Shift-F2 to move forward.
`PFLINE SHIFT` shows the shifted assignments unless an nx2 profile supplies
its own `S-PFLine` legend. Use `PFLINE NORMAL` to return to the normal display.
Changing the legend does not change the bindings.

If `KEY F13` shows the expected command but Shift-F1 does nothing, check
the system and terminal shortcuts. nx2 needs a distinct sequence for the
shifted key. Some keyboards also require Fn to send a function key.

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

## Split, join and reflow text

Position the cursor in the document before pressing Esc. You can also bind
these commands to function keys or use them in X2 and nepm E macros.
Leave a filtered view with `RESET` and a hex view with `HEX OFF` first.

### Split and rejoin at the same position

`SPLITJ` inserts a line break immediately before the cursor character.
The cursor stays at the end of the first part. At a line break, `SPLITJ`
removes just that break. Press the same key again without moving to restore
the original line, including all spaces and tabs.

For example, enter `KEY F2 = SPLITJ` and place the cursor between the two
spaces in `one  two`. The vertical bar below shows the cursor.

```text
Before        one | two

First F2      one |
               two

Second F2     one | two
```

This binding is optional. The default nx2 F2 command, `SPLITJOIN`, moves
the cursor to the second line after splitting.

### Make room for text and reflow a paragraph

| Command | Effect |
| --- | --- |
| `TS` | Split at the cursor and place the cursor on a blank line between the two parts. |
| `TS2` or `TS 2` | Leave two blank lines for new text. |
| `TS0` | Split without an intervening blank line. Move to the start of the continuation text. |
| `TF` | Reflow from the current line through the last nonblank line of the paragraph, using column 80 as the right margin. |
| `TF72` or `TF 72` | Reflow to column 72. |

`TS` removes spaces and tabs at the split and aligns the continuation
with the paragraph. Use `SPLITJ` when you need to preserve the spacing.

`TF` starts with the whole current line, even when the cursor is in the
middle of a word. It stops at a blank or whitespace-only line or the end
of the document. It preserves the first line's indentation and uses the
following line's indentation for continuations at the start of a paragraph.
It separates words with one space and leaves long words intact. Tabs in
indentation use eight-column stops. Other characters count as one column
per Unicode scalar.

For example, place the cursor on the space in `one two`, enter `TS`,
then type `new` on the blank line. Move back to the line containing
`one` and enter `TF` to produce `one new two`. An unfilled blank line
ends the paragraph, so use `TS0` if you want to reflow immediately.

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
