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
