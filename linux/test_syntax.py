"""Check shipped and personal profiles without modifying the user's files."""
import os
from pathlib import Path
from tempfile import TemporaryDirectory
from syntax import Scanner, PALETTES, library

with TemporaryDirectory() as home:
    os.environ["HOME"] = home
    profile = Path(home) / ".nepm.pro"
    scanner = Scanner()
    name = Path("example.rexx")
    source = "😀 say 'hi' /* comment */"
    for palette in PALETTES:
        scanner.reset(name, palette, True)
        spans, mode, _ = scanner.scan(source)
        assert mode == "REXX" and any(span.start == 2 for span in spans)
    profile.write_text("syntax .rexx = OFF\n")
    scanner.reset(name, "EPM", True)
    assert not scanner.scan(source)[0]
    profile.write_text("syntax .rexx = EPM\ncolour comment = 0 14\n")
    scanner.reset(name, "EPM", True)
    spans, mode, _ = scanner.scan(source)
    assert any((span.fg, span.bg) == (0, 14) and source[span.start:].startswith("/*") for span in spans)
    scanner.reset(Path("example.simula"), "EPM", True)
    assert scanner.scan("begin end")[1] == "Simula 67"
    scanner.close()
print("Syntax profile overrides passed")

source = b"no\r\nO'Brien\r\n/a/b\r\nno\r\nWARN"

def lines(request, mask=b"", first=1, last=1):
    return library.line_filter(request.encode(), source, mask, first, last)

assert lines("X ALL") == b"V-----"
assert lines("F 'O'Brien' ALL", b"-----") == b"V-+---"
assert lines('F ALL "warn"', b"-+---") == b"V-+--+"
assert lines("ALL //a/b/") == b"V--+--"
assert lines("ALL #/a/b#") == b"V--+--"
assert lines("ALL /warn/e").startswith(b"E")
assert lines("F 'unclosed ALL").startswith(b"E")
assert lines("F 'O'Brien'") == b"LO'Brien"
assert lines("ALL ~", b"-+--+") == b"V+-++-"
assert lines("RESET", b"-+--+") == b"R"
assert lines("DEL ALL X", b"-+--+") == b"DO'Brien\r\nWARN"
assert lines("DEL ALL NX", b"-+--+") == b"Dno\r\n/a/b\r\nno\r\n"
assert lines("DEL ALL X").startswith(b"E")
assert lines("MARK COPY", b"-+--+", 2, 4) == b"CO'Brien\r\nWARN"
assert lines("MARK DELETE", b"-+--+", 2, 3) == b"Dno\r\n/a/b\r\nno\r\nWARN"
assert lines("EXCLUDE 2", b"", 3) == b"V++--+"
assert lines("SHOW", b"++--+", 3) == b"V+++++"
assert library.line_preview(source, b"-+--+") == (
    b"---- 1 line excluded ----\nO'Brien\n---- 2 lines excluded ----\nWARN")
print("Line filter commands passed")

sample = b"keep old OLD\r\nskip old\r\nkeep old"
def change(request, mask=b"+-+"):
    return library.line_filter(request, sample, mask, 1, 1)

assert change(b"c /old/NEW/*") == b"Tkeep NEW NEW\r\nskip old\r\nkeep NEW"
assert change(b"c /old/NEW/e") == b"Tkeep NEW OLD\r\nskip old\r\nkeep old"
assert change(b'change "old" "old old" all nx') == b"Tkeep old old old old\r\nskip old\r\nkeep old old"
assert change(b"c /old//*e") == b"Tkeep  OLD\r\nskip old\r\nkeep "
assert change(b"c /old/new/*", b"---") == b"ENo matches"
assert change(b"c /skip/show/*") == b"ENo matches"
assert change(b"c /old/new/* x").startswith(b"E")
print("Visible changes passed")

assert lines("hex") == b"VHEX"
assert lines("hex off", b"HEX") == b"R"
assert lines("hex", b"HEX") == b"R"
assert lines("hex on", b"HEX") == b"VHEX"
assert lines("hex nonsense").startswith(b"E")
assert lines("del all x", b"HEX").startswith(b"E")
assert library.line_preview(b"ABC\r\n\r\nxyz", b"HEX") == b"ABC\n444\n123\n\n\n\nxyz\n777\n89A"
assert library.line_preview("é".encode(), b"HEX") == "é\nCA\n39".encode()
assert library.hex_edit(b"AB\r\nCD", 6, 2, ord("f")) == b"TAB\r\nCO"
assert library.hex_edit("é".encode(), 3, 2, ord("8")) == "Tè".encode()
for source, row, col, digit in [(b"abc", 1, 1, "2"), (b"a", 2, 2, "f"),
                                (b"a", 2, 1, "f"), (b"@", 2, 1, "0"),
                                (b"J", 2, 1, "0"), ("é".encode(), 2, 2, "e"),
                                ("😀".encode(), 2, 2, "8"), (b"ABC", 3, 1, "g")]:
    assert library.hex_edit(source, row, col, ord(digit)).startswith(b"E")
print("Hex view and UTF-8 edits passed")

from syntax import paragraph_edit

assert paragraph_edit("TS", "one two", 3) == ("one\n\ntwo", 4)
assert paragraph_edit("TS0", "é🦄    two", 3) == ("é🦄\ntwo", 3)
assert paragraph_edit("TS 2", "  one two\r\n    three", 5) == ("  one\r\n    \r\n\r\n    two\r\n    three", 11)
assert paragraph_edit("TF10", "  one two\n    three four\n  \nnext", 2) == ("  one two\n    three\n    four\n  \nnext", 2)
assert paragraph_edit("tf 7", "a\nb  c\nabcdefghi\nd", 2) == ("a\nb c\nabcdefghi\nd", 2)
assert paragraph_edit("TF", "é\r\n😀 two\r\n\r\n  next", 0) == ("é 😀 two\r\n\r\n  next", 0)
for invalid in ("TF0", "TF -1", "TS 1x", "TF 1"):
    try:
        paragraph_edit(invalid, "  text", 0)
    except ValueError:
        pass
    else:
        raise AssertionError(invalid)
print("Paragraph commands passed")

for text, offset in [("ab  cd", 3), ("  indented", 0), ("one\r\nα😀b\r\n", 7),
                     ("first\rnext", 2), ("abc", 3), ("a\tb", 1)]:
    split, position = paragraph_edit("SPLITJ", text, offset)
    assert position == offset and split != text
    assert paragraph_edit("splitj", split, position) == (text, offset)
assert paragraph_edit("SPLITJ", "one\r\n  two", 3) == ("one  two", 3)
print("SPLITJ round trips passed")
