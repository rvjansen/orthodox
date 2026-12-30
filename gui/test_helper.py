"""Integration checks with real cREXX tools and the shipped macros."""
import json
import os
from pathlib import Path
import shutil
import subprocess

root = Path(__file__).resolve().parents[1]
os.environ.update(NEPMHOME=str(root), NX2_TOOLS=str(Path(shutil.which("rxvm")).parent))


def run(kind, spec, text="a\nb", **extra):
    request = dict(kind=kind, spec=spec, text=text, filename="sample", offset=0, length=0)
    request.update(extra)
    result = subprocess.run([root / ("build/nepm-helper.exe" if os.name == "nt" else "build/nepm-helper")], input=json.dumps(request)+"\n1\n",
                            capture_output=True, encoding="utf-8", timeout=20, check=True)
    reply = json.loads(result.stdout.splitlines()[-1])
    assert "error" not in reply, (reply, result.stderr)
    return reply


assert run("rexx", str(root/"macros/upper.rexx"))["text"] == "A\nb"
linked = run("link", str(root/"macros/lines.e"))
assert "pre" in linked["names"]
assert run("linked", "pre Hello ", module=linked["module"])["text"] == "Hello a\nb"
assert run("e", str(root/"macros/lines.e"))["text"] == "a\na\nb"
assert run("x", "xupper")["text"] == "A\nb"
assert run("x", "longest", "😀\nlongest line")["offset"] == 3
assert run("x", "chooser red green blue", "")["text"] == "green"
menus = run("e", str(root/"macros/tools.e"))["menus"]
assert menus["active"] == "tools"
assert run("x", "resetmenu", menus=menus)["menus"]["active"] == "default"
print("Macro helper passed")

filters = run("link", str(root/"macros/filter.e"))["module"]
source = "skip\r\nO'Brien\r\nmore\r\nO'Brien again\r\n"
for kind, name, args in [("x", "xkeep", {}), ("linked", "keepmatches", {"module": filters})]:
    kept = run(kind, name+" O'Brien", source, **args)
    assert kept["text"] == "O'Brien\r\nO'Brien again\r\n", kept
    assert kept["visibility"] == ""
    unchanged = run(kind, name+" absent", source, **args)
    assert unchanged["text"] == source and unchanged["visibility"] == "", unchanged
shown = run("linked", "showmatches O'Brien", source, module=filters)
assert shown["visibility"] == "-+-+" and shown["text"] == source, shown
removed = run("linked", "drop", source, module="defc drop\n del all nx\n", visibility=shown["visibility"])
assert removed["text"] == "skip\r\nmore\r\n", removed
assert run("linked", "literal", "a /B\na /b", module="defc literal\n all /a /B/e\n")["visibility"] == "+-"
assert run("linked", "rows", "a\nb\nc\nd", module="defc rows\n x all\n .line = 3\n show 1\n")["visibility"] == "--+-"
from tempfile import TemporaryDirectory
with TemporaryDirectory() as directory:
    path = Path(directory) / "visible.x"
    path.write_text("""address X
'x all'
'f "keep" all'
if rc = 0 then 'change /old/new/*'
exit rc
""")
    sample = "keep old OLD\r\nskip old\r\nkeep old"
    for kind, spec, args in [
        ("x", str(path), {}),
        ("linked", "visible", {"module": "defc visible\n all /keep/\n change 'old' 'new' all nx\n"})]:
        result = run(kind, spec, sample, **args)
        assert result["text"] == "keep new new\r\nskip old\r\nkeep new", result
        assert result["visibility"] == "+-+", result
print("X2 and EPM filter macros passed")

with TemporaryDirectory() as directory:
    path = Path(directory) / "hexview.x"
    path.write_text("address X\n'hex on'\nexit rc\n")
    shown = run("x", str(path), "ABC")
    assert shown["visibility"] == "HEX" and shown["text"] == "ABC", shown
    off = run("linked", "hexview", "ABC", module="defc hexview\n hex\n", visibility="HEX")
    assert off["visibility"] == "" and off["text"] == "ABC", off
print("X2 and EPM HEX commands passed")

with TemporaryDirectory() as directory:
    path = Path(directory) / "paragraph.x"
    path.write_text("address X\n'TS0'\n'TF12'\nexit rc\n")
    for kind, spec, args in [
        ("x", str(path), {}),
        ("linked", "paragraph", {"module": "defc paragraph\n ts0\n command 'TF 12'\n"})]:
        result = run(kind, spec, "😀 two\r\nthree\r\n\r\nfour", offset=2, **args)
        assert result["text"] == "😀\r\ntwo three\r\n\r\nfour" and result["offset"] == 4, result
print("Paragraph macros passed")

with TemporaryDirectory() as directory:
    path = Path(directory) / "splitj.x"
    path.write_text("address X\n'SPLITJ'\nexit rc\n")
    original = "😀  two\r\nlast"
    split = run("x", str(path), original, offset=3)
    assert split["text"] == "😀 \r\n two\r\nlast" and split["offset"] == 3, split
    joined = run("linked", "joinhere", split["text"], offset=split["offset"], module="defc joinhere\n splitj\n")
    assert joined["text"] == original and joined["offset"] == 3, joined
print("SPLITJ across X2 and E macros passed")
