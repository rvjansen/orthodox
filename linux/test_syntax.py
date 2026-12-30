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
