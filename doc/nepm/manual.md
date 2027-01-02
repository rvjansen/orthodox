# The NEPM window

NEPM is a graphical editor in the tradition of the OS/2 Enhanced Editor. Each window holds one document. You can point to an item on a menu or give a short command at the foot of the window. In the exercises we'll use both methods.

## Finding your way around

<!--index:Command field-->
<!--index:Toolbar-->

![Editing a command processor in NEPM on macOS](images/nepm-macos.png)

Read down the window. The menu row begins with File and Edit. The toolbar gives quick access to files, the clipboard, search, macros and the other open documents. Pause over a button to read its name. Below the text are the command field and the position and file information.

Press **Escape** while editing. Type `new` and press **Return**. A new document opens. Press **Escape** again, type `q` and press **Escape** a second time. You have returned to your text without closing the window.

Throughout this book *enter* means to press **Escape** in the text, type a command and press **Return**. In the command field, use **Up** and **Down** to recall previous commands. You can edit one before running it.

To run a shell command, enter `OS git status` or `!git status`. NEPM shows output and the exit code in a separate window. Use commands that need no keyboard input. Each command starts in the current file’s directory or, for an untitled file, the application’s working directory. Save first if the command needs your latest changes.

## Choosing the application

<!--index:Platforms-->

On macOS open the NEPM application. In a built source tree you can start a separate instance with `open -n build/nepm.app`. Choose **Help**, then **nepm Commands** for a short reference.

The Linux GTK4 and Windows WinUI 3 editions are prototypes. They share the keyword scanner, E interpreter and X2 commands. In a configured Linux checkout start the editor with `/usr/bin/python3 linux/nepm.py`. On Windows start the built NEPM executable or run `dotnet run --project windows/Nepm.csproj -p:Platform=x64` from the prepared source tree.

![Searching a Classic Rexx macro in the Linux editor](../../docs/screenshots/nepm-gtk.png)

The menu names in this book follow the Mac edition. On the other two systems use the View and Palette controls for appearance. Type `menu` to restore a hidden menu row. External macros on those systems need the optional helper and a matching cREXX installation.

# A first editing session

## Keeping a work log

<!--index:Save-->
<!--index:Open-->

Create a document and type the following lines. Press Return at the end of each line except the last.

    Monday
    ready  front cover
    wait   back cover
    ready  title page
    wait   price list

Enter `s`. When the file dialog appears, choose a working directory and an unused name such as `work log.txt`. Make a note of the directory. All the examples in this chapter can use the same file.

Use the mouse to select *Monday* and enter `upper`. The heading should read MONDAY. Select just *front* on the second line and repeat. Try again with the insertion point in a line and no selection. In that case the whole line is converted. Use Undo to leave just the heading capitalized, then save.

## Finding text and moving by line number

<!--index:Find-->
<!--index:Go to line-->

Enter `g 1` and then `f cover`. Look at the line containing the first match. Recall the find with **Up** in the command field and run it again to reach the next cover. The search ignores case and wraps. After the last occurrence you can come back to the first.

Use `g 4` to return to the title page entry. The number refers to a line in the document. Changing the size of the type will not change this address.

## Opening a second document

<!--index:Windows-->

Enter `new` and type a heading for tomorrow. Leave it open. Use `p` to visit the previous document and `n` to visit the next. Check which window is active before saving, closing or running a macro.

Enter `e` to choose an existing file in a dialog. When you know a name you can give it directly, for example `e work log.txt`. Spaces in the path need no quotes. A relative path begins in the current document's directory. For an untitled document it begins in your home directory.

Close the second document with `q`. If asked about changes, decide whether to save tomorrow's heading. Return to the work log for the next exercise.

# Selecting and changing lines

## Making a temporary list

<!--index:ALL-->
<!--index:Excluded lines-->

Enter `ALL /wait/` in the work log. The two jobs on hold now appear together. A row giving a count of hidden lines is called a *shadow*. The lines are still in the document. Saving the document at this point writes the entire log.

Enter `ALL ~`. You should see the heading and the two ready jobs. The heading is there because it did not contain *wait*. Inverting a selection is useful for detecting exceptions like this. Enter `RESET` and start a fresh selection.

    X ALL
    F 'ready' ALL
    F 'wait' ALL

Run each command separately. The first hides everything. The second brings back the two ready jobs. The third adds the jobs on hold. The heading remains hidden.

Use `X 2` to hide two physical lines from the current position. Use `SHOW` on a shadow to restore its group. `SHOW ALL` reveals every line but keeps the view active. `RESET` leaves the view and lets you type directly again.

## Revising the jobs on hold

<!--index:CHANGE-->

Enter the following commands, examining the screen after each.

    ALL /wait/
    CHANGE 'wait' 'sent' ALL NX
    RESET

NX means visible. The second command changes just the two selected records. They stay in view even after the word *wait* has disappeared. RESET brings the other lines back. It leaves the edits in place.

Use `ALL /sent/es` to require both exact case and a separate word. Add lines with `ALL /ready/+` or remove matches with `ALL /cover/-`. Use `RESET` before the next exercise.

## Extracting a list safely

<!--index:Delete visible lines-->
<!--index:Delete excluded lines-->

To make a separate report, enter `ALL /ready/`. Select the range containing the two jobs with the mouse. Enter `MARK COPY`. The visible lines in the range go to the clipboard. Create a new document and paste. Check that the job between the two ready lines was skipped. Save the report under its own name.

For a permanent deletion, experiment in a copy. Both of these commands require an active filter. Choose just one.

* `DEL ALL X` removes hidden lines and keeps the ones you see.
* `DEL ALL NX` removes visible lines and keeps the hidden ones.

**Review the counts first.** A failed search can leave the previous selection unchanged. If everything is still hidden, deleting excluded lines empties the document. Cancel with `RESET` before deletion. Use Undo if you have already deleted the lines.

# Paragraphs, columns and bytes

## Making room for an insertion

<!--index:SPLITJ-->
<!--index:TS-->
<!--index:TF-->

In a new document type `one two`. Put the insertion point immediately after *one*. Enter `TS` and type `new` on the empty line. Move to the first line and enter `TF`. The three words should now read `one new two`.

TS trims spaces and tabs at the break. Use `TS2` for two empty lines or `TS0` to continue immediately on the next line. To keep every space, enter `SPLITJ` instead. It divides the line at the insertion point and leaves you at the end of the upper part. Repeat without moving to remove just that break.

TF starts with the whole current line and ends at the next blank line or the end of the document. The usual right margin is column 80. Try `TF40` on a long paragraph. The first line keeps its indentation and a long word stays intact. A blank line separates paragraphs, so fill an empty insertion line before reflowing.

\newpage

## COLUMNS

<!--index:COLUMNS-->
<!--index:COLS-->
<!--index:Column ruler-->

**Purpose** Check the position of a field in a fixed-width record. The ruler belongs to the current window. It follows horizontal scrolling and adds no characters to the document.

**Type** Internal command. **Default PF key** Unassigned.

**Format** Use `COLUMNS` or its short form `COLS`. Choose one of the following forms.

    COLUMNS ON
    COLUMNS MIDDLE
    COLUMNS OFF

ON places the ruler above the document. MIDDLE lays it across the center of the window. OFF removes it. TOP and MID also select the two positions. With no argument, `COLS` hides a visible ruler or brings it back at the top.

![The top ruler and the insertion point at column 18](images/columns-top.png)

**Example** Choose a monospaced font and enter `COLS ON`. Find the heading *Stock* in the illustration. The zero in 20 sits over the third letter, so the S begins in column 18. Place the insertion point immediately before the S and check the column in the status line.

The plus signs mark columns 5, 15, 25 and so on. The last digit of each number occupies the column it names. With a proportional font the positions are approximate.

\newpage

## Comparing rows with the middle ruler

<!--index:Middle ruler-->
<!--index:Shift-F1-->

When you are checking a long list, the records at the foot of the window can be some distance from the top scale. Enter `COLS MIDDLE` and scroll the lines you want to compare to either side of the ruler.

![The middle ruler between two groups of orders](images/columns-middle.png)

**Example** Look at the counts for Davis and Evans. Both quantities end at column 41, one place beyond the zero in 40. Follow the same two lines to the right. Their prices end in column 52. This gives you a quick way to spot an extra space in either field.

The middle ruler lies over the text. If it covers the record you need, scroll that record a little higher or lower. You can also enter `COLS TOP` to move the scale out of the text area. There is no need to insert a blank line.

### Assigning a function key

To use Shift-F1 for the middle ruler and Shift-F2 to hide it, enter these commands separately.

    KEY F13 = COLS MID
    KEY F14 = COLS OFF

Press **Shift-F1** and **Shift-F2** in the document to try the assignments. Enter `KEYS` to inspect them. These definitions apply to the current window. A Mac keyboard may also require **Fn** to send the function key.

\newpage

## HEX

<!--index:HEX-->
<!--index:Hexadecimal display-->

**Purpose** Inspect and edit the UTF-8 bytes that make up a line.

**Type** Internal command. **Default PF key** Unassigned.

**Format** Enter `HEX ON` to show the digits, `HEX OFF` to return to ordinary text, or `HEX` to switch between the two views. Leave a line filter with `RESET` first.

**Example** In a new document type the following three lines. Return to the first line and enter `HEX ON`.

    ABC
    Blue paper
    Café

![Each text line is followed by its high and low hexadecimal digits](images/hex.png)

Read down the first column. The 4 and the 1 beneath A give hexadecimal 41. Move to that first 4 and type `6`. The two digits now read 61 and the capital A becomes a lower-case a. Use Undo to restore the capital.

**Reading a multibyte letter** Count the letters in *Café*, then the digits in either row below it. The four letters take five bytes. Read the last two columns downward to get C3 and A9, the two bytes for é.

NEPM rejects edits that would introduce a zero byte, a line break or invalid UTF-8. Use the ordinary text view to insert or delete characters. The digit rows are display aids and never appear in the saved file.

# Setting up the display

## Type and appearance

<!--index:Fonts-->
<!--index:Appearance-->

On macOS choose **View**, then **Font**. Choose a monospaced face when columns must line up. Choose a proportional face to read prose. **Reset Font** restores the 15 point system monospaced face. The choice applies to the open documents and survives a restart.

Under **View**, choose **Appearance** to follow the system or to select Light or Dark. **Toggle Syntax Colours** independently controls whether the editor distinguishes tokens. To use the Mac menu bar alone, uncheck **Show Menu Row**. Use the same item to restore it.

## Palettes and language rules

<!--index:Syntax palette-->
<!--index:nepm.pro-->

Choose **Syntax Palette** and try EPM, one of the four LPEX palettes, or Solarized. Change the appearance from Light to Dark and examine a comment and a quoted string. Solarized changes its background from cream to deep blue. Choosing a palette changes the colors used to display the tokens. The syntax profile determines how the tokens are recognized.

NEPM reads the supplied `nepm.pro` first and your personal `~/.nepm.pro` second. On Windows check HOME or USERPROFILE. Untitled buffers default to Rexx. The supplied profile sends .crexx files to the local syntax service and uses EPM keyword tables for other languages.

To try a personal comment color, add the following line to your personal profile, save it and enter `syntax reload` in the source document.

    colour comment = 10

For a system with the optional DSLSH parser installed, try `syntax .rexx = DSLSH`. To select the keyword table again use `syntax .rexx = EPM`. The commands `syntax off` and `syntax on` affect the current document. Save permanent settings in the profile. A double slash introduces a comment.

# Writing commands and macros

## Linking E commands

<!--index:E commands-->
<!--index:Link-->

An E source file can define several commands. Choose **Macro**, then **Link E Commands** and select the supplied `macros/lines.e`. On Linux or Windows use **Link E**. Put the insertion point in a practice line and enter `duplicate`. Enter `pre //` on the copy. The two slashes come from the argument you supplied.

To make your own command, save this example as `notes.e` and link it.

    defc note, nt =
       getline text
       replaceline 'NOTE ' || text
       return

Type `Check address` on a line and enter `nt`. The editor reads the line into the variable text and replaces it with `NOTE Check address`. Both names following defc invoke the same command.

Link again after changing the source. Linked names take precedence over built-in commands and remain available across windows until quit. Running an E file directly invokes its first command without arguments. Linking discovers names. An unsupported statement can therefore be reported when you first use a command. Pending changes are discarded on such an error.

## Classic Rexx and cREXX

<!--index:ADDRESS X-->
<!--index:Macros-->

Use only trusted programs. An external macro runs with your account's permissions. Undo cannot reverse operations on other files. For these exercises save the programs beside a saved practice document.

Save the following as `tag.x`. With the insertion point on a practice line, enter `macro ./tag.x RUSH`.

    address X
    parse arg tag
    if tag = '' then tag = 'NOTE'
    'extract /curline/'
    if rc <> 0 then exit rc
    'replace' tag curline.1
    exit rc

The editor supplies the line in curline.1. The blank between the two variables in the REPLACE statement inserts a space. Test the default by omitting RUSH. Each command changes rc, so check the return code before the next call.

For an interactive Level B program save the next example as `greet.crexx`. Enter `macro ./greet.crexx Ada` at an empty insertion point.

    options levelb
    main: procedure = .int
      arg argv = .string[]
      name = argv[2]
      if name = "" then name = "world"
      address X "KEYIN Hello," name || "!"
      return rc

The first array entry is the program path. The second holds the argument text. KEYIN inserts `Hello, Ada!` at the cursor. A zero return commits the edit. The first call may take longer while the program compiles. Use a full path without spaces when passing arguments if the editor cannot locate your file.

## Filtering selected text

<!--index:Text filters-->

A .rexx text filter receives the selection, or the current line if nothing is selected. Save the following as `caps.rexx` beside the document. Select a few words and enter `macro ./caps.rexx`.

    options levelb
    import rxfnsb
    source = x2c(linein())
    say c2x(translate(source))

The editor sends one hexadecimal line representing the UTF-8 text. X2C decodes it. TRANSLATE converts letters to capitals. C2X encodes the replacement. Print only that answer. Use an interactive macro for editor commands or messages.

## Adding a menu

<!--index:Menus-->

Choose **Run Macro** from the Macro menu and open `macros/tools.e`. Look between Window and Help. Open Tools and try **Insert ISO Date** in a scratch document. Use **Longest Line** to move to the first longest line.

![The Tools menu installed by an E program](images/nepm-tools.png)

If you linked the file instead, enter `toolsmenu` to activate it. To make a menu of your own, link this example and enter `mymenu`.

    defc mymenu
       buildsubmenu 'mine', 10, 'Tools', '', 0, 0
       buildmenuitem 'mine', 10, 1001, 'Date', 'date iso', 0, 0
       showmenu 'mine'

The first argument names the set of additions. The menu belongs to the application, while its command acts on the active document. Use `resetmenu` to return to the usual menus. For another example enter `datemenu` to add two entries to Edit from a Classic Rexx program.
