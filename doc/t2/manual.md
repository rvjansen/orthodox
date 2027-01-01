# Getting started with T2

T2 is a small full-screen editor in the tradition of Tim Baldwin's *T, A Tiny Editor* 2.20 (IBM Hursley, 1993). Its name comes from the OS/2 executable T2.EXE. You can run this edition in a terminal on macOS, Linux or Windows.

If you remember just three function keys at first, make them **F2** to save, **F3** to quit and **F4** to save changes and close. **F1** displays the rest. The assignments in this book assume the standard keyboard.

![The standard T2 keyboard](keyboard.png)

## Starting the editor

<!--index:Starting T2-->

From a built checkout on macOS or Linux, type

    ./build/t2

On Windows use `build\t2.cmd`. To start with two documents, put their names after the program name. Quote each name containing spaces.

    ./build/t2 orders.txt "delivery list.txt"

For the first exercise start without filenames. You can leave at any point with **F3**. Answer **N** if you need to go back and save your work. **Y** throws away the changes to the current document.

## Two places to type

<!--index:Command line-->

Start in the document and type `First delivery`. Press **Esc**. Look three rows up from the bottom. The cursor is ready for a command there. A second, shadow cursor shows where you left the document.

Enter `1` and press **Enter**. Try a second command, `/delivery/c`. You can issue commands in succession. Press **Esc** to return to the text at the match. If you type a command and see the letters appear in the document, check where the active cursor is.

Use **Up** on the command line to recall the last command. Press it again for an earlier command and **Down** to go forward. You may correct the recalled command before pressing **Enter**.

## Reading the status

<!--index:Focus line-->

A display such as `1/2 Line 3 Col 5 Insert` describes four things. You are in the first of two open files. The current line is the third line of that file. The next character goes in column 5. Text at and after that column will move to the right.

Press **F12**. The editor places the current line on the focus row. You can bring a line near the edge of the screen back to a comfortable reading position this way. Look again at the line number to distinguish moving the view from moving to another record.

# Making corrections

## Inserting and replacing

<!--index:Insert mode-->
<!--index:Replace mode-->

In a fresh session type the following three lines. Press **Enter** after the first two. Use the command line to enter `SAVE route.txt`, choosing another name if necessary.

    One hit
    Two hit
    Three hit

In Insert mode, **Enter** inserts a line below the current line. In Replace mode it moves to the next line. Check the indicator before you begin. **F6**, **Insert** and the command `INSERT` all switch between the two modes.

Return to the first line. Type a few letters and, before leaving that line, press **F9**. The line returns to its state when you entered it. Once you move away and come back, the starting point for this correction has changed.

## Finding a place

<!--index:Locate-->

Enter `1`, then `/two/c`. The final C lets lower-case *two* match *Two*. Try `L !Two!e` to specify the exact spelling. Here the exclamation mark takes the place of the slash. You can choose a delimiter that does not occur in the text, as in `L !src/main!`.

Use **Alt-F** to repeat the search. If your terminal takes this key for its own use, type `REPEAT FIND` on the command line.

## Deciding one match at a time

<!--index:Change-->

Go back to line 1 and enter `C/hit/yes/`. T2 asks what to do at each match. Answer **N** at the first, **Y** at the second and **L** at the third. Compare your screen with this list.

    One hit
    Two yes
    Three yes

**N** skipped the first occurrence. **Y** changed one and continued. **L** changed the current occurrence and stopped. Two other replies are useful on longer lists. **G** changes this occurrence and all remaining matches. **Q** ends the operation before changing the current match. Changes already made remain.

Press **F2** to save the corrected list. At a change prompt use **Q** to stop changing text. **F3** requests that you close the document itself.

# Working across files

## Marking a range

<!--index:Marks-->

Open the corrected route file. Enter `NEW`, type `Afternoon` and save it under a new name, such as `later.txt`. **F11** takes you to the preceding file. Check that the route is showing. **F10** and **F11** cycle forward and backward through the open documents.

Go to line 2. Press **Alt-L**, move to line 3 and press **Alt-L** again. If Alt is unavailable, enter `SET MARK` at each end. Use **Alt-Y** to visit the start of the mark and **Alt-E** to visit the end.

## Copying or moving

<!--index:Copy mark-->
<!--index:Move mark-->

Press **F10** to show the afternoon file. Put the cursor on the heading and use **Alt-C** or `COPY MARK`. The lines go below the current line. Your second file should now read

    Afternoon
    Two yes
    Three yes

Return to the route file and check that all three entries are still there. When a job is being transferred permanently, use **Alt-M** in place of **Alt-C**. That operation changes both files. Review and save each one.

Use **Alt-U** to clear a mark. **Alt-D** removes the marked lines themselves. For a change within the marked lines, use `CHANGE !yes!ready!*m`. The asterisk requests all occurrences and M confines the operation to the mark.

## Reading and writing parts of files

<!--index:GET-->
<!--index:PUT-->
<!--index:APPEND-->

Enter `GET later.txt` to bring a saved copy of the afternoon list into a document immediately below the current line. GET reads from disk. Save the list first if you need its latest changes.

To write a selection, mark the lines before giving the command. `PUT extract.txt` replaces the destination with just those lines. **Choose a new name for practice.** To collect another group at the end of the same file use `APPEND extract.txt`. For a copy of the whole document under a fresh name, use `PRINT copy.txt`.

# Command and keyboard reference

## Commands


| Command | Result |
| ----------------------- | ---------------------------------------------- |
| `EDIT path`, `E path`, `T path` | Open or switch to a file. Omit the path to cycle |
| `NEW`, `NAME path`, `N path` | Create an untitled buffer or change its name |
| `SAVE [path]`, `S` | Save, optionally under a new name |
| `FILE [path]`, `F` | Write even if unchanged, then close |
| `QUIT`, `Q`, `Q ALL` | Close, with confirmation for unsaved edits or quitting the entire ring |
| `GOTO 27`, `27` | Focus line 27 |
| `/word`, `L !word!c` | Locate from the cursor. C ignores case, E forces exact case, M restricts to the mark |
| `C/old/new/`, `CHANGE !old!new!*m` | Change exact matches. * replaces all, M restricts to the mark |
| `MARGIN 72`, `M 0` | Enable word spill or turn the margin off |
| `GET path` | Insert a file below the current line |
| `PUT path`, `APPEND path` | **Replace** the target with marked lines or append them |
| `PRINT path` | Write a copy to a new file |
| `DOS command`, `.command` | Release the console, run a host command and return |
| `VERSION` | Show the T2 version |

## Keyboard

<!--index:Keyboard-->

| Keys | Action |
| ----------------------- | ---------------------------------------------- |
| F1 | Show help. Page Up and Page Down scroll it, Esc returns |
| F2, F3, F4 | Save, quit, save if changed and close |
| F5 | User command, normally a shell |
| F7, F8 | Prepare NAME or EDIT on the command line |
| F9 | Restore the current line to its state on entry |
| F10, F11 | Next or previous document in the ring |
| F12 | Place the current line on the focus row |
| Enter | Move to the next line in Replace, insert a line below in Insert |
| Ctrl-Enter, Ctrl-Backspace | Insert or delete a line |
| Alt-S, Alt-J, Alt-R, Alt-T | Split, join, repeat or truncate a line |
| Alt-L, Alt-U | Set a line mark or clear it |
| Alt-C, Alt-M, Alt-D | Copy, move or delete the marked lines |
| Alt-Y, Alt-E | Visit the first or last marked line |
| Shift-F7, Shift-F8 | Shift marked lines left or right |
| Alt-F | Repeat the last locate |
| Alt-A | Adjust the current line to the margin |
| Alt-7, Alt-8, Alt-9 | Draw the top corners and top junction |
| Alt-4, Alt-5, Alt-6 | Draw side junctions and a crossing |
| Alt-1, Alt-2, Alt-3 | Draw lower corners and lower junction |
| Alt-minus, Alt-equals | Draw a horizontal or vertical line |

Some terminals intercept modified keys or send the same bytes as unmodified
keys. On macOS configure Option to send Esc as a prefix for Alt combinations.
Many functions also work by name on the command line, e.g. `split line`,
`delete line`, `set mark`, `next file`, `copy mark` or `repeat find`.

# Setting up T2

## A personal keyboard

<!--index:Profiles-->

T2 reads text definitions at startup. No executable patching is required.
For example, save these lines as a profile to start on the command line
in Replace mode.

    key a-r = repeat line
    colour mark lines = bright white on brown
    set command toggle = command
    set insert toggle = replace
    set tab spacing = 4
    set automatic indent = on
    set focus line = 3
    set right margin = 72
    set exact match = off


Supported entries include KEY and DEF, COLOUR for the eight screen areas,
and the settings above plus TAB EXPAND, COMMAND RECALL, HELP LINE and USER
COMMAND. Only use trusted profiles. Key bindings and the user command can
invoke a shell. T2 uses built-in help. Hardware settings, DOS printer devices
and binary patches from the original TKEY tool are outside this implementation.

T2 accepts UTF-8 with LF or CRLF and preserves the file's line endings.
By default tabs are preserved. An explicit `set tab expand = on` converts them
to spaces on load. The terminal view uses single-cell characters and substitutes
some Unicode glyphs for display. A save checks for external edits and refuses
to overwrite an existing unrelated file. Use a new name for Save As.

## Trying a profile

Save the example in a fresh file called `trial.def`. Close T2 and start again from the same directory.

    ./build/t2 --profile trial.def route.txt

Look for the active cursor on the command line and the word Replace in the status display. Try `/ONE`. The profile turns exact matching off, so the search should locate *One*. Press **Esc** to return to the text and **Alt-R** to repeat the line. Leave without saving if you wish to keep the practice file unchanged.

Set the environment variable `T2_PROFILE` to your chosen definition file to use it for subsequent sessions. When diagnosing an unexpected assignment, check the startup arguments and this variable first.

## Building the program

<!--index:Build-->

This edition uses cREXX Level B with rxconsole and rxfs. Install those providers with the matching rxc, rxas and rxvm programs on your search path. In the source directory on macOS or Linux run

    ninja t2
    ninja test-t2

The corresponding Make targets are `make t2` and `make test-t2`. Tests use Expect in a pseudo-terminal. On Windows run `windows\build-t2.cmd` from a command prompt and start the resulting `build\t2.cmd`.
