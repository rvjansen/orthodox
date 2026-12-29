from tempfile import TemporaryDirectory
from pathlib import Path
from nepm import Editor, Gtk

app = Gtk.Application(application_id="org.nepm.Test")
app.register(None)
with TemporaryDirectory() as directory:
    path = Path(directory) / "two words.txt"
    path.write_bytes("one\r\nCafé two\r\n".encode())
    window = Editor(app, path)
    buf = window.buffer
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
