# Introduction

## Before you begin

Suppose you have made a list of the jobs to be done in a small printing office. The telephone rings. A customer wants blue covers in place of green ones. How much of the list must you type again?

With nx2 you need type only the word *blue*. You can have the editor find each place where the old color occurs, or you can look over the orders and change just those for one customer.

In the first two lessons you'll make a list, correct it and put it away. In the third you'll pick out two orders and work with them together. Keep the list for the experiments later in the book.

## What you need

Use the full-screen nx2 editor in a terminal on macOS, Linux or Windows. Allow about 80 columns and 24 lines for the illustrations. A smaller window shows less of the file at one time.

We'll use **bold type** for keys and `typewriter letters` for what you type. In **Ctrl-F**, hold down **Ctrl** while pressing **F**. Where we say *enter a command*, do these three things.

Press **Esc** in the text area, type the command beside the arrow and press **Enter**.

When we say *type a line*, stay in the text area. There is no need to give a command before typing.

## Where your changes go

<!--index:Recovery-->
<!--index:Unsaved changes-->

Opening a file puts a working copy in memory. Move to another open file and back again. Your changes travel with the working copy. You can compare two documents this way before committing either one to disk.

Suppose you have changed a customer's address. You now have three choices.

* To keep the correction and go on working, press **F4**. You can make further changes and save again.
* To set the amended version beside the original, enter `SAVE revised.txt` with an unused filename. Check the name at the top before making the next change.
* To abandon the work since your last save, press **F3** and answer **Y** to the discard question. If in doubt, answer **N** and inspect the file.

When the editor reports that a file has changed on disk, keep both versions. Save your working copy under a fresh name. Open the original again and compare the affected lines. Decide which changes to carry over before writing another version.

### Getting out of difficulty

If a command appears among the words of your document, you were typing in the text area. Press **F9** and check what disappeared. Several letters typed in succession may count as one edit. Use **F10** to put them back if you need to make a smaller correction.

If the command line contains an unfinished instruction, press **Esc** to cancel it. If the editor shows counts in place of lines and you cannot type into the document, enter `RESET`. That ends a filtered view. If rows of figures appear beneath every line, enter `HEX OFF`.

Use **F1** to look up a key. The keyboard card at the end of the book gives the original assignments. After loading a profile, use `KEYS` to see which ones have changed.

# Getting Started

## Starting nx2

<!--index:Starting nx2-->

Choose a directory in which you may create a file. At the terminal prompt type the following and press **Enter**.

    nx2 --no-profile

This assumes nx2 is on your search path. From a built source tree use `./build/nx2` on macOS or Linux, or `.\build-win\nx2.exe` on Windows, in place of `nx2`. The option gives you the keyboard used in this book for this session.

To work on a file you already have, give its name after the option. For instance, the screen below shows a program opened as the first of two files. The editor uses different colors for comments, instructions and quoted text. The illustrations use /work as the sample directory.

![The nx2 editing screen with nepm.rexx open](screen.png)

**Read across the top.** The fraction tells which file you are editing and how many are open. At the right, `1:1` places the cursor on line 1 in column 1. `INS` means that typing inserts characters.

**Read down the left.** The figures are line numbers. They belong to the display. You can refer to them in a command and they will never be printed as part of your text.

## The command line

<!--index:Command line-->

Look just above the function keys at the foot of the screen. The arrow marks the command line. Press **Esc**, type `help 4`, then press **Esc** again. You have changed your mind before giving the command. Your text is as you left it.

Now press **F1**. On a Mac you may have to hold down **Fn** as well.

![Help with the index on the left and first steps on the right](images/help-index.png)

Press **4** to read about marks. Turn a page with **PgDn** and go back with **PgUp**. **Home** brings back the index. In a narrow window the two parts appear one above the other. Use **Up** and **Down** to scroll.

Press **Esc** to return to your work. Next time you can enter `HELP 4` to go directly to that page.

### Repeating a command

Press **Esc** and use **Up** to look back through commands you have given. Use **Down** to go forward again. You can change a recalled command before pressing **Enter**. Press **Esc** to leave it unused.

For a copy of the five help pages at the terminal prompt use `nx2 --help`.

## Getting acquainted with the keyboard

<!--index:Function keys-->

![Keyboard with the twelve nx2 function keys and cursor pad](keyboard.png)

The small captions above the top row show what the keys do when you start without a profile. Think of them in pairs.

**F1 and F2** give help and split or join a line.

**F3 and F4** close the present file and save it, respectively. Remember which is which. **F4** leaves the file on the screen.

**F5 and F6** let you edit the present filename or supply the name of another file to open.

**F7 and F8** show the preceding or following page.

**F9 and F10** undo and redo a change.

**F11 and F12** bring the preceding or following file to the screen.

### The cursor keys

Follow the four arrows in the lower right of the picture. Each moves the cursor one place in its direction. **Home** takes you to the beginning of a line and **End** to its end. **Backspace** erases to the left. **Delete** erases at the cursor.

The arrangement of your keys may differ. If a function key adjusts the sound or brightness, try **Fn** with it. Enter `KEYS` to see the assignments for the file you are editing. Press **Esc** to leave the list.

# Practice Sessions

## Lesson 1. Making a file

<!--index:Creating a file-->

Start nx2 with an empty file as described in Chapter 2. Type the four lines below. Press **Enter** after each of the first three. Leave the cursor at the end of the last line.

    Adams   green covers
    Bell    white cards
    Adams   green labels
    Cole    green covers

Leave three spaces after Adams and four after each shorter name. The colors should start in column 9.

### Correcting a mistake

Suppose you typed *card* in place of *cards*. Enter `2` to go to the second line. Press **End** and type `s`. If you already had the final letter, try removing it with **Backspace** and typing it again.

Press **Home** and then **Right** once. The cursor is on the second letter of Bell. With `INS` showing, type `x`. See how the letters move to make room. Press **Backspace** to remove the extra letter.

**Insert** switches between inserting and writing over an existing character. Press it twice, watching the indicator each time. Leave the editor in insert mode.

### Naming and saving your work

Enter the following command, choosing another name if you already have a file of this name.

    SAVE orders.txt

The list stays on the screen. Press **F3** to close it. When this was the only file open, you are back at the terminal. Type `nx2 --no-profile orders.txt` to see your list again.

## Lesson 2. Changing an order

<!--index:Undo-->

Cole wants blue covers. Adams still wants green ones. We'll arrange to see the second order for covers before making any change.

Enter `TOP`, then enter `/covers/`. Look at the name on the line. Press **Ctrl-F** to find the next occurrence. When you reach Cole, press **Home**. Enter this command without the asterisk used for a general change.

    C /green/blue/

Read the list once more. The last line should now read

    Cole    blue covers

Press **F9**. The green covers are back. Press **F10** and they are blue again. Press **F4** to save this correction.

### Dividing a line

On the last line put the cursor on the **b** of *blue*. Press **F2**. The text beginning with *blue* goes to the following line. Notice the difference between this and pressing **Enter**, which moves you to the next line, creating one at the end of the file.

Use **F9** to return to the four orders. To join two lines with the usual **F2** assignment, go to the end of the upper line and press **F2**. Check the spacing at the join.

### Making room for a note

In a fresh file (enter `NEW`) type `one two`. Put the cursor on the space. Enter `TS` and type `new` on the blank line. Go back to the first line and enter `TF`. Read the result.

    one new two

Press **F3**, then **Y** to discard just this experiment. Check the filename at the top before proceeding.

## Lesson 3. Picking out the Adams orders

<!--index:Filters-->

Sometimes you want to look at several lines together although they are separated in the file. Enter

    ALL /Adams/

You can now read both Adams orders together. The counts between and below them account for the missing lines. The following diagram gives the line numbers and the contents of the view.

    1   Adams   green covers
        -------- 1 line hidden --------
    3   Adams   green labels
        -------- 1 line hidden --------

The numbers tell you that the labels still occupy line 3. Enter `ALL ~`. This time you see Bell and Cole. Enter `ALL ~` once more to bring Adams back.

### Changing the orders together

Adams has decided on buff paper for both jobs. Check that you see just the two Adams lines. Enter

    CHANGE 'green' 'buff' ALL NX

Here NX means the lines in view. Enter `RESET` and compare your work with the following.

    Adams   buff covers
    Bell    white cards
    Adams   buff labels
    Cole    blue covers

Press **F4**. Remember that saving while the other lines are hidden also saves those lines. To make a separate file of selected orders, use the method on the next page.

## Lesson 4. Preparing a second list

<!--index:Save As-->

First make a working copy. Enter `SAVE adams.txt` using an unused name. Check that the name at the top has changed before doing anything else.

Enter these commands one at a time.

    X ALL
    F 'Adams' ALL

The first command hides everything. The second brings back every line containing Adams. Count the orders. There should be two.

**Stop if the list is wrong.** A search that finds nothing can leave every line hidden. Enter `RESET` and start again. Deleting hidden lines in that condition would empty the file.

When the right two orders are showing, enter

    DEL ALL X

The two orders are now lines 1 and 2. The counts have disappeared. If you made a mistake, press **F9** at once. When you are satisfied, press **F4**.

### Comparing the two files

Enter `E orders.txt`. There are four orders in this file. Press **F11** to see the two selected orders in the other file. **F12** brings you back. The open files form a ring, so that going forward from the last brings you to the first.

You may continue working with either list. To finish, press **F3** for each file. If you are asked about changes and are uncertain what they are, press **N** to return and examine the file.

# Editing Techniques

## Moving lines and blocks

<!--index:Block marks-->

Type the following in a new file, lining up the figures as shown.

    red    12
    blue   24
    white  36

In this example the figures occupy columns 8 and 9. Place the cursor on the 1 and enter `MARK BLOCK`. Move to the 6 and enter `MARK BLOCK` again. You have drawn a rectangle by giving the editor its opposite corners.

    red    [12]
    blue   [24]
    white  [36]

The brackets indicate the mark. You needn't type them. Enter `MARK CLEAR` to take the mark away. The figures remain.

### Copying a whole line

Enter `MARK LINE` on line 1. Repeat the command on line 2, then move to line 3. Enter `MARK COPY`. The copy goes **below** the destination line.

    red    12
    blue   24
    white  36
    red    12
    blue   24

A block copy starts **at** the destination cursor. You can choose a destination in another open file with **F11** or **F12**. Use `MARK MOVE` when you want to remove the original as well.

For your first experiments use ordinary letters and spaces. A tab or a wide character can occupy several screen positions. Column marks count characters.

## Working with directories

<!--index:FILELIST-->

Enter `E .` to see the directory in which you started nx2. You can also start the editor with `nx2 .`. The directory display is called FILELIST.

Move the highlight with the arrow keys. Press **Enter** or **E** on a directory to look inside. **Backspace** goes up one level. **F7** and **F8** page through long lists.

Open an ordinary file. Save it with **F4** if you have changed it and wish to keep the changes. You are still editing the file. Close it with **F3** and you will find yourself back in the directory with the same entry selected.

If nx2 cannot open a file as UTF-8 text, FILELIST shows the error at the bottom and keeps the selected row. Choose another file or press **F3**.

Press **Esc** or **F3** in FILELIST to return to the editor. If there are no files open, you leave nx2.

## Rearranging a paragraph

<!--index:Paragraphs-->

Put the cursor on the first line you wish to rearrange. Enter `TF40` to fit the words into a narrower measure. The editor stops at a blank line. If you started halfway down the paragraph, look at the lines above the starting point. They have been left alone.

For a paragraph that is to end at column 72 use `TF72`. Plain `TF` uses column 80. The setting called WRAP in a profile governs searching. Use TF for arranging words on the page.

To leave two lines for an insertion, use `TS2`. To divide at the cursor without an empty line, use `TS0`. Fill any empty lines before reflowing if you want the parts treated as one paragraph.

## Looking at the bytes

<!--index:UTF-8-->

Enter `NEW`, type `ABC` and enter `HEX ON`. If you have been using a filter, leave it first with `RESET`.

    ABC
    444
    123

Read **down** the first column. The two digits of the letter A are 4 and 1, or hexadecimal 41. Move with the arrows to the first 4 and type `6`. Look again at the letter directly above it.

    aBC
    644
    123

The small a has the value 61. Press **F9** to put back the capital. Enter `HEX OFF` to remove the figures.

### What the figures mean

Each column of figures accounts for one byte. A letter such as é takes two bytes in UTF-8, C3 and A9. A dot in the text row can stand for a control character. Line endings are handled separately.

You may type 0 through 9 and A through F on the digit rows. The editor refuses a change that would produce a zero byte, a line break or invalid UTF-8. Go back to the text display to insert or remove characters.

Only the text is saved. The two rows of figures are supplied by the editor each time you ask for them. Close the practice file with **F3** and discard it.

# Command Reference

Look up the command by its full name. The entries are arranged alphabetically, with internal commands and supplied macros in the same list. Each command has a page of its own. Look in the index for short forms such as E or Q. Alternative spellings appear with the full command.

**Type** tells you who carries out the request. An internal command is part of nx2. The macros listed here are programs supplied with the editor. Each entry gives the source path relative to the editor root. If you have two programs of the same name, use MACRO with an explicit path.

**Default PF** gives the program function key on the standard keyboard. PF4 means the key marked F4. An unassigned command can still be entered by name. Enter `KEYS` to see the assignments for the active file. On some keyboards you must hold Fn as well.

**Format** shows what to type after pressing Esc. Replace words such as *path* or *text* with your own values. Square brackets enclose optional parts. When several forms appear, choose one. In the examples, enter one command at a time and inspect the result before continuing.

**See also** leads to related commands. Use the keyboard card for a quick check of the usual assignments. Chapter 6 shows how to change them. Chapter 7 explains how to write your own macros.

\startcommandpages

## ALL {#cmd-all}

<!--index:ALL-->

Purpose
:   Inspect selected lines together without changing their order.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `ALL /text/[options]   ALL ~   ALL`

**Example**

    ALL /paper/
    ALL /card/+
    ALL /white/-
    ALL ~

Begin with the lines containing paper. Add those containing card, then hide any containing white. The last command exchanges hidden and visible lines. Repeat it to see the selection again.

**Remarks**

Use `e` for exact case, `s` for whole words, `f` or `l` for the beginning or end of a line, and `m` for marked rows. Combine flags as in `ALL /Bell/es`. Plain ALL ends the filter. Saving writes even the hidden lines.

![After ALL /paper/ the two matching lines appear between two shadows.](images/all.png)

**See also**  [EXCLUDE](#cmd-exclude), [FIND](#cmd-find), [SHOW](#cmd-show), [RESET](#cmd-reset)

## AVG {#cmd-avg}

<!--index:AVG-->

Purpose
:   Insert the arithmetic mean of the marked numbers.

Type
:   Classic Rexx macro • `xmacros/avg.x`

Default PF
:   Unassigned

Format
:   `AVG`

**Example**

    avg

Put 2 and 4 on successive lines. Mark both with Alt-L at the two ends. Move to a blank line and run the macro. The mean is 3.0.

**Remarks**

AVG calls MARKSTAT AVG. If there are other numbers in the same rows, mark just the desired column with a rectangle.

**See also**  [MARKSTAT](#cmd-markstat), [MEDIAN](#cmd-median), [SUM](#cmd-sum)

## BACK {#cmd-back}

<!--index:BACK-->

Purpose
:   Backspace within a line or join it to the preceding line.

Type
:   Classic Rexx macro • `xmacros/back.x`

Default PF
:   Unassigned

Format
:   `BACK`

**Example**

    back

Put paper on the line below blue. From column one of paper, run BACK. The macro goes to the end of the preceding line and joins the two parts.

**Remarks**

Supply any needed space before joining. In other columns the macro asks the editor to backspace. The physical Backspace key normally invokes the internal editing operation.

**See also**  [BACKSPACE](#cmd-backspace), [JOIN](#cmd-join)

## BACKSPACE {#cmd-backspace}

<!--index:BACKSPACE-->

Purpose
:   Erase the character immediately before the cursor.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Backspace

Format
:   `BACKSPACE`

**Example**

    BACKSPACE

Place the cursor on the second l of Bell. The first l disappears and the second takes its place. Try Undo before experimenting at a line boundary.

**Remarks**

At column one the line break itself is to the left. Removing it joins this line to the preceding one. On the command line the key edits your command.

**See also**  [DELCHAR](#cmd-delchar), [JOIN](#cmd-join), [BACK](#cmd-back)

## BACKWARD {#cmd-backward}

<!--index:BACKWARD-->

Purpose
:   Move the view and the cursor back by one screenful.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `BACKWARD`

**Example**

    BACKWARD

In a long file go to the last row, then issue BACKWARD twice. Watch the line number change as earlier material comes into view.

**Remarks**

The step depends on the height of the text area. The cursor keeps its column where possible. PAGEUP can first reposition the view around the current row. That is the command on F7.

**See also**  [FORWARD](#cmd-forward), [PAGEUP](#cmd-pageup), [TOP](#cmd-top)

## BOTTOM {#cmd-bottom}

<!--index:BOTTOM-->

Purpose
:   Go to the start of the last row.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `BOTTOM`

**Example**

    BOTTOM
    INPUT End of list

In a practice file, go to the bottom and add a final note below the last line. If the file already ended with a line break you may find a blank row there.

**Remarks**

In a filtered display the last row can be a shadow. Open it with SHOW before deciding which records you have reached.

**See also**  [TOP](#cmd-top), [GOTO](#cmd-goto), [INPUT](#cmd-input)

## BOXES {#cmd-boxes}

<!--index:BOXES-->

Purpose
:   Draw a rectangle or straight line using two corners.

Type
:   Classic Rexx macro • `src/terminal/xmacros/boxes.x`

Default PF
:   Unassigned

Format
:   `BOXES [style]`

**Example**

    boxes 5

In a practice file with room to draw, press F1 at one corner, move to the opposite corner and press F2. Use the same row or column for a straight line. Press F3 to restore the usual keys.

**Remarks**

Styles 1 and 2 give single and double lines, 3 and 4 mixed lines, 5 ASCII and 6 blocks. The temporary keys belong to this buffer. Each drawing is one undo step.

![The opposite corner is at line 6, column 24. F3 ends drawing mode.](images/boxes.png)

**See also**  [KEYS](#cmd-keys), [UNDO](#cmd-undo), [FILLBLCK](#cmd-fillblck)

## CHANGE {#cmd-change}

<!--index:CHANGE-->
<!--index:C-->

Purpose
:   Replace one or more occurrences of a string.

Type
:   Internal command

Default PF
:   Unassigned

Also called
:   C

Format
:   `CHANGE /old/new/[options]`

**Example**

    C /brown/buff/
    C /brown/buff/*
    C /Brown/Buff/*e

Try each form separately. The first changes one occurrence from the cursor. An asterisk repeats through the remainder of the document. The last form also observes case.

**Remarks**

In a filtered view the asterisk applies to all visible occurrences. CHANGE 'brown' 'buff' ALL NX gives the same scope. The filter keeps the same records even when their text changes. Use RESET to inspect the whole file.

![Three green orders changed to buff. The message gives the count.](images/change.png)

**See also**  [ALL](#cmd-all), [FIND](#cmd-find), [LOCATE](#cmd-locate), [UNDO](#cmd-undo)

## CHOOSER {#cmd-chooser}

<!--index:CHOOSER-->

Purpose
:   Choose one of several words to insert.

Type
:   Classic Rexx macro • `xmacros/chooser.x`

Default PF
:   Unassigned

Format
:   `CHOOSER words [--t title]`

**Example**

    chooser red green blue --t Pick a colour

Put the cursor where the color belongs. Move to green with the arrows and press Enter. Press Esc instead to dismiss the list without choosing.

**Remarks**

Separate the choices with spaces. The words after --t form the title. For a fixed list with its own program see COLOUR.

![The title follows --t. Use Down to select green.](images/chooser.png)

**See also**  [COLOUR](#cmd-colour), [KEYIN](#cmd-keyin), [MACRO](#cmd-macro)

## CMDTEXT {#cmd-cmdtext}

<!--index:CMDTEXT-->

Purpose
:   Put the beginning of an instruction on the command line for completion.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `CMDTEXT command`

**Example**

    KEY F13 = CMDTEXT GOTO

Press Shift-F1 in the text area. The editor supplies GOTO and a space. Type a line number and press Enter. Press Esc instead to abandon the command.

**Remarks**

Use this form for a key that needs a different argument each time. A binding such as KEY F13 = GOTO 10 always goes to the same line immediately.

![The cursor waits after GOTO for the line number.](images/cmdtext.png)

**See also**  [KEY](#cmd-key), [RETRIEVE](#cmd-retrieve), [GOTO](#cmd-goto)

## COLOUR {#cmd-colour}

<!--index:COLOUR-->

Purpose
:   Insert a color from a small selection window.

Type
:   Level B macro • `xmacros/colour.crexx`

Default PF
:   Unassigned

Format
:   `COLOUR`

**Example**

    colour

The initial choice is Green. Accept it with Enter to insert green. Try again and move to Blue or Red, or press Esc to cancel.

**Remarks**

The Level B example uses WINDOW, WINLINE and WINWAIT. Each row sets a result and KEYIN inserts it. Chapter 7 shows how to write a similar menu.

![Green is the initial choice. Enter inserts the selected color.](images/colour.png)

**See also**  [CHOOSER](#cmd-chooser), [KEYIN](#cmd-keyin), [MACRO](#cmd-macro)

## COLUMNS {#cmd-columns}

<!--index:COLUMNS-->
<!--index:COLS-->

Purpose
:   Read column positions across the screen without changing the document.

Type
:   Internal command

Default PF
:   Unassigned

Also called
:   COLS

Format
:   `COLUMNS [ON, MIDDLE or OFF]`

**Example**

    COLUMNS ON
    COLS MIDDLE
    COLS OFF

Try the top ruler, then the middle one. Arrow keys skip the ruler as you move between lines. OFF removes it.

**Remarks**

A plus marks columns 5, 15, 25 and so on. Each number ends at the column it names. The ruler scrolls horizontally and counts bytes in HEX. Each file has its own setting.

Plain COLS toggles the ruler. TOP and MID also work. Try `KEY F13 = COLS MID` for Shift-F1.

![The middle ruler between lines 4 and 5.](images/columns.png)

**See also**  [CURSOR](#cmd-cursor), [HEX](#cmd-hex), [MARK](#cmd-mark), [TAB](#cmd-tab)

## COPY {#cmd-copy}

<!--index:COPY-->

Purpose
:   Put the marked text or current line on the editor clipboard.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Ctrl-C

Format
:   `COPY`

**Example**

    COPY
    BOTTOM
    PASTE

With no mark, copy the first line of a list. Go to the last line and paste. The copy appears immediately above the last line. The first line remains where it was.

**Remarks**

For a direct copy below a destination line, use MARK COPY instead. In a filtered view mark the desired range before copying. Hidden groups are skipped.

**See also**  [CUT](#cmd-cut), [PASTE](#cmd-paste), [MARK](#cmd-mark)

## COPYDOWN {#cmd-copydown}

<!--index:COPYDOWN-->

Purpose
:   Repeat the top row of a rectangular mark down its columns.

Type
:   Classic Rexx macro • `xmacros/copydown.x`

Default PF
:   Unassigned

Format
:   `COPYDOWN`

**Example**

    copydown

In a table, mark a rectangle whose first row reads PAID. Use Alt-B at opposite corners. Run the macro to repeat those four characters in the lower rows.

**Remarks**

The other cells in the marked columns are overwritten. Check the rectangle first. For a pattern that includes more than one row try FILLBLCK.

![The first four columns now read PAID on all five marked rows.](images/copydown.png)

**See also**  [MARK](#cmd-mark), [FILLBLCK](#cmd-fillblck), [UNDO](#cmd-undo)

## CURSOR {#cmd-cursor}

<!--index:CURSOR-->

Purpose
:   Move the insertion point using a command or a key definition.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Arrow keys, Home and End

Format
:   `CURSOR direction`

**Example**

    CURSOR COL1
    CURSOR RIGHT
    CURSOR +1 0

The first command takes you to column one, the second moves one character right, and the third goes to column one of the next line.

**Remarks**

Choose UP, DOWN, LEFT, RIGHT, COL1, EOL or NEXTLINE. The last choice acts like Enter and can add a line at the end. The special form `+1 0` stops at the last line.

**See also**  [GOTO](#cmd-goto), [ENTER](#cmd-enter), [TOP](#cmd-top)

## CUT {#cmd-cut}

<!--index:CUT-->

Purpose
:   Transfer text to the editor clipboard and remove it from the document.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Ctrl-X

Format
:   `CUT`

**Example**

    CUT
    TOP
    PASTE

On a three-line list move to line 3 and cut it. Go to the top and paste. The former third line is now the first.

**Remarks**

With no mark, CUT takes the current line. Copying or cutting again replaces the clipboard contents. For a rectangle that should retain its columns at the destination, use MARK MOVE.

**See also**  [COPY](#cmd-copy), [PASTE](#cmd-paste), [MARK](#cmd-mark)

## DATE {#cmd-date}

<!--index:DATE-->

Purpose
:   Insert the current date in a chosen form.

Type
:   Classic Rexx macro • `xmacros/date.x`

Default PF
:   Unassigned

Format
:   `DATE [format]`

**Example**

    date iso
    date short
    date full

Try these separately. ISO places year, month and day in that order with hyphens. SHORT gives a numeric month, day and year separated by slashes. FULL adds the weekday to the long form.

**Remarks**

With no argument the macro uses the Classic Rexx date form. It also accepts single-letter date codes. Use SYNONYM stamp = MACRO date to make stamp iso available.

**See also**  [TODAY](#cmd-today), [SYNONYM](#cmd-synonym), [KEYIN](#cmd-keyin)

## DELCHAR {#cmd-delchar}

<!--index:DELCHAR-->

Purpose
:   Erase the character at the cursor.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Delete

Format
:   `DELCHAR`

**Example**

    DELCHAR

Type the word cardds and put the cursor on the first d. Delete removes one d and closes the gap. Undo restores the original spelling.

**Remarks**

At the end of a line the next character can be a line break. The Delete key operates on a character. The command DELETE can remove a whole line or a mark.

**See also**  [BACKSPACE](#cmd-backspace), [DELETE](#cmd-delete), [JOIN](#cmd-join)

## DELETE {#cmd-delete}

<!--index:DELETE-->
<!--index:DEL-->

Purpose
:   Erase the current line, marked text or one side of a line filter.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Ctrl-D for the current line or mark

Also called
:   DEL for filtered deletion

Format
:   `DELETE   DEL ALL X   DEL ALL NX`

**Example**

    ALL /ready/
    DEL ALL X

Try this in a copy. Inspect the selection after the first command. If the ready jobs are the only lines you want to keep, the second command removes the hidden lines.

**Remarks**

DEL ALL NX does the reverse and erases the visible lines. Either form requires a filter and ends it. If everything is hidden, DEL ALL X empties the document. Use RESET before deletion to cancel or UNDO afterward. In ordinary editing use the full word DELETE for the line or mark.

**See also**  [ALL](#cmd-all), [EXCLUDE](#cmd-exclude), [RESET](#cmd-reset), [UNDO](#cmd-undo)

## EDIT {#cmd-edit}

<!--index:EDIT-->
<!--index:E-->
<!--index:OPEN-->

Purpose
:   Open a file or browse a directory.

Type
:   Internal command

Default PF
:   PF6 (opens a prompt)

Also called
:   E, OPEN

Format
:   `EDIT [path]`

**Example**

    E orders.txt
    E .

The first command opens the orders file. The second displays the starting directory in FILELIST. Choose a row with the arrows and press Enter to open it. Backspace goes up one level.

**Remarks**

Relative names start at the launch directory. A name can contain spaces. F6 prepares the command for you. Closing a file opened from FILELIST brings you back to its entry. Esc leaves the list.

![FILELIST shows the working directory. Enter opens the selected row.](images/edit.png)

**See also**  [NEW](#cmd-new), [OPENFILE](#cmd-openfile), [NEXT](#cmd-next), [QUIT](#cmd-quit)

## ENTER {#cmd-enter}

<!--index:ENTER-->

Purpose
:   Move to the beginning of the following line.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Enter in the text area

Format
:   `ENTER`

**Example**

    ENTER

Put the cursor halfway through the first line and press Enter. The remainder of the line stays in place. Repeat on the last row to create a line at the end.

**Remarks**

Inside the command field the same key executes the command. Use INPUT to add a line between existing lines or SPLIT to carry text down.

**See also**  [INPUT](#cmd-input), [SPLIT](#cmd-split), [CURSOR](#cmd-cursor)

## ERASEEOL {#cmd-eraseeol}

<!--index:ERASEEOL-->

Purpose
:   Remove text from the cursor through the end of the current line.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `ERASEEOL`

**Example**

    ERASEEOL

In a line reading Adams   cancelled, place the cursor on the c. The name and the spaces before the c remain. The next line stays separate.

**Remarks**

To remove the spaces too, begin at the first space. Try KEY F13 = ERASEEOL to use Shift-F1 for this operation. The EOS2 profile assigns Ctrl-Delete.

**See also**  [DELCHAR](#cmd-delchar), [DELETE](#cmd-delete), [UNDO](#cmd-undo)

## EXCLUDE {#cmd-exclude}

<!--index:EXCLUDE-->
<!--index:X-->

Purpose
:   Set lines aside while keeping the rest in view.

Type
:   Internal command

Default PF
:   Unassigned

Also called
:   X

Format
:   `EXCLUDE [range]   X 'text' ALL`

**Example**

    X ALL
    X 3
    X LINE 7
    X 'sample' ALL

Try these independently. Hide every line, three lines starting here, physical line 7, or all lines containing sample. A shadow gives the size of each hidden group.

**Remarks**

X alone hides the row under the cursor or reveals a shadow. X * works through the end. X AREA stops before the next less-indented line. Saving includes excluded lines.

![X LINE 7 replaces the last order with a one-line shadow.](images/exclude.png)

**See also**  [ALL](#cmd-all), [SHOW](#cmd-show), [RESET](#cmd-reset), [DELETE](#cmd-delete)

## FILE {#cmd-file}

<!--index:FILE-->

Purpose
:   Write the current document and close it on success.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `FILE [path]`

**Example**

    FILE finished.txt

In an unnamed practice document use an unused filename. You return to another open file, to FILELIST or to the terminal. With a named file enter FILE alone to write under its current name.

**Remarks**

If the write fails, the document stays open. Check the message before trying another name. Use the complete word FILE. A single F repeats a search.

**See also**  [SAVE](#cmd-save), [QUIT](#cmd-quit), [FIND](#cmd-find)

## FILLBLCK {#cmd-fillblck}

<!--index:FILLBLCK-->

Purpose
:   Repeat a pattern over a rectangular block.

Type
:   Classic Rexx macro • `xmacros/fillblck.x`

Default PF
:   Unassigned

Format
:   `FILLBLCK`

**Example**

    fillblck

Put AB at the left of the first row. Mark a rectangle six columns wide and three rows deep starting on A. After setting the opposite corner, move back to B and run the macro. Each row should read ABABAB.

**Remarks**

The cursor identifies the bottom right corner of the pattern. The mark identifies the area to cover. Check both positions before you overwrite existing text.

![The mark covers six columns. The letters AB supply the pattern.](images/fillblck.png)

**See also**  [MARK](#cmd-mark), [COPYDOWN](#cmd-copydown), [BOXES](#cmd-boxes)

## FIND {#cmd-find}

<!--index:FIND-->
<!--index:F-->

Purpose
:   Find an occurrence or reveal matching records.

Type
:   Internal command

Default PF
:   Unassigned

Also called
:   F

Format
:   `FIND text   F 'text' ALL   F`

**Example**

    F cover
    F

The first command finds cover without regard to case. The second looks for the next occurrence. Watch the cursor move to the end of the match.

**Remarks**

Use F 'cover' ALL to show matching lines. In a selection this adds matches to the visible set. A quoted find without ALL can reveal a single match. The first and last quotes delimit the text, as in F 'O'Brien' ALL.

**See also**  [LOCATE](#cmd-locate), [REPFIND](#cmd-repfind), [ALL](#cmd-all), [CHANGE](#cmd-change)

## FORWARD {#cmd-forward}

<!--index:FORWARD-->

Purpose
:   Advance both the view and the cursor by a screenful.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `FORWARD`

**Example**

    FORWARD
    BACKWARD

Try the pair in the middle of a long file. Observe how the cursor keeps its approximate position on the screen as the surrounding lines change.

**Remarks**

A shorter destination line limits the column. At the end of the file the last row is the limit. F8 uses PAGEDOWN, which can first move the current row to the top of the display.

**See also**  [BACKWARD](#cmd-backward), [PAGEDOWN](#cmd-pagedown), [BOTTOM](#cmd-bottom)

## GOTO {#cmd-goto}

<!--index:GOTO-->
<!--index:G-->
<!--index:LINE-->

Purpose
:   Place the cursor at the beginning of a numbered line.

Type
:   Internal command

Default PF
:   Unassigned

Also called
:   G, LINE

Format
:   `GOTO number`

**Example**

    G 3
    LINE 3
    3

All three forms reach the third line. The first line is numbered 1. Use a bare number when you have a line number from a compiler listing.

**Remarks**

An out-of-range number leaves you where you were. Enter `RESET` first if you are looking at a filtered selection and want the original line numbers.

**See also**  [TOP](#cmd-top), [BOTTOM](#cmd-bottom), [CURSOR](#cmd-cursor)

## HELP {#cmd-help}

<!--index:HELP-->

Purpose
:   Consult the built-in guide without losing your editing position.

Type
:   Internal command

Default PF
:   PF1

Format
:   `HELP [page]`

**Example**

    HELP 4

The fourth topic describes marks. Turn pages with PgUp and PgDn. Press Home to see the contents and Esc to return to the file.

**Remarks**

Pages 1 through 5 cover first steps, keys, files, marks and searches with macros. Use the arrows in a narrow terminal. At the shell, nx2 --help prints all five topics.

![HELP 4 in a narrow window. Use Down to read the remaining keys.](images/help.png)

**See also**  [KEYS](#cmd-keys), [MARK](#cmd-mark), [MACRO](#cmd-macro)

## HEX {#cmd-hex}

<!--index:HEX-->

Purpose
:   Display and edit the two hexadecimal digits of each byte.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `HEX [ON or OFF]`

**Example**

    HEX ON

![HEX ON with the cursor on the high digit of the first byte](hex.png)

The numbers at the left identify the original text lines. Read down the first byte column on line 1. The highlighted 4 and the 1 below it give hexadecimal 41 for A. Type 6 there to change A to a. Press F9 to undo. In Café the last two columns, C3 and A9, represent é.

**Remarks**

Plain HEX toggles the display. Use RESET before entering from a filter. HEX OFF returns to text. Digit rows are never saved. Changes must preserve valid UTF-8 and cannot introduce a zero byte or line break.

**See also**  [RESET](#cmd-reset), [UNDO](#cmd-undo), [SAVE](#cmd-save)

## INPUT {#cmd-input}

<!--index:INPUT-->

Purpose
:   Insert a new line below the current line.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Ctrl-J for a blank line

Format
:   `INPUT [text]`

**Example**

    INPUT Awaiting confirmation

Place the cursor anywhere on the Adams order. The new note goes on a separate line below that order. The cursor moves to the start of the inserted line.

**Remarks**

Omit the text to leave a blank line. Ctrl-J inserts a blank line directly. KEYIN inserts within the current line.

**See also**  [ENTER](#cmd-enter), [KEYIN](#cmd-keyin), [TS](#cmd-ts)

## INSMODE {#cmd-insmode}

<!--index:INSMODE-->

Purpose
:   Switch between insert and overwrite while editing text.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Insert

Format
:   `INSMODE`

**Example**

    INSMODE

In insert mode, put the cursor on the B in ABC and type X. You get AXBC. Undo, switch modes and try again. Overwrite produces AXC.

**Remarks**

Check the mode indicator before continuing. Use INSMODE again to switch back. To choose a startup mode put INSERT = ON or INSERT = OFF in the profile.

![OVR at the upper right indicates that typing will replace text.](images/insmode.png)

**See also**  [SET](#cmd-set), [PROFILE](#cmd-profile), [KEYIN](#cmd-keyin)

## JOIN {#cmd-join}

<!--index:JOIN-->

Purpose
:   Attach the next line to the current one.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `JOIN`

**Example**

    JOIN

Put blue and paper on successive lines. Issue JOIN from the beginning of blue to obtain blue paper. Undo and repeat at the end of blue to obtain bluepaper.

**Remarks**

When the cursor is inside the upper line, JOIN supplies one separating space. At its end JOIN removes only the break. Existing spaces in either line remain.

**See also**  [SPLIT](#cmd-split), [SPLITJOIN](#cmd-splitjoin), [SPLITJ](#cmd-splitj)

## KEY {#cmd-key}

<!--index:KEY-->

Purpose
:   Inspect or change the action assigned to one key.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `KEY key [= command]`

**Example**

    KEY F6
    KEY F13 = RETRIEVE
    KEY F13

The first request shows the current F6 assignment. The next two assign and check Shift-F1. Press Shift-F1 in the document to recall a command.

**Remarks**

Shift-F1 through Shift-F12 correspond to F13 through F24. The terminal must send distinct key sequences. Enter KEY F13 = NOP to disable an assignment. Store a definition in the profile to keep it.

**See also**  [KEYS](#cmd-keys), [PROFILE](#cmd-profile), [NOP](#cmd-nop), [RETRIEVE](#cmd-retrieve)

## KEYIN {#cmd-keyin}

<!--index:KEYIN-->

Purpose
:   Insert literal text at the cursor and advance past it.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `KEYIN text`

**Example**

    KEYIN RUSH

Place the cursor before the first letter of an order. The four letters appear there. If you need a space after the word, type it at the new cursor position.

**Remarks**

Leading and trailing spaces in command arguments are stripped. KEYIN is useful in key definitions or in an interactive macro that has assembled a string.

**See also**  [INPUT](#cmd-input), [CMDTEXT](#cmd-cmdtext), [MACRO](#cmd-macro)

## KEYS {#cmd-keys}

<!--index:KEYS-->

Purpose
:   Browse the effective key assignments for this file.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `KEYS`

**Example**

    KEYS

Scroll with the arrow keys or PgUp and PgDn. Find F2 and compare its full command with the abbreviation at the foot of the screen. Esc closes the list.

**Remarks**

Check again after switching to another file type. An extension section in your profile can change a key for just that type. KEY F2 checks a single assignment.

![The first page of assignments shows the command behind each key.](images/keys.png)

**See also**  [KEY](#cmd-key), [PFLINE](#cmd-pfline), [PROFILE](#cmd-profile)

## LIVE {#cmd-live}

<!--index:LIVE-->

Purpose
:   Start a line mark that follows the cursor, or clear a mark.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Ctrl-K

Format
:   `LIVE`

**Example**

    LIVE

With no mark, press Ctrl-K at the first line. Move down two lines. Three lines are selected. Move back one to shorten the range. Press Ctrl-K again to clear it.

**Remarks**

A moving selection changes as you move. Use MARK LINE at both ends when you need the selection to stay fixed while you choose another destination.

![The moving mark extends from line 2 through the cursor on line 4.](images/live.png)

**See also**  [MARK](#cmd-mark), [COPY](#cmd-copy), [CUT](#cmd-cut)

## LOCATE {#cmd-locate}

<!--index:LOCATE-->
<!--index:L-->

Purpose
:   Search from the cursor using a delimited string and optional tests.

Type
:   Internal command

Default PF
:   Unassigned

Also called
:   L

Format
:   `LOCATE /text/[options]`

**Example**

    /bill/
    L /Bill/e
    L /bill/s

Try these independently. The first finds bill even in Billing. The second requires the capital B and the lower-case letters shown. The third looks for the word by itself.

**Remarks**

Use `f` for the start of a line, `l` for the end or `es` for a whole word in exact case. With WRAP on, a search can continue from the beginning. Ctrl-F repeats the last search.

**See also**  [FIND](#cmd-find), [REPFIND](#cmd-repfind), [CHANGE](#cmd-change), [SET](#cmd-set)

## LONGEST {#cmd-longest}

<!--index:LONGEST-->

Purpose
:   Find the first line with the greatest byte length.

Type
:   Classic Rexx macro • `xmacros/longest.x`

Default PF
:   Unassigned

Format
:   `LONGEST`

**Example**

    longest

Make three lines containing red, yellow and violet. Run the macro. Yellow is the first of the two six-byte lines, so it wins the tie.

**Remarks**

The count is in bytes. Accented characters can occupy several bytes and tabs can span several display columns. Use HEX when the reported length surprises you.

![Line 3 is the longest. The message reports its length in bytes.](images/longest.png)

**See also**  [HEX](#cmd-hex), [GOTO](#cmd-goto), [TOTLINES](#cmd-totlines)

## LOWER {#cmd-lower}

<!--index:LOWER-->

Purpose
:   Change the mark or current line to lower case.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `LOWER`

**Example**

    LOWER

Type a heading in capitals. With no mark, give the command anywhere in that heading. Next undo and mark only the middle word as a block before repeating.

**Remarks**

For a command that should refuse to act when no text is marked, use MARK LOWER. The case conversion changes the document, so save if you want to retain it.

**See also**  [UPPER](#cmd-upper), [MARK](#cmd-mark), [UNDO](#cmd-undo)

## M2F {#cmd-m2f}

<!--index:M2F-->

Purpose
:   Insert a conversion from metres to feet and inches.

Type
:   Classic Rexx macro • `xmacros/m2f.x`

Default PF
:   Unassigned

Format
:   `M2F metres`

**Example**

    m2f 1.88

Leave room at the cursor. The macro divides 188 centimetres by 2.54 to obtain inches, takes the whole number of feet and rounds the remaining inches. The result represents six feet two inches.

**Remarks**

Supply the measurement as a number in metres. For a measurement in centimetres convert to metres first. Use SAY to check an intermediate calculation without inserting it.

**See also**  [SAY](#cmd-say), [SAYIN](#cmd-sayin), [KEYIN](#cmd-keyin)

## MACRO {#cmd-macro}

<!--index:MACRO-->

Purpose
:   Run a named macro or select a program by path.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `MACRO name [arguments]`

**Example**

    MACRO xupper.x
    MACRO colour.crexx
    MACRO macros/upper.rexx

Try each on practice text from the project directory. The first is Classic Rexx, the second runs an interactive Level B chooser and the third processes the mark or line as a filter.

**Remarks**

A bare name normally goes to a built-in command first. MACRO requests macro handling explicitly. Give a filename and extension to choose one version. Run only trusted programs. Undo cannot reverse operations on other files.

**See also**  [XUPPER](#cmd-xupper), [COLOUR](#cmd-colour), [UPPER](#cmd-upper), [SYNONYM](#cmd-synonym)

## MARK {#cmd-mark}

<!--index:MARK-->
<!--index:MARK BLOCK-->
<!--index:MARK LINE-->
<!--index:MARK COPY-->
<!--index:MARK MOVE-->
<!--index:MARK CLEAR-->
<!--index:MARK DELETE-->
<!--index:MARK UPPER-->
<!--index:MARK LOWER-->

Purpose
:   Identify text and tell the editor what to do with it.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Alt-L, Alt-B, Alt-C, Alt-M, Alt-D and Alt-U

Format
:   `MARK [operation]`

| Command | Default key | Action |
| ---------------- | ------------- | ------------------------------------------- |
| `MARK LINE` | **Alt-L** | Press on the first and last lines. |
| `MARK BLOCK` | **Alt-B** | Press at opposite corners of a rectangle. |
| `MARK COPY` | **Alt-C** | Copy to the destination and keep the original. |
| `MARK MOVE` | **Alt-M** | Transfer the marked text to the destination. |
| `MARK DELETE` | **Alt-D** | Erase the marked text. |
| `MARK CLEAR` | **Alt-U** | Remove the mark and keep the text. |
| `MARK UPPER` | Unassigned | Convert marked letters to capitals. |
| `MARK LOWER` | Unassigned | Convert marked letters to lower case. |

**Example**

    MARK LINE
    MARK COPY

Press Alt-L on the first and last lines, then move to the destination and press Alt-C. Whole lines go below that line. A block begins at the cursor. F11 and F12 can change files.

**Remarks**

In a filtered view issue `MARK LINE` at the first row and move to the last. MARK COPY sends visible lines to the clipboard. MARK DELETE removes visible lines in the range. Both skip shadows.

Plain MARK means MARK LINE. To move the second endpoint while keeping the first, use `MARK LINE EXTEND` or `MARK BLOCK EXTEND`. Ctrl-K toggles a moving line mark. If the terminal intercepts Alt, use the commands or set Option to send an Escape prefix on macOS.

**See also**  [LIVE](#cmd-live), [COPY](#cmd-copy), [CUT](#cmd-cut), [KEYS](#cmd-keys)

## MARKSTAT {#cmd-markstat}

<!--index:MARKSTAT-->

Purpose
:   Calculate a statistic for the numbers in a mark.

Type
:   Classic Rexx macro • `xmacros/markstat.x`

Default PF
:   Unassigned

Format
:   `MARKSTAT operation`

**Example**

    markstat range

Mark the lines containing 2, 4 and 8. Move to an empty line and run the example. The lowest and highest values appear as 2...8. Use a block mark if the rows include other numeric columns.

**Remarks**

Operations include SUM, AVG, MEDIAN, SDEV, RANGE, COUNT, MODE, PRODUCT and ALL. The last choice writes a group of results. Choose a work area with enough room.

**See also**  [MARK](#cmd-mark), [SUM](#cmd-sum), [AVG](#cmd-avg), [MEDIAN](#cmd-median)

## MEDIAN {#cmd-median}

<!--index:MEDIAN-->

Purpose
:   Insert the middle value of an ordered set of marked numbers.

Type
:   Classic Rexx macro • `xmacros/median.x`

Default PF
:   Unassigned

Format
:   `MEDIAN`

**Example**

    median

Mark three lines containing 8, 2 and 4. Move to a blank line and run MEDIAN. The middle value is 4 even though 4 was the last entry in the document.

**Remarks**

The macro delegates to MARKSTAT. With an even number of values it averages the middle pair. Use AVG if you want the mean of all values.

**See also**  [MARKSTAT](#cmd-markstat), [AVG](#cmd-avg), [SUM](#cmd-sum)

## NAME {#cmd-name}

<!--index:NAME-->
<!--index:RENAME-->

Purpose
:   Choose the filename for the next save.

Type
:   Internal command

Default PF
:   PF5 (opens a prompt)

Also called
:   RENAME

Format
:   `NAME [path]`

**Example**

    NAME jobs.txt
    SAVE

The first command changes the name at the top of the screen. The second writes the document. Check the spelling before saving.

**Remarks**

Press F5 to edit the existing name. A name already in use by another open buffer is refused. NAME alone does not move or delete the original disk file.

**See also**  [SAVE](#cmd-save), [FILE](#cmd-file), [EDIT](#cmd-edit)

## NEW {#cmd-new}

<!--index:NEW-->

Purpose
:   Add an empty, unnamed document to the ring.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `NEW`

**Example**

    NEW
    INPUT Review copy

In a fresh buffer the note goes below the initial empty line. Use this file for experiments while keeping the original document open.

**Remarks**

Name the document with NAME or supply a fresh path with SAVE. Use PREV to return to the preceding document. Confirm the name at the top before closing a practice file.

**See also**  [NAME](#cmd-name), [SAVE](#cmd-save), [PREV](#cmd-prev), [QUIT](#cmd-quit)

## NEXT {#cmd-next}

<!--index:NEXT-->
<!--index:N-->

Purpose
:   Visit the following document in the file ring.

Type
:   Internal command

Default PF
:   PF12

Also called
:   N, NEXT_FILE

Format
:   `NEXT`

**Example**

    NEXT

Open three files. Starting at the first, press F12 three times and follow the fraction in the heading. After the third file you return to the first.

**Remarks**

Unsaved edits stay in each buffer. A completed mark can travel between files. Set the mark in the source, press F12, choose a destination and give MARK COPY.

![The fraction 2/2 shows that the second file is now active.](images/next.png)

**See also**  [PREV](#cmd-prev), [EDIT](#cmd-edit), [MARK](#cmd-mark)

## NOBLANKS {#cmd-noblanks}

<!--index:NOBLANKS-->

Purpose
:   Remove empty and spaces-only lines throughout the document.

Type
:   Classic Rexx macro • `xmacros/noblanks.x`

Default PF
:   Unassigned

Format
:   `NOBLANKS`

**Example**

    noblanks

In a copy of a list leave a blank row after each entry. Run the macro and inspect the now continuous list from the top.

**Remarks**

Blank lines can separate paragraphs or sections. Check the result before saving. For a temporary selection of matching records use ALL instead.

**See also**  [ALL](#cmd-all), [XKEEP](#cmd-xkeep), [UNDO](#cmd-undo)

## NOP {#cmd-nop}

<!--index:NOP-->

Purpose
:   Make a key do nothing.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `NOP`

**Example**

    KEY F13 = NOP
    KEY F13

The first instruction assigns a harmless operation to Shift-F1. The second lets you check the result without pressing the key.

**Remarks**

NOP is useful when a familiar key has an unwanted assignment. To restore its former action, assign the command again or reload the profile. Reloading discards other session overrides too.

**See also**  [KEY](#cmd-key), [KEYS](#cmd-keys), [PROFILE](#cmd-profile)

## OPENFILE {#cmd-openfile}

<!--index:OPENFILE-->

Purpose
:   Read a pathname from the current line and open it.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `OPENFILE`

**Example**

    OPENFILE

In a scratch file type orders.txt on a line by itself. Leave the cursor on that line and give the command. This is useful for working down a list of files.

**Remarks**

Leading and trailing space and an enclosing pair of double quotes are removed. A blank line gives a message. The EOS2 profile assigns Alt-1 to this operation.

**See also**  [EDIT](#cmd-edit), [NEXT](#cmd-next), [PREV](#cmd-prev)

## OS {#cmd-os}

<!--index:OS-->

Purpose
:   Run a shell command in the terminal and return to the editor.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `OS command` or `!command`

**Example**

    OS git status
    ! rxc program.crexx

**Remarks**

Save first if the command needs your latest changes. The shell starts in the directory where you launched nx2. Each command runs in a fresh shell. Press any key after the exit code appears to resume editing. A zero code usually means success.

**See also**  [SAVE](#cmd-save), [RETRIEVE](#cmd-retrieve)

## PAGEDOWN {#cmd-pagedown}

<!--index:PAGEDOWN-->

Purpose
:   Page toward the end of the file.

Type
:   Internal command

Default PF
:   PF8

Other keys
:   PgDn

Format
:   `PAGEDOWN`

**Example**

    PAGEDOWN

Put the cursor halfway down the display and press F8. Watch the current line move toward the top. Press again to continue through the file.

**Remarks**

When the cursor is below the top row, the first press can retain the current record while changing the view. FORWARD advances by a screenful immediately.

**See also**  [PAGEUP](#cmd-pageup), [FORWARD](#cmd-forward), [BOTTOM](#cmd-bottom)

## PAGEUP {#cmd-pageup}

<!--index:PAGEUP-->

Purpose
:   Page toward the beginning of the file.

Type
:   Internal command

Default PF
:   PF7

Other keys
:   PgUp

Format
:   `PAGEUP`

**Example**

    PAGEUP

In a long file go to the bottom. Press F7 repeatedly and watch the line numbers at the left. PgUp is another way to request the same operation.

**Remarks**

The editor may first place the current row near the foot of the screen. Use BACKWARD to step back by a whole screenful or TOP to return directly to the beginning.

**See also**  [PAGEDOWN](#cmd-pagedown), [BACKWARD](#cmd-backward), [TOP](#cmd-top)

## PASTE {#cmd-paste}

<!--index:PASTE-->

Purpose
:   Insert the editor clipboard above the current line.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Ctrl-V

Format
:   `PASTE`

**Example**

    COPY
    BOTTOM
    PASTE

Copy a heading, visit the last row and paste. The heading appears before that row. Paste once more to insert another copy.

**Remarks**

The editor reports an empty clipboard if you have yet to copy or cut. For a rectangle to begin at a particular column, use MARK BLOCK followed by MARK COPY instead.

**See also**  [COPY](#cmd-copy), [CUT](#cmd-cut), [MARK](#cmd-mark)

## PFLINE {#cmd-pfline}

<!--index:PFLINE-->

Purpose
:   Select the function-key legend at the foot of the screen.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `PFLINE [NORMAL, AUTO, SHIFT, CTRL or ALT]`

**Example**

    PFLINE SHIFT
    PFLINE AUTO
    PFLINE NORMAL

Inspect the shifted row, switch to live assignments, then restore the normal legend. In a narrow window only part of the row will fit.

**Remarks**

A caption in a profile can differ from the actual assignment. PFLINE changes the legend alone. Use KEYS to see what the keys do and KEY to alter them.

![The shifted legend after assigning the two history keys.](images/pfline.png)

**See also**  [KEY](#cmd-key), [KEYS](#cmd-keys), [PROFILE](#cmd-profile)

## PREV {#cmd-prev}

<!--index:PREV-->
<!--index:P-->
<!--index:PREVIOUS-->

Purpose
:   Visit the preceding file in the ring.

Type
:   Internal command

Default PF
:   PF11

Also called
:   P, PREVIOUS, PREVIOUS_FILE

Format
:   `PREV`

**Example**

    PREV

With three documents open, press F11 from the first. The last file comes into view. Press F12 to return to the first.

**Remarks**

Switching documents leaves changes in memory. To close the current one instead, use QUIT. File-specific settings may change when you switch extensions.

**See also**  [NEXT](#cmd-next), [QUIT](#cmd-quit), [KEYS](#cmd-keys)

## PROFILE {#cmd-profile}

<!--index:PROFILE-->
<!--index:XPROFILE-->

Purpose
:   Inspect or replace the active set of editor settings.

Type
:   Internal command

Default PF
:   Unassigned

Also called
:   XPROFILE

Format
:   `PROFILE [path, RELOAD or RESET]`

**Example**

    PROFILE
    PROFILE practice.pro
    PROFILE RELOAD

Check the current profile, load a practice file and reread it after saving an amendment. A failed reload reports the offending line and retains the preceding settings.

**Remarks**

RELOAD discards session overrides. PROFILE RESET restores built-in settings. The usual startup file is `~/.nx2.pro`. Select a different file with `NX2_PROFILE` or the `--profile` option. See Chapter 6.

**See also**  [SET](#cmd-set), [KEY](#cmd-key), [SYNONYM](#cmd-synonym), [PFLINE](#cmd-pfline)

## QUIT {#cmd-quit}

<!--index:QUIT-->
<!--index:Q-->
<!--index:CLOSE-->

Purpose
:   Close the current document, checking for unsaved edits.

Type
:   Internal command

Default PF
:   PF3

Other keys
:   Ctrl-Q

Also called
:   Q, CLOSE

Format
:   `QUIT   Q!`

**Example**

    Q

If a question appears, press N or Esc to go back and inspect your work. W writes and closes the document. Y discards the changes and closes it.

**Remarks**

Q! discards without asking. Check the filename first. Closing the last document normally leaves nx2. A file opened from FILELIST returns you to the directory display.

![The last row asks how to handle unsaved changes.](images/quit.png)

**See also**  [FILE](#cmd-file), [SAVE](#cmd-save), [NEXT](#cmd-next)

## RC {#cmd-rc}

<!--index:RC-->

Purpose
:   Run an editor host command and display its return code.

Type
:   Classic Rexx macro • `xmacros/rc.x`

Default PF
:   Unassigned

Format
:   `RC command`

**Example**

    rc top

Move away from the first line and try the example. The cursor moves to the top and the message area reports the return code. A zero code normally indicates success.

**Remarks**

The command actually runs. Use a harmless movement command for a first experiment. Interactive macros should check rc immediately after each ADDRESS X instruction.

**See also**  [TOP](#cmd-top), [MACRO](#cmd-macro), [SAY](#cmd-say)

## REDO {#cmd-redo}

<!--index:REDO-->

Purpose
:   Reapply the most recent change you undid.

Type
:   Internal command

Default PF
:   PF10

Other keys
:   Ctrl-Y

Format
:   `REDO`

**Example**

    UNDO
    REDO

Type a few words and press F9. If more text disappears than you meant to remove, press F10 to restore the group and correct the individual letters.

**Remarks**

Step forward through recent changes before making another edit. Saving the result is a separate operation.

**See also**  [UNDO](#cmd-undo), [SAVE](#cmd-save)

## REPFIND {#cmd-repfind}

<!--index:REPFIND-->
<!--index:FIND REPEAT-->

Purpose
:   Repeat the last search without retyping the string.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Ctrl-F

Also called
:   F alone, REPEAT_FIND, FIND REPEAT

Format
:   `REPFIND`

**Example**

    L /Bell/es
    REPFIND

Find Bell as an exact whole word. Press Ctrl-F to continue with the same spelling and word tests. The single letter F is another way to repeat.

**Remarks**

Set up the search first. If you reach the same occurrence again, check the WRAP setting. A wrapped search can revisit the beginning of the file.

**See also**  [FIND](#cmd-find), [LOCATE](#cmd-locate), [SET](#cmd-set)

## RESET {#cmd-reset}

<!--index:RESET-->

Purpose
:   End a line filter and resume ordinary editing.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `RESET`

**Example**

    ALL /ready/
    RESET

Compare the line numbers before and after the second command. The hidden groups reappear. You may now type in the document again.

**Remarks**

Edits made in the selection remain. RESET cannot restore deleted lines. Use UNDO for that purpose. SHOW ALL reveals all lines while keeping the filtered display active.

**See also**  [ALL](#cmd-all), [SHOW](#cmd-show), [UNDO](#cmd-undo)

## RETRIEVE {#cmd-retrieve}

<!--index:RETRIEVE-->

Purpose
:   Recall a command for editing without running it.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Up and Down in the command field

Format
:   `RETRIEVE [ + or - ]`

**Example**

    KEY F13 = RETRIEVE
    KEY F14 = RETRIEVE +

Use Shift-F1 repeatedly to look back through earlier commands. Shift-F2 moves forward. Correct the recalled text and press Enter, or press Esc to cancel.

**Remarks**

With no sign the direction is backward. Up and Down on the command line provide the same navigation. Recall itself does not add a history entry.

![An earlier command is back in the command field for editing.](images/retrieve.png)

**See also**  [CMDTEXT](#cmd-cmdtext), [KEY](#cmd-key), [PFLINE](#cmd-pfline)

## SAVE {#cmd-save}

<!--index:SAVE-->
<!--index:S-->

Purpose
:   Write the current file and keep it open.

Type
:   Internal command

Default PF
:   PF4

Other keys
:   Ctrl-S

Also called
:   S

Format
:   `SAVE [path]   SAVE -LF   SAVE -CRLF`

**Example**

    SAVE copy.txt
    SAVE -LF

Choose an unused destination. Check the new name at the top before the second command writes Unix line endings. Use -CRLF for DOS line endings.

**Remarks**

A filtered save includes hidden lines. If the disk copy changed externally or a Save As destination already exists, choose another name and compare versions. F4 saves without closing.

**See also**  [FILE](#cmd-file), [NAME](#cmd-name), [QUIT](#cmd-quit)

## SAY {#cmd-say}

<!--index:SAY-->

Purpose
:   Evaluate a Classic Rexx expression and display the result.

Type
:   Classic Rexx macro • `xmacros/say.x`

Default PF
:   Unassigned

Format
:   `SAY expression`

**Example**

    say 3+4

Read the result, 7, in the message area. The calculation itself does not insert a figure in the document. Use SAYIN to put the answer at the cursor.

**Remarks**

The supplied macro uses INTERPRET. Only evaluate expressions you trust. For a column of figures mark the numbers and use SUM.

**See also**  [SAYIN](#cmd-sayin), [SUM](#cmd-sum), [RC](#cmd-rc)

## SAYIN {#cmd-sayin}

<!--index:SAYIN-->

Purpose
:   Insert the result of a Classic Rexx expression.

Type
:   Classic Rexx macro • `xmacros/sayin.x`

Default PF
:   Unassigned

Format
:   `SAYIN expression`

**Example**

    sayin 4*5

Place the cursor after a heading such as Total followed by a space. Run the example. The two digits 20 appear at the insertion point.

**Remarks**

The expression is evaluated with INTERPRET. Use only trusted input. To inspect the value before inserting it, run SAY first.

**See also**  [SAY](#cmd-say), [KEYIN](#cmd-keyin), [SUM](#cmd-sum)

## SDEV {#cmd-sdev}

<!--index:SDEV-->

Purpose
:   Insert the sample standard deviation of marked numbers.

Type
:   Classic Rexx macro • `xmacros/sdev.x`

Default PF
:   Unassigned

Format
:   `SDEV`

**Example**

    sdev

Put 2, 4 and 6 on separate lines. Mark all three, move to a blank line and give the command. The sample standard deviation is 2.0.

**Remarks**

Use at least two observations. MARKSTAT divides the sum of squared deviations by one less than the number of observations. Use AVG for the mean.

**See also**  [MARKSTAT](#cmd-markstat), [AVG](#cmd-avg), [MEDIAN](#cmd-median)

## SET {#cmd-set}

<!--index:SET-->

Purpose
:   Change a general editor setting for the session.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `SET option = value`

**Example**

    SET TABSIZE = 4
    SET WRAP = OFF

Press Tab in an empty document to insert four spaces. With wrapping off, a search stops when it reaches the end of the file.

**Remarks**

Use `SET PALETTE = SOLARIZED` to follow the desktop appearance. Choose `SET APPEARANCE = LIGHT` or `SET APPEARANCE = DARK` to keep one appearance. Use `SET APPEARANCE = SYSTEM` to resume automatic switching. With a 256-colour terminal description, iTerm2 and ncurses terminals advertising true colour use the same Solarized RGB values as nepm. Other terminals approximate them. Use `SET PALETTE = EPM` to restore the classic palette.

TABSIZE accepts 1 through 32. INSERT, WRAP and SYNTAX accept ON or OFF. Extension-specific settings take precedence. In a profile write the assignment itself, for example TABSIZE = 4.

**See also**  [PROFILE](#cmd-profile), [TAB](#cmd-tab), [INSMODE](#cmd-insmode), [SYNTAX](#cmd-syntax)

## SHOW {#cmd-show}

<!--index:SHOW-->

Purpose
:   Reveal hidden rows while keeping the selection open.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `SHOW [range]`

**Example**

    SHOW 3
    SHOW ALL

Put the cursor on a shadow. The first command reveals a range starting at its first hidden line. The second makes every line visible without leaving the filtered view.

**Remarks**

SHOW alone opens a group. Use SHOW *, SHOW LINE 7 or SHOW AREA for a tail, a particular line or an indentation range. Use RESET to return to typing.

**See also**  [EXCLUDE](#cmd-exclude), [RESET](#cmd-reset), [ALL](#cmd-all)

## SPLIT {#cmd-split}

<!--index:SPLIT-->

Purpose
:   Break the line before the cursor and follow the second part.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `SPLIT`

**Example**

    SPLIT

Place the cursor on the b of blue in dark blue. After the split the cursor is on the lower line. The space after dark remains on the upper line.

**Remarks**

At the end of a line SPLIT inserts a break. F2 normally invokes SPLITJOIN, which joins at that position. Choose SPLIT explicitly when you always want a break.

**See also**  [JOIN](#cmd-join), [SPLITJOIN](#cmd-splitjoin), [SPLITJ](#cmd-splitj), [TS](#cmd-ts)

## SPLITJ {#cmd-splitj}

<!--index:SPLITJ-->

Purpose
:   Divide a line and keep the cursor at the break so you can rejoin it.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `SPLITJ`

**Example**

    KEY F2 = SPLITJ

Place the cursor between the two spaces in `one  two`. Press F2 twice without moving. The original spacing returns, including both spaces.

**Remarks**

This is an optional binding. Restore the standard action with `KEY F2 = SPLITJOIN`. Leave a line filter or hex display before using text flow commands.

**See also**  [SPLITJOIN](#cmd-splitjoin), [JOIN](#cmd-join), [TS](#cmd-ts), [KEY](#cmd-key)

## SPLITJOIN {#cmd-splitjoin}

<!--index:SPLITJOIN-->

Purpose
:   Split inside a line or join at its end.

Type
:   Internal command

Default PF
:   PF2

Format
:   `SPLITJOIN`

**Example**

    SPLITJOIN

Put the cursor on the first letter of the second word and press F2. The cursor goes to the lower line. Move back to the end of the upper line and press F2 to join.

**Remarks**

At a line ending the join supplies no extra space. If you want to reverse a split by pressing the same key again without moving, assign SPLITJ instead.

**See also**  [SPLIT](#cmd-split), [JOIN](#cmd-join), [SPLITJ](#cmd-splitj)

## SUM {#cmd-sum}

<!--index:SUM-->

Purpose
:   Add the numbers in a line or block mark.

Type
:   Classic Rexx macro • `xmacros/sum.x`

Default PF
:   Unassigned

Format
:   `SUM`

**Example**

    sum

Type 2 and 4 on successive lines followed by a blank line. Press Alt-L on each number, move to the blank line and give the command. The result is 6.

**Remarks**

SUM calls MARKSTAT SUM. When an invoice has both quantities and prices, mark just the desired columns. Make sure a previous total lies outside the selection.

![The two marked numbers are the input. The answer will go on line 3.](images/sum.png)

**See also**  [MARK](#cmd-mark), [MARKSTAT](#cmd-markstat), [AVG](#cmd-avg)

## SYNONYM {#cmd-synonym}

<!--index:SYNONYM-->

Purpose
:   Give a command a short name and pass along its arguments.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `SYNONYM name = command`

**Example**

    SYNONYM stamp = MACRO date
    stamp iso

The second instruction runs the date macro with the ISO option. The resulting date appears at the cursor.

**Remarks**

Expansion happens once, before built-in command lookup. Avoid accidentally hiding a familiar name. Save the definition in your profile if you want it next time.

**See also**  [PROFILE](#cmd-profile), [MACRO](#cmd-macro), [DATE](#cmd-date), [KEY](#cmd-key)

## SYNTAX {#cmd-syntax}

<!--index:SYNTAX-->

Purpose
:   Control highlighting for the current file.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `SYNTAX [ON, OFF or RELOAD]`

**Example**

    SYNTAX OFF
    SYNTAX RELOAD

Try these on a program. The first removes syntax colors. The second rereads the syntax settings and enables highlighting.

**Remarks**

The shared nepm.pro and personal ~/.nepm.pro supply language and color settings. PROFILE manages the separate nx2 keyboard and editing preferences. Neither operation changes your program text.

**See also**  [PROFILE](#cmd-profile), [SET](#cmd-set)

## TAB {#cmd-tab}

<!--index:TAB-->

Purpose
:   Insert the configured number of spaces at the cursor.

Type
:   Internal command

Default PF
:   Unassigned

Other keys
:   Tab

Format
:   `TAB`

**Example**

    SET TABSIZE = 4
    TAB

Begin in column one. After the second command the cursor is in column five. Try the same operation in column three and count the spaces.

**Remarks**

TABSIZE specifies a fixed count of spaces. Existing tab characters in a file still display at eight-column stops. Allow for this difference when marking columns.

**See also**  [SET](#cmd-set), [MARK](#cmd-mark), [PROFILE](#cmd-profile)

## TF {#cmd-tf}

<!--index:TF-->

Purpose
:   Reflow text from the current line to the end of a paragraph.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `TF [margin]`

**Example**

    TF40

Try a paragraph of several short lines. Start on its first line to fit the words to column 40. Repeat with TF72 and compare the line breaks.

**Remarks**

The default margin is 80. The operation starts with the entire current line and stops at a blank line. It preserves indentation, uses one space between words and leaves long words intact.

![TF40 leaves the paragraph below the blank line untouched.](images/tf.png)

**See also**  [TS](#cmd-ts), [SPLITJ](#cmd-splitj), [UNDO](#cmd-undo)

## TODAY {#cmd-today}

<!--index:TODAY-->

Purpose
:   Write the date and leave the cursor at the start of it.

Type
:   Classic Rexx macro • `xmacros/today.x`

Default PF
:   Unassigned

Format
:   `TODAY [code]`

**Example**

    today e

Try the example on an empty row to see day, month and two-digit year. Compare with plain TODAY, which uses month, day and two-digit year.

**Remarks**

The macro observes insert mode. Use a blank area in overwrite mode. It accepts the single-letter codes B, D, E, M, N, O, S, U and W. Use DATE ISO for a four-digit year with hyphens.

**See also**  [DATE](#cmd-date), [INSMODE](#cmd-insmode)

## TOP {#cmd-top}

<!--index:TOP-->

Purpose
:   Go to the beginning of the first row.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `TOP`

**Example**

    TOP
    L /Adams/

Use TOP to begin a search at the start of the document, wherever you were working previously.

**Remarks**

In a filtered view the first row may be a shadow. SHOW opens that group. RESET returns you to ordinary editing.

**See also**  [BOTTOM](#cmd-bottom), [GOTO](#cmd-goto), [LOCATE](#cmd-locate)

## TOTLINES {#cmd-totlines}

<!--index:TOTLINES-->

Purpose
:   Count nonblank lines across the open file ring.

Type
:   Classic Rexx macro • `src/terminal/xmacros/totlines.x`

Default PF
:   Unassigned

Format
:   `TOTLINES`

**Example**

    totlines

Start with two documents, one containing two names and the other three. Leave an empty line between names. The message should report five nonblank lines in two files.

**Remarks**

The macro visits the ring once and reports a combined count. Check how many documents are open before using the figure. BOTTOM concerns only the current document.

**See also**  [NEXT](#cmd-next), [PREV](#cmd-prev), [BOTTOM](#cmd-bottom)

## TS {#cmd-ts}

<!--index:TS-->

Purpose
:   Make space for new material at the cursor.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `TS [count]`

**Example**

    TS
    TF

Put the cursor on the space in one two and issue TS. Type new on the blank line. Move back to the first line before issuing TF. The result reads one new two.

**Remarks**

TS2 leaves two lines. TS0 splits without an intervening empty row. Spaces and tabs at the break are trimmed. Use SPLITJ when the original spacing matters.

![TS2 opens lines 2 and 3. The continuation begins on line 4.](images/ts.png)

**See also**  [TF](#cmd-tf), [INPUT](#cmd-input), [SPLITJ](#cmd-splitj)

## UNDERL {#cmd-underl}

<!--index:UNDERL-->

Purpose
:   Underline the current heading with a row of characters.

Type
:   Classic Rexx macro • `xmacros/underl.x`

Default PF
:   Unassigned

Format
:   `UNDERL [level]`

**Example**

    underl 0

Put the cursor on a line containing Orders and run the example. A new line of six equals signs appears below it. The beginning of the underline follows the indentation of the heading.

**Remarks**

Levels 0 through 4 choose equals signs, hyphens, double quotes, single quotes and periods. Omitting the number chooses level 1.

![UNDERL 0 adds one equals sign for each character in Orders.](images/underl.png)

**See also**  [INPUT](#cmd-input), [COPYDOWN](#cmd-copydown)

## UNDO {#cmd-undo}

<!--index:UNDO-->

Purpose
:   Reverse the most recent recorded edit.

Type
:   Internal command

Default PF
:   PF9

Other keys
:   Ctrl-Z

Format
:   `UNDO`

**Example**

    UNDO

Type several letters together, then press F9. They may disappear as a group. If you meant to remove only one, press F10 and use Backspace.

**Remarks**

The editor keeps up to 150 snapshots. Undo affects the document in memory. If you undo a saved change, save again to write the corrected version. External effects of macros cannot be undone here.

**See also**  [REDO](#cmd-redo), [SAVE](#cmd-save)

## UPPER {#cmd-upper}

<!--index:UPPER-->

Purpose
:   Capitalize the marked text or the current line.

Type
:   Internal command

Default PF
:   Unassigned

Format
:   `UPPER`

**Example**

    UPPER

In a line reading blue paper, mark just blue as a block. Run UPPER to get BLUE paper. With no mark the whole line becomes BLUE PAPER.

**Remarks**

The editor handles UPPER internally. XUPPER is a supplied Classic Rexx program that operates on the current line. MARK UPPER requires a mark.

**See also**  [LOWER](#cmd-lower), [MARK](#cmd-mark), [XUPPER](#cmd-xupper)

## XKEEP {#cmd-xkeep}

<!--index:XKEEP-->

Purpose
:   Keep only lines containing the supplied text.

Type
:   Classic Rexx macro • `xmacros/xkeep.x`

Default PF
:   Unassigned

Format
:   `XKEEP text`

**Example**

    xkeep error

Try this in a copy of a log with both warnings and errors. If there are matches the macro deletes the other lines. Review the result before saving.

**Remarks**

When there are no matches this macro resets the selection and leaves the document intact. To review a selection before committing to a deletion, enter ALL /error/ instead.

**See also**  [ALL](#cmd-all), [DELETE](#cmd-delete), [RESET](#cmd-reset), [UNDO](#cmd-undo)

## XUPPER {#cmd-xupper}

<!--index:XUPPER-->

Purpose
:   Change the current line to upper case through Classic Rexx.

Type
:   Classic Rexx macro • `xmacros/xupper.x`

Default PF
:   Unassigned

Format
:   `XUPPER`

**Example**

    xupper

In a practice file put the cursor on the line blue paper. Run XUPPER and read BLUE PAPER. The macro extracts the line, translates the letters and replaces the line.

**Remarks**

For just one word, make a block mark and use the internal UPPER command. To select the supplied Classic program explicitly enter MACRO xupper.x.

**See also**  [UPPER](#cmd-upper), [MARK](#cmd-mark), [MACRO](#cmd-macro)

\finishcommandpages

# Tailoring nx2

## Assigning the keys

<!--index:RETRIEVE-->

Suppose you often make slight changes to a long command. You would like to bring it back with a single keystroke, leaving **F11** and **F12** free for changing files. Enter

    KEY F13 = RETRIEVE
    KEY F14 = RETRIEVE +
    PFLINE SHIFT

Hold down **Shift** and press **F1**. The previous command is ready for editing. Repeat to go further back. **Shift-F2** goes forward. Press **Esc** to leave the command unused.

The shifted keys are numbered by adding 12 to the ordinary number. Thus `F17` and `SHIFT-F5` name the same key. The terminal must send a distinct sequence for the combination.

### Changing the legend

`PFLINE NORMAL` restores the ordinary legend. `PFLINE AUTO` shows live assignments in place of custom captions. Changing the legend alone leaves the assignments as they were.

### Giving a command another name

Enter `SYNONYM caps = mark upper`. Mark a few words and enter `caps`. You have given a familiar operation a shorter name.

Commands given this way are useful for an experiment. To have your assignments ready each time you start, put them in a profile.

## Making a profile

<!--index:PROFILE-->

A profile is an ordinary text file. Begin with `NEW`, type the lines below and save them under an unused name such as `practice.pro`.

    * My usual settings
    INSERT = ON
    WRAP = ON
    TABSIZE = 2
    SYNTAX = ON
    KEY F13 = RETRIEVE
    KEY F14 = RETRIEVE +
    SYNONYM caps = mark upper

    EXTENSION = txt
    TABSIZE = 4
    EXTENSION = *

Enter `PROFILE practice.pro`. Open a file whose name ends in .txt and press **Tab** at the start of an empty line. Count the spaces. You should have four. In a file without a special setting you would have two.

TABSIZE accepts 1 through 32 spaces. Existing tab characters display at eight-column stops. WRAP lets a search continue from the beginning. An asterisk at the start of a line introduces a comment. The last line of the example resumes general settings.

### Selecting a profile

Normally nx2 looks for `~/.nx2.pro`. The environment variable `NX2_PROFILE` selects another file. A startup option such as `--profile practice.pro` takes precedence. Use `--no-profile` for the original settings.

Enter `PROFILE` to see the active path. `PROFILE RELOAD` reads that file again and discards session overrides. `PROFILE RESET` restores the built-in settings.

## Trying the EOS2 keyboard

<!--index:EOS2-->

The supplied profile `eos2.pro` lets you try a different keyboard without rewriting your startup file. From the project directory start a session with two documents.

    ./nx2 --profile eos2.pro orders.txt adams.txt

Before making a change, enter `KEYS`. Check **F2** and **F4** first. With this profile **F2** saves and **F4** saves and closes. **F7** edits the name and **F8** prepares an EDIT command. Use **F10** and **Alt-F10** to go forward and backward through the files.

Enter inserts a line below the current one. **Ctrl-Enter** moves to the start of the next line. If your terminal sends the same signal for both, enter `cursor +1 0` for the second operation. The command `eraseeol` substitutes for **Ctrl-Delete** and `previous_file` for **Alt-F10**.

Use `syntax on` to see highlighting in the current document. Enter `profile reset` to restore the usual assignments before continuing with the keyboard card.

## Trying a macro

<!--index:Uppercase-->

A macro is a program you call from the editor. Try this short experiment in a new file. Type

    blue paper
    white paper

Move to the first line and enter `upper`. Look at the second line before you do anything else.

    BLUE PAPER
    white paper

Now press **F9**. Mark the two lines with `MARK LINE` at each end and enter `upper` once more. Both lines should now be in capitals. With no mark this filter took the current line. With a mark it took the selection.

### Calling a program by name

Use a path relative to the directory from which you started nx2, or supply a full path. For example, from the project directory you can enter

    MACRO macros/upper.rexx

Use only macros you trust. A macro can do work outside the document, and undoing an edit cannot reverse those operations.

### Further reading

The project includes `nx2.pro.example` for more key definitions. The [macro guide](../macros.md) covers programming, including the editor interface available through `ADDRESS X`. The [line commands guide](../line-commands.md) gives further examples of ranges and filters.

# Writing Macros in Rexx

## Your first Rexx command

<!--index:Classic Rexx-->

Suppose you mark an order with the word *RUSH* whenever the customer wants delivery today. You could move to the beginning of each line and type the word. Instead, let's teach nx2 to do the job wherever the cursor happens to be on the line.

Start nx2 in a writable directory. Enter `NEW`, type the following program and enter `SAVE tagorder.x`. Use a fresh name if you already have a file of that name.

    address X
    parse arg tag
    if tag = '' then tag = 'NOTE'
    'extract /curline/'
    if rc <> 0 then exit rc
    'replace' tag curline.1
    exit rc

Enter `NEW` again. Type `Cole    blue covers` and leave the cursor at the end of the line. Enter

    MACRO tagorder.x RUSH

Read the line from the left. It should now say

    RUSH Cole    blue covers

Press **F9**. This time enter `MACRO tagorder.x` without the word RUSH. Which word appears instead? Find the statement in the program that supplied it.

### Keeping the program handy

Leave both files open. **F11** takes you back to the program. Change NOTE to HOLD, press **F4**, then press **F12**. Undo the previous insertion in the order and try the command again. Save the program each time you change it.

## How the command works

<!--index:ADDRESS X-->

The extension `.x` tells nx2 to read the program as Classic Rexx. The first statement, `address X`, directs host commands to the editor. The next two statements obtain the words following the filename and supply a default when you omit them.

### Asking the editor a question

The quoted words in `'extract /curline/'` go to the editor. The reply comes back in a Rexx variable named `curline.1`. The period and number let Rexx keep several related answers under one name. Try these questions in a separate practice macro.

    address X
    'extract /cursor/'
    if rc <> 0 then exit rc
    'msg Row' cursor.1 'column' cursor.2
    exit rc

Save this as `whereami.x`. Return to your order and enter `MACRO whereami.x`. Move the cursor a few places and repeat. Compare the message with the figures at the top of the screen.

### Giving the editor an instruction

Look at the sixth line of `tagorder.x`. Only the word `replace` is quoted. Rexx supplies the values of the other two words, putting a space between them. The editor receives a complete command to replace the current line.

Each host command sets `rc`, the return code. Check it before another command can change it. Zero indicates success. A nonzero return from an interactive macro discards its pending edits. That is why the program stops if it cannot read the line.

## Writing a cREXX Level B macro

<!--index:Level B-->

This time we'll put a greeting exactly where the cursor stands. Save the following program as `greet.crexx` in the same directory.

    options levelb
    main: procedure = .int
      arg argv = .string[]
      name = argv[2]
      if name = "" then name = "world"
      address X "KEYIN Hello," name || "!"
      return rc

In an empty practice file enter `MACRO greet.crexx Ada`. You should see

    Hello, Ada!

Press **F9** and repeat without Ada. The greeting now ends in *world!*. Try a name of two words. Both words travel together.

### Reading the program

The first line selects Level B. The next declares a procedure that returns an integer. The argument list is an array of strings. The first entry, `argv[1]`, holds the source path. The second holds all the argument text.

In the KEYIN statement, the space before `name` separates the greeting from the name. The two vertical strokes join the exclamation point directly to the name. Compare this with the spaces supplied by Rexx in the preceding lesson.

The editor compiles the program when needed and keeps a compiled copy for later use. A first call can take a little longer. Save a change to the source and nx2 compiles it again on the next call.

## Letting the operator choose

<!--index:WINWAIT-->

For orders that occur frequently, a short list saves typing. Save this program as `paper.crexx`. In each WINLINE statement type a backslash and a small n. Keep the whole statement on one line.

    options levelb
    main: procedure = .int
      result = ""
      address X "WINDOW 2 28 2 Paper"
      address X "WINLINE Buff\nSETRESULT buff"
      address X "WINLINE Blue\nSETRESULT blue"
      address X "WINSELECT 1"
      address X "WINWAIT" expose result
      if rc = 17 then return 0
      if rc <> 0 then return rc
      address X "KEYIN" result
      return rc

Enter `MACRO paper.crexx` on an empty line. Use **Down** and **Enter** to select Blue. The word *blue* appears in the file. Try the command again and press **Esc**. The second call should leave the line unchanged.

### Following the choice

WINDOW specifies two visible rows, a width of 28 columns and room for two entries. WINLINE pairs a caption with a command. WINSELECT places the highlight on entry 1.

WINWAIT waits for a decision. The selected command sets the value of `result`. The words `expose result` let the editor supply that value. A return code of 17 means the operator cancelled. We finish quietly before reaching KEYIN.

**Try it yourself.** Add a third WINLINE for White. Change both 2s in WINDOW to 3 and set WINSELECT to 3. Save and run the program again. Which color is highlighted?

## Writing a text filter

<!--index:Text filters-->

If all you need is the text of a mark, nx2 can supply it in one operation. Save this program as `caps.rexx`.

    options levelb
    import rxfnsb
    source = x2c(linein())
    say c2x(translate(source))

Type `blue paper` in a new file. Enter `MACRO caps.rexx` with no mark. The current line becomes `BLUE PAPER`. Undo the change, mark just the word *blue* with MARK BLOCK and repeat. This time you should see `BLUE paper`.

### Why the hexadecimal figures?

A mark can span several lines. Sending the UTF-8 bytes as hexadecimal digits lets the editor pass the whole mark on one input line. LINEIN reads that line and X2C decodes it. TRANSLATE changes the letters to capitals. C2X encodes the answer for SAY.

Print exactly one encoded answer. An extra SAY for a progress report can spoil the replacement. For messages, cursor movement or a choice window, use an interactive `.x` or `.crexx` program with ADDRESS X.

### Calling a macro by a shorter name

For the order exercise, enter `KEY F15 = MACRO tagorder.x RUSH` and try **Shift-F3**. Put the assignment in your profile to keep it. A simple filename here assumes you start in the directory containing the program.

For a command available from other directories, place `tagorder.x` in the editor's `xmacros` directory and enter `tagorder RUSH`. Built-in commands take precedence over a bare macro name. If two versions have the same name, nx2 searches for Classic files before Level B files. Give the full path and extension to choose a particular copy.
