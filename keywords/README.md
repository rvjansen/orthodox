# EPM syntax colouring

The [shared profile](../nepm.pro) selects DSLSH for .crexx by default.
These tables supply the fallback for that extension and the default
highlighting for other languages. To add a language with extension
`.demo`, save the following as `keywords/EPMKWDS.DEMO`, open a .demo file,
and enter `syntax reload` after changing the definition.

```text
@ Example definition
@DELIM
/* 14 0 */
-- -1 10
" -1 2 " \
@SPECIAL
=> -1 13
@CHARSET
abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_
@INSENSITIVE
begin -1 12
end -1 12
@KEYWORDS
Print -1 11
```

For example, `BEGIN Print "hello" -- note` colours the first word regardless
of case. Only the exact spelling `Print` matches the second keyword. The
comment extends to the end of the line.

## Which file is active?

The first match wins. In each location the editor tries the uppercase file
extension first, then its alias. A table replaces the whole lower-priority
definition. Copy a table into a higher-priority directory to customise it.

1. `~/.nepm/keywords/` for personal settings
2. The project's `keywords/` directory
3. Directories in `EPMPATH`, separated by colons, if set in the editor process
4. The local, Git-ignored `orig/` directory
5. [defaults/](defaults/) for minimal REXX, E and C support without OS/2 files

Untitled buffers use CMD. REXX, REX, RX, X, ERX and CREXX map to CMD.
H, CPP, HPP and CC map to C. Other aliases include JAVA → JAV, HTML → HTM,
Makefile, GNUmakefile and MK → MAK, ADB and ADS → ADA, F95 → F90 and PM → PL.
Extensions such as E, IPF, SCR, RC and TEX match directly. Unrecognised
extensions use plain text.

The original CMD table gets [cREXX additions](defaults/crexx.extra) for
double-dash comments, extra keywords and integers. If you override CMD,
include those rows in your own table to keep them. The original files stay
unchanged. The editors cache definitions per document. Press Esc and use
`syntax reload` to reread them. `syntax` alone toggles highlighting.

## Format

The first character in the file introduces sections and comment lines.
The examples use @. Put section names at the start of the line. Use a
space after the marker for a comment. Separate fields with spaces or tabs.

- `DELIM` rows use `start background foreground [end [escape [column]]]`.
  An omitted end colours the rest of the line. Use the marker as a
  placeholder, for example `; 14 0 @ @ 1` for column-one comments.
  `DELIMI` ignores case. Paired delimiters close on the same line except
  for `/* ... */`, which also works across lines. Comments do not nest.
- `CHARSET` lists ASCII characters allowed in words. The default is letters,
  digits and underscore.
- `KEYWORDS` and `INSENSITIVE` use `word background foreground` with exact
  or case-insensitive spelling. Case folding is ASCII.
- `SPECIAL` and `SPECIALI` colour literal sequences, including punctuation.
- `BREAK` and `END` (also `BREAKCHAR` and `ENDCHAR`) start and finish a
  word at a specified character. Optional colour fields style that character.
- `NUMBERS` is a nepm extension. Use `integer -1 11` to colour digit-only words.

The actual EPM tables put the background first. Use -1 to inherit the
editor default. Indices 0–7 are black, blue, green, cyan, red, magenta,
brown and light grey. Indices 8–15 are dark grey, bright blue, bright
green, bright cyan, bright red, bright magenta, yellow and white.
Both editors adjust some foreground shades for contrast when the background
is inherited. Terminal output also depends on the available colour pairs.

Use UTF-8 for new definitions. The parser recognises the original single-byte
section markers, including those in the Perl and TeX tables. It does not
transcode legacy non-ASCII keyword text. Both editors rescan after text
changes, so large files may highlight more slowly.
