"""GTK 4.10+ host for the nepm command processor."""
from pathlib import Path
import subprocess
import sys

import gi
gi.require_version("Gtk", "4.0")
from gi.repository import Gio, GLib, Gtk

PROGRAM = Path(__file__).resolve().parents[1] / "build/nepm.rxbin"


class Editor(Gtk.ApplicationWindow):
    def __init__(self, app, path=None):
        if path:
            data = path.read_bytes()
            if b"\0" in data:
                raise ValueError("Binary file")
            content = data.decode("utf-8")
        super().__init__(application=app, default_width=920, default_height=660)
        self.path = path
        self.view = Gtk.TextView(monospace=True, left_margin=10, top_margin=8)
        self.buffer = self.view.get_buffer()
        self.status = Gtk.Label(xalign=0, ellipsize=3)
        self.command = Gtk.Entry(placeholder_text="Command   ·   f text   ·   g line   ·   upper")
        self.command.connect("activate", self.execute)
        layout = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=5)
        bar = Gtk.Box(spacing=4)
        for label, action in [("New", self.new), ("Open", self.choose),
                              ("Save", self.save), ("Save As", self.save_as),
                              ("Command", self.command.grab_focus)]:
            button = Gtk.Button(label=label)
            button.connect("clicked", lambda _, fn=action: fn())
            bar.append(button)
        layout.append(bar)
        layout.append(Gtk.ScrolledWindow(child=self.view, vexpand=True))
        layout.append(self.command)
        layout.append(self.status)
        self.set_child(layout)
        if path:
            self.buffer.set_text(content)
        self.buffer.set_modified(False)
        self.buffer.connect("modified-changed", self.title_changed)
        self.buffer.connect("mark-set", self.position)
        self.connect("close-request", self.confirm_close)
        self.title_changed(self.buffer)
        self.present()
        self.view.grab_focus()

    def title_changed(self, buf):
        self.set_title(("* " if buf.get_modified() else "") +
                       str(self.path or "Untitled") + " — nepm")

    def position(self, buf, it, mark):
        if mark == buf.get_insert():
            self.status.set_text(f"Line {it.get_line()+1}    Column {it.get_line_offset()+1}")

    def new(self, path=None):
        try:
            Editor(self.get_application(), path)
        except (OSError, ValueError) as error:
            self.status.set_text(str(error))

    def choose(self):
        Gtk.FileDialog().open(self, None, self.picked, None)

    def save_as(self, after=None):
        Gtk.FileDialog().save(self, None, self.picked, after or self.view.grab_focus)

    def picked(self, dialog, result, after):
        try:
            file = dialog.save_finish(result) if after else dialog.open_finish(result)
            if not file.get_path():
                raise ValueError("Choose a local file")
            path = Path(file.get_path())
            if after:
                self.save(after, path)
            else:
                self.new(path)
        except (GLib.Error, ValueError) as error:
            self.status.set_text(str(error))

    def save(self, after=None, path=None):
        path = path or self.path
        if not path:
            return self.save_as(after)
        data = self.buffer.get_text(*self.buffer.get_bounds(), True).encode()
        try:
            Gio.File.new_for_path(str(path)).replace_contents(
                data, None, False, Gio.FileCreateFlags.NONE, None)
        except GLib.Error as error:
            self.status.set_text(str(error))
            return
        self.path = path
        self.buffer.set_modified(False)
        self.title_changed(self.buffer)
        self.status.set_text("Saved " + str(path))
        if after:
            after()

    def confirm_close(self, *_):
        if not self.buffer.get_modified():
            return False
        dialog = Gtk.AlertDialog(message="Save changes before closing?",
                                 buttons=["Cancel", "Discard", "Save"],
                                 cancel_button=0, default_button=2)
        dialog.choose(self, None, self.confirmed)
        return True

    def confirmed(self, dialog, result):
        choice = dialog.choose_finish(result)
        if choice == 1:
            self.destroy()
        elif choice == 2:
            self.save(self.destroy)

    def execute(self, entry):
        try:
            reply = subprocess.check_output(
                ["rxvm", str(PROGRAM), "-a", entry.get_text()], text=True, timeout=5)
            op, _, arg = reply.rstrip("\r\n").partition(" ")
            entry.set_text("")
            self.view.grab_focus()
            self.dispatch(op, arg)
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            self.status.set_text(str(error))

    def dispatch(self, op, arg=""):
        buf = self.buffer
        caret = buf.get_iter_at_mark(buf.get_insert())
        selection = buf.get_selection_bounds()
        if op == "open" and arg:
            self.new((self.path.parent if self.path else Path.cwd()) / Path(arg).expanduser())
        elif op in ("new", "open", "save", "close"):
            {"new": self.new, "open": self.choose, "save": self.save,
             "close": self.close}[op]()
        elif op in ("next", "prev"):
            windows = sorted(self.get_application().get_windows(), key=lambda w: w.get_id())
            windows[(windows.index(self) + (1 if op == "next" else -1)) % len(windows)].present()
        elif op == "line":
            number = int(arg)
            if not 1 <= number <= buf.get_line_count():
                raise ValueError("Line outside document")
            buf.place_cursor(buf.get_iter_at_line(number-1)[1])
        elif op == "find" and arg:
            start = selection[1] if selection else caret
            flags = Gtk.TextSearchFlags.CASE_INSENSITIVE
            match = start.forward_search(arg, flags, None) or buf.get_start_iter().forward_search(arg, flags, None)
            if not match:
                raise ValueError("Text not found")
            buf.select_range(*match)
        elif op == "macro" and arg == "upper":
            if selection:
                start, end = selection
            else:
                start, end = caret.copy(), caret.copy()
                start.set_line_offset(0)
                if not end.ends_line():
                    end.forward_to_line_end()
            value = buf.get_text(start, end, True).upper()
            buf.begin_user_action()
            buf.delete(start, end)
            buf.insert(start, value)
            buf.end_user_action()
        else:
            raise ValueError(arg if op == "error" else "Unsupported or incomplete command")
        if op in ("line", "find", "macro"):
            self.view.scroll_mark_onscreen(buf.get_insert())


if __name__ == "__main__":
    app = Gtk.Application(application_id="org.nepm.Editor", flags=Gio.ApplicationFlags.NON_UNIQUE)
    app.connect("activate", lambda app: Editor(app))
    sys.exit(app.run(sys.argv))
