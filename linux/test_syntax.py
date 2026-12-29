"""Check shipped and personal profiles without modifying the user's files."""
import os
from pathlib import Path
from tempfile import TemporaryDirectory
from syntax import Scanner, PALETTES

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
