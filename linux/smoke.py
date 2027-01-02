import os
import tempfile
config_dir = tempfile.TemporaryDirectory()
os.environ["XDG_CONFIG_HOME"] = config_dir.name
from tempfile import TemporaryDirectory
from pathlib import Path
from nepm import Editor, Gtk, Gdk

app = Gtk.Application(application_id="org.nepm.Test")
app.register(None)
with TemporaryDirectory() as directory:
    path = Path(directory) / "two words.txt"
    path.write_bytes("one\r\nCafé two\r\n".encode())
    window = Editor(app, path)
    for action in ("columns on", "cols middle", "columns off"):
        window.command.set_text(action)
        window.execute(window.command)
        assert window.ruler.get_visible() == (action != "columns off")
        assert not window.buffer.get_modified()
        if action != "columns off":
            assert window.ruler.get_text().startswith("....+...10")
            assert (window.ruler.get_valign() == Gtk.Align.CENTER) == (action == "cols middle")
    for request in ("key F12 = retrieve", "key F11 = retrieve +", "key F5", "key F6"):
        window.command.set_text(request)
        window.execute(window.command)
    assert "F12 retrieve" in window.pfline.get_text()
    for key, expected in [(Gdk.KEY_F12, "key F6"), (Gdk.KEY_F12, "key F5"), (Gdk.KEY_F11, "key F6")]:
        assert window.key(None, key, 0, 0)
        assert window.command.get_text() == expected
    window.key_command("key", "shift-f1 = retrieve")
    window.key_command("key", "S-F12 = retrieve +")
    window.key_command("pfline", "shift")
    assert window.pfline.get_text() == "F13 retrieve    F24 retrieve +"
    assert window.key(None, Gdk.KEY_F1, 0, Gdk.ModifierType.SHIFT_MASK)
    assert window.command.get_text() == "key F5"
    assert window.key(None, Gdk.KEY_F24, 0, 0)
    assert window.command.get_text() == "key F6"
    buf = window.buffer
    buf.place_cursor(buf.get_iter_at_offset(2))
    for expected in ("on\r\ne\r\nCafé two\r\n", "one\r\nCafé two\r\n"):
        window.command.set_text("splitj")
        window.execute(window.command)
        assert buf.get_text(*buf.get_bounds(), True) == expected
        assert buf.get_iter_at_mark(buf.get_insert()).get_offset() == 2
    buf.place_cursor(buf.get_iter_at_offset(3))
    window.command.set_text("TS0")
    window.execute(window.command)
    assert buf.get_text(*buf.get_bounds(), True) == "one\r\n\r\nCafé two\r\n"
    buf.undo()
    buf.place_cursor(buf.get_start_iter())
    window.command.set_text("TF")
    window.execute(window.command)
    assert buf.get_text(*buf.get_bounds(), True) == "one Café two\r\n"
    buf.undo()
    buf.place_cursor(buf.get_start_iter())
    window.command.set_text("hex on")
    window.execute(window.command)
    assert window.visibility == b"HEX"
    window.overwrite_hex(ord("4"))
    assert buf.get_text(*buf.get_bounds(), True) == "One\r\nCafé two\r\n"
    window.command.set_text("hex")
    window.execute(window.command)
    assert not window.visibility
    buf.undo()
    assert buf.get_text(*buf.get_bounds(), True) == "one\r\nCafé two\r\n"
    for request in ("X ALL", "F 'two' ALL", "change 'o' 'O' all nx"):
        window.command.set_text(request)
        window.execute(window.command)
    assert window.visibility == b"-+" and buf.get_text(*buf.get_bounds(), True) == "one\r\nCafé twO\r\n"
    window.command.set_text("reset")
    window.execute(window.command)
    buf.undo()
    for request in ("X ALL", "F 'two' ALL", "DEL ALL NX"):
        window.command.set_text(request)
        window.execute(window.command)
    assert buf.get_text(*buf.get_bounds(), True) == "one\r\n", window.status.get_text()
    buf.undo()
    assert buf.get_text(*buf.get_bounds(), True) == "one\r\nCafé two\r\n"
    window.dispatch("line", "2")
    window.dispatch("find", "CAFÉ")
    assert buf.get_text(*buf.get_selection_bounds(), True) == "Café"
    window.dispatch("macro", "upper")
    assert buf.get_modified()
    buf.undo()
    assert buf.get_text(*buf.get_bounds(), True) == "one\r\nCafé two\r\n"
    window.dispatch("line", "1")
    window.dispatch("macro", "upper")
    window.save()
    assert not buf.get_modified()
    assert path.read_bytes() == "ONE\r\nCafé two\r\n".encode()
    window.dispatch("line", "3")
    window.dispatch("find", "one")
    assert buf.get_selection_bounds()[0].get_offset() == 0
    window.dispatch("new", "")
    window.dispatch("next", "")
    assert len(app.get_windows()) == 2
    for editor in app.get_windows():
        editor.destroy()
print("GTK smoke passed")

from syntax import library
assert library
with TemporaryDirectory() as directory:
    path = Path(directory) / "sample.rexx"
    path.write_text("say 'Hello' /* café */\n")
    editor = Editor(app, path)
    assert editor.mode.get_text() == "REXX"
    assert editor.buffer.get_start_iter().get_tags()
    editor.dispatch("syntax", "off")
    assert not editor.buffer.get_start_iter().get_tags()
    editor.dispatch("syntax", "reload")
    assert editor.buffer.get_start_iter().get_tags()
    editor.preference("palette", "Indigo")
    assert editor.buffer.get_start_iter().get_tags()
    assert not editor.buffer.get_modified()
    editor.destroy()
print("GTK highlighting passed")

from nepm import GLib, ROOT
import time

with TemporaryDirectory() as directory:
    path = Path(directory) / "shell.txt"
    path.write_text("unchanged")
    editor = Editor(app, path)
    editor.command.set_text("!printf 'MiX  Case' > result; exit 7")
    editor.execute(editor.command)
    deadline = time.monotonic() + 5
    while editor.status.get_text() != "OS exit 7" and time.monotonic() < deadline:
        GLib.MainContext.default().iteration(False)
        time.sleep(.005)
    assert editor.status.get_text() == "OS exit 7"
    assert (path.parent / "result").read_text() == "MiX  Case"
    assert not editor.buffer.get_modified()
    for popup in list(Gtk.Window.get_toplevels()):
        if popup.get_transient_for() == editor:
            popup.destroy()
    editor.destroy()

if (ROOT / "build/nepm-helper").exists():
    editor = Editor(app)
    editor.buffer.set_text("a\nb")
    editor.buffer.place_cursor(editor.buffer.get_end_iter())

    def wait_macro():
        deadline = time.monotonic() + 10
        while editor.busy and time.monotonic() < deadline:
            GLib.MainContext.default().iteration(False)
            time.sleep(.005)
        assert not editor.busy, "Timed out waiting for macro"

    editor.dispatch("link", str(ROOT / "macros/lines.e"))
    wait_macro()
    editor.command.set_text("duplicate")
    editor.execute(editor.command)
    wait_macro()
    assert editor.buffer.get_text(*editor.buffer.get_bounds(), True) == "a\nb\nb", editor.status.get_text()
    editor.buffer.undo()
    assert editor.buffer.get_text(*editor.buffer.get_bounds(), True) == "a\nb"
    editor.dispatch("link", str(ROOT / "macros/filter.e"))
    wait_macro()
    for request in ("showmatches b", "keeponlyvisible"):
        editor.command.set_text(request)
        editor.execute(editor.command)
        wait_macro()
        if request.startswith("show"):
            assert editor.visibility == b"-+", editor.status.get_text()
    assert not editor.visibility and editor.buffer.get_text(*editor.buffer.get_bounds(), True) == "b"
    editor.buffer.undo()
    assert editor.buffer.get_text(*editor.buffer.get_bounds(), True) == "a\nb"
    editor.dispatch("macro", str(ROOT / "macros/tools.e"))
    wait_macro()
    assert editor.extra.get_first_child()
    _, last = editor.standard_menus["macro"]
    assert last.get_next_sibling().get_label() == "Hide Tools"
    if (ROOT / "build/xhost.rxbin").exists() and (ROOT / "build/nepm.rxbin").exists():
        for request, expected in [("resetmenu", "a\nb"), ("g 2", "a\nb"), ("xupper", "a\nB"),
                                  ("g 1", "a\nB"), ("macro " + str(ROOT / "macros/upper.rexx"), "A\nB")]:
            editor.command.set_text(request)
            editor.execute(editor.command)
            wait_macro()
            assert editor.buffer.get_text(*editor.buffer.get_bounds(), True) == expected, editor.status.get_text()
        assert not editor.extra.get_first_child() and not last.get_next_sibling()
        print("GTK cREXX and X2 commands passed")
    editor.destroy()
    print("GTK linked commands and menus passed")
