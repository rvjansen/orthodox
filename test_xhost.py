"""Integration tests for bundled X2 macros after building xhost.rxbin."""
import datetime
import json
from pathlib import Path
import shutil
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parent


class MacroTests(unittest.TestCase):
    def macro(self, spec, text, row=0, col=0, mark=None):
        state = dict(spec=spec, text=text, filename="test", row=row, col=col, mark=mark)
        result = subprocess.run(
            [sys.executable, ROOT/"xhost.py", ROOT, Path(shutil.which("rxvm")).parent,
             ROOT/"build/xhost.rxbin"],
            input=json.dumps(state), capture_output=True, text=True, timeout=15)
        self.assertEqual(result.returncode, 0, result.stderr)
        return json.loads(result.stdout)

    def test_longest(self):
        result = self.macro("longest", "a\nlong\nties\nb")
        self.assertEqual(result["row"], 1)
        self.assertEqual(result["message"], "Longest line is 4 bytes long")

    def test_noblanks(self):
        for source, expected in [("\r\na\r\n  \r\nb\r\n", "a\r\nb\r\n"),
                                 ("\n\n", ""), ("a\n\nb", "a\nb")]:
            self.assertEqual(self.macro("noblanks", source)["text"], expected)

    def test_copydown(self):
        result = self.macro("copydown", "a b\nx123\ny", 1, 2, [0, 2, 1, 2])
        self.assertEqual(result["text"], "a b\nx b3\ny b")
        self.assertEqual((result["row"], result["col"]), (1, 2))
        self.assertIn("Nothing marked", self.macro("copydown", "a")["message"])

    def test_fillblck(self):
        result = self.macro("fillblck", "xab\nycd\nz", 1, 2, [0, 2, 1, 5])
        self.assertEqual(result["text"], "xababa\nycdcdc\nzababa")
        self.assertEqual((result["row"], result["col"]), (1, 2))

    def test_dates(self):
        today = datetime.date.today()
        for spec, fmt in [("today", "%m/%d/%y"), ("date iso", "%Y-%m-%d"),
                          ("date", "%-d %b %Y"), ("date short", "%m/%d/%Y"),
                          ("today e", "%d/%m/%y"), ("date l", "%B %-d, %Y"), ("date s", "%Y%m%d"),
                          ("date long", "%B %-d, %Y"), ("date full", "%A, %B %-d, %Y")]:
            with self.subTest(spec=spec):
                self.assertEqual(self.macro(spec, "[]", col=1)["text"], today.strftime("["+fmt+"]"))


class PopupTests(unittest.TestCase):
    def setUp(self):
        import runpy
        from unittest.mock import Mock, patch
        nx2 = runpy.run_path(str(ROOT/"build/nx2"))
        nx2["choose_popup"].__globals__.update(DATA=0,MARK=1,COMMAND=2,STATUS=3)
        self.editor = nx2["Editor"]([])
        self.editor.screen = Mock()
        self.editor.screen.getmaxyx.return_value = (24,80)
        self.box = Mock()
        windows = patch("curses.newwin",return_value=self.box)
        windows.start()
        self.addCleanup(windows.stop)

    def test_select_and_undo(self):
        import curses
        self.box.get_wch.side_effect = [curses.KEY_DOWN,"\r"]
        self.editor.execute("chooser red green blue --t Pick a colour")
        self.assertEqual(self.editor.buf.lines,["green"])
        self.editor.execute("undo")
        self.assertEqual(self.editor.buf.lines,[""])

    def test_cancel(self):
        self.box.get_wch.return_value = "\x1b"
        self.editor.execute("chooser red green blue")
        self.assertEqual(self.editor.buf.lines,[""])
        self.assertFalse(self.editor.buf.dirty)

    def test_deferred_command(self):
        import tempfile
        self.box.get_wch.return_value = "\r"
        with tempfile.TemporaryDirectory() as directory:
            macro = Path(directory).resolve()/"deferred.x"
            macro.write_text(r"""'window 2 24 2 Test'
'winline First\nkeyin one'
'winline Second\nkeyin two'
'winselect 2'
exit
""")
            self.editor.execute("macro "+str(macro))
            self.assertEqual(self.editor.buf.lines,["two"])
