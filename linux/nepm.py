"""GTK 4.10+ host for the nepm command processor."""
from pathlib import Path
import json
import subprocess
import threading
import sys

import gi
gi.require_version("Gtk", "4.0")
from gi.repository import Gio, GLib, Gtk, Gdk, Pango
from syntax import ROOT, PALETTES, Scanner, library, paragraph_edit
import macros

PROGRAM = ROOT / "build/nepm.rxbin"
config = Path(GLib.get_user_config_dir()) / "nepm/view.json"
settings = dict(palette="EPM", appearance="System", font="Monospace 15", menus=True)
try:
    saved = json.loads(config.read_text())
    if isinstance(saved, dict) and saved.get("palette") in PALETTES and isinstance(saved.get("font"), str):
        settings.update(saved)
except (OSError, ValueError):
    pass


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
        self.visibility = b""
        self.buffer.connect("changed", self.clear_filter)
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
        self.standard_menus = {}
        self.row = Gtk.Box(spacing=4)
        self.menu(self.row, "View", [("Show/hide menu row", "menu")] + [("Toggle syntax", "syntax"), ("Reload profile", "syntax reload"),
                                ("Font…", self.font), ("Reset font", lambda: self.preference("font", "Monospace 15"))] +
                  [(name, lambda n=name: self.preference("appearance", n)) for name in ("System", "Light", "Dark")])
        self.menu(self.row, "Palette", [(name, lambda n=name: self.preference("palette", n)) for name in PALETTES])
        self.menu(self.row, "Macro", [("Run…", self.pick_macro), ("Link E…", lambda: self.pick_macro(True)), ("Uppercase", "upper")])
        self.menu(self.row, "Edit", [("Undo", self.buffer.undo), ("Redo", self.buffer.redo),
                  ("Cut", lambda: self.view.emit("cut-clipboard")), ("Copy", lambda: self.view.emit("copy-clipboard")),
                  ("Paste", lambda: self.view.emit("paste-clipboard")), ("Find", self.find)])
        self.extra = Gtk.Box(spacing=4)
        self.render_menus()
        self.menu(self.row, "Navigate", [("Go to line", lambda: self.find("g ")),
                                         ("Previous", lambda: self.dispatch("prev")),
                                         ("Next", lambda: self.dispatch("next"))])
        self.menu(self.row, "Help", [("Commands", self.help)])
        self.row.append(self.extra)
        layout.append(self.row)
        layout.append(bar)
        scroll = Gtk.ScrolledWindow(child=self.view, vexpand=True)
        overlay = Gtk.Overlay(child=scroll, vexpand=True)
        self.ruler = Gtk.Label(xalign=0, ellipsize=Pango.EllipsizeMode.END,
                               can_target=False, visible=False, margin_start=10)
        self.ruler.add_css_class("nepm")
        self.ruler.set_valign(Gtk.Align.START)
        overlay.add_overlay(self.ruler)
        self.ruler_scroll = scroll
        self.ruler_offset = scroll.get_hadjustment()
        self.ruler_offset.connect("value-changed", self.update_ruler)
        self.ruler_offset.connect("changed", self.update_ruler)
        layout.append(overlay)
        layout.append(self.command)
        footer = Gtk.Box(spacing=12)
        self.mode = Gtk.Label()
        self.status.set_hexpand(True)
        footer.append(self.status)
        footer.append(self.mode)
        layout.append(footer)
        self.bindings = {f"F{i}": "" for i in range(1, 25)}
        self.shift_legend = False
        self.pfline = Gtk.Label(xalign=0, ellipsize=Pango.EllipsizeMode.END, visible=False)
        layout.append(self.pfline)
        self.set_child(layout)
        if path:
            self.buffer.set_text(content)
        self.buffer.set_modified(False)
        self.buffer.connect("modified-changed", self.title_changed)
        self.buffer.connect("mark-set", self.position)
        self.connect("close-request", self.confirm_close)
        self.title_changed(self.buffer)
        self.history, self.index = [], 0
        self.timer, self.tags, self.scanner = None, {}, Scanner()
        self.busy, self.enabled = False, True
        self.view.add_css_class("nepm")
        self.provider = Gtk.CssProvider()
        Gtk.StyleContext.add_provider_for_display(self.get_display(), self.provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        self.style()
        self.buffer.connect("changed", self.schedule)
        self.connect("unrealize", self.cleanup)
        keys = Gtk.EventControllerKey()
        keys.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        keys.connect("key-pressed", self.key)
        self.add_controller(keys)
        self.present()
        self.view.grab_focus()

    def update_ruler(self, *_):
        if not self.ruler.get_visible():
            return
        step, height = self.view.create_pango_layout("0").get_pixel_size()
        top = self.ruler.get_valign() == Gtk.Align.START
        self.ruler_scroll.set_margin_top(height + 2 if top else 0)
        first, extra = divmod(int(self.ruler_offset.get_value()), max(step, 1))
        count = int(self.ruler_offset.get_page_size() / max(step, 1)) + 4
        start = first // 10 * 10
        scale = "".join("....+....."[:-len(str(i))] + str(i)
                        for i in range(start + 10, first + count + 11, 10))
        self.ruler.set_margin_start(10 - extra + (step if extra > 10 else 0))
        self.ruler.set_text(scale[first - start + (extra > 10):])

    def columns(self, arg):
        mode = arg.lower()
        if mode not in ("", "off", "on", "top", "mid", "middle"):
            raise ValueError("Use COLUMNS ON, MIDDLE or OFF")
        middle = mode in ("mid", "middle")
        enabled = mode != "off" if mode else not self.ruler.get_visible()
        self.ruler.set_valign(Gtk.Align.CENTER if middle else Gtk.Align.START)
        self.ruler.set_opacity(0.88 if middle else 1)
        self.ruler.set_visible(enabled)
        if not enabled:
            self.ruler_scroll.set_margin_top(0)
        self.update_ruler()

    def render_menus(self):
        while self.extra.get_first_child():
            self.extra.remove(self.extra.get_first_child())
        for popup, last in self.standard_menus.values():
            while last.get_next_sibling():
                popup.get_child().remove(last.get_next_sibling())
        if macros.menus:
            for group in macros.menus["sets"][macros.menus["active"]]:
                items = [(item["label"], item["command"]) if not item["separator"] else None
                         for item in group["entries"]]
                title = group["title"]
                existing = self.standard_menus.get(title.lower())
                if existing:
                    self.append_items(existing[0], items)
                else:
                    self.menu(self.extra, title, items)

    def menu(self, bar, title, commands):
        popup = Gtk.Popover()
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        popup.set_child(box)
        self.append_items(popup, commands)
        if bar is self.row:
            self.standard_menus[title.lower()] = (popup, box.get_last_child())
        bar.append(Gtk.MenuButton(label=title, popover=popup))

    def append_items(self, popup, commands):
        box = popup.get_child()
        for item in commands:
            if not item:
                box.append(Gtk.Separator())
                continue
            label, action = item
            button = Gtk.Button(label=label, has_frame=False)

            def clicked(_, action=action):
                popup.popdown()
                if callable(action):
                    action()
                else:
                    self.command.set_text(action)
                    self.execute(self.command)
            button.connect("clicked", clicked)
            box.append(button)

    def recall(self, step):
        self.index = min(len(self.history), max(0, self.index + step))
        self.command.grab_focus()
        self.command.set_text("" if self.index == len(self.history) else self.history[self.index])
        self.command.set_position(-1)

    def key_command(self, name, arg):
        if name == "keys":
            body = "\n".join(f"{key}{f' (Shift-F{i-12})' if i > 12 else ''}    {action or 'Unassigned'}"
                             for i, (key, action) in enumerate(self.bindings.items(), 1))
            popup = Gtk.Window(title="Function keys", transient_for=self, modal=True,
                               default_width=460, default_height=320)
            label = Gtk.Label(label=body, selectable=True, xalign=0, yalign=0, margin_start=12, margin_top=12)
            popup.set_child(Gtk.ScrolledWindow(child=label))
            popup.present()
            return
        if name == "key":
            key, eq, action = arg.partition("=")
            key, action = key.strip().upper(), action.strip()
            if key.startswith(("SHIFT-", "S-")):
                base = key.split("-", 1)[1]
                if base not in (f"F{i}" for i in range(1, 13)):
                    raise ValueError("Use Shift-F1 through Shift-F12")
                key = f"F{int(base[1:])+12}"
            if key not in self.bindings or (eq and not action):
                raise ValueError("Use KEY F1 through KEY F24, optionally followed by = command")
            if eq:
                self.bindings[key] = "" if action.lower() == "nop" else action
            self.status.set_text(key + "    " + (self.bindings[key] or "Unassigned"))
        elif arg.lower() in ("", "normal", "auto", "shift"):
            self.shift_legend = arg.lower() == "shift"
        else:
            raise ValueError("Use PFLINE AUTO or PFLINE SHIFT")
        legend = "    ".join(f"{k} {v}" for k, v in self.bindings.items()
                             if v and (not self.shift_legend or int(k[1:]) > 12))
        if self.shift_legend and not legend:
            legend = "Shift-F1 through Shift-F12 unassigned"
        self.pfline.set_text(legend)
        self.pfline.set_visible(bool(legend))

    def key(self, controller, key, code, modifiers):
        if Gdk.KEY_F1 <= key <= Gdk.KEY_F24 and not self.busy and not modifiers & (
                Gdk.ModifierType.CONTROL_MASK | Gdk.ModifierType.ALT_MASK):
            number = key-Gdk.KEY_F1+1
            if number <= 12 and modifiers & Gdk.ModifierType.SHIFT_MASK:
                number += 12
            action = self.bindings[f"F{number}"]
            if action and (not self.command.get_focus_child() or action.split()[0].lower() == "retrieve"):
                self.execute(self.command, action)
                return True
        if key == Gdk.KEY_Escape:
            if self.command.get_focus_child() or self.command.has_focus():
                self.view.grab_focus()
            else:
                self.command.grab_focus()
                self.command.select_region(0, -1)
            return True
        if key in (Gdk.KEY_Up, Gdk.KEY_Down) and self.command.get_focus_child():
            self.recall(1 if key == Gdk.KEY_Down else -1)
            return True
        if self.visibility == b"HEX" and self.view.has_focus() and not self.busy:
            if modifiers & Gdk.ModifierType.CONTROL_MASK and key in (Gdk.KEY_z, Gdk.KEY_y):
                self.clear_filter()
                (self.buffer.undo if key == Gdk.KEY_z else self.buffer.redo)()
                return True
            digit = Gdk.keyval_to_unicode(key)
            if 32 <= digit < 127 and not modifiers & (Gdk.ModifierType.CONTROL_MASK | Gdk.ModifierType.ALT_MASK):
                self.overwrite_hex(digit)
                return True
        if modifiers & Gdk.ModifierType.CONTROL_MASK:
            action = {Gdk.KEY_s: self.save, Gdk.KEY_o: self.choose, Gdk.KEY_n: self.new,
                      Gdk.KEY_w: self.close, Gdk.KEY_f: self.find,
                      Gdk.KEY_plus: lambda: self.zoom(1), Gdk.KEY_equal: lambda: self.zoom(1),
                      Gdk.KEY_minus: lambda: self.zoom(-1), Gdk.KEY_0: lambda: self.preference("font", "Monospace 15")}.get(key)
            if action:
                action()
                return True
        return False

    def help(self):
        Gtk.AlertDialog(message="nepm commands", detail=(ROOT / "gui/commands.txt").read_text()).show(self)

    def find(self, prefix="f "):
        self.command.set_text(prefix)
        self.command.grab_focus()
        self.command.set_position(-1)

    def preference(self, key, value):
        settings[key] = value
        try:
            config.parent.mkdir(parents=True, exist_ok=True)
            config.write_text(json.dumps(settings))
        except OSError as error:
            self.status.set_text(str(error))
        for window in self.get_application().get_windows():
            window.style()

    def zoom(self, delta):
        desc = Pango.FontDescription.from_string(settings["font"])
        desc.set_size(max(6, min(96, desc.get_size() // Pango.SCALE + delta)) * Pango.SCALE)
        self.preference("font", desc.to_string())

    def font(self):
        def picked(dialog, result):
            try:
                self.preference("font", dialog.choose_font_finish(result).to_string())
            except GLib.Error:
                pass
        Gtk.FontDialog().choose_font(self, Pango.FontDescription.from_string(settings["font"]), None, picked)

    def style(self):
        self.row.set_visible(settings["menus"])
        palette = settings["palette"]
        self.colors = ["#" + c for c in PALETTES[palette]]
        dark = settings["appearance"] == "Dark" or (settings["appearance"] == "System" and
            Gtk.Settings.get_default().get_property("gtk-application-prefer-dark-theme"))
        if dark != (palette in ("Black", "Indigo")):
            def blend(color):
                return "#" + "".join(f"{int(int(color[i:i+2],16)*.5 + (120 if dark else 0)):02x}" for i in (1,3,5))
            self.colors = list(map(blend, self.colors))
            self.colors[0], self.colors[15] = ("#e4e4e4", "#1e1e1e") if dark else ("#202020", "#f4f1ff")
            if palette == "Solarized":
                self.colors = ["#" + c for c in PALETTES[palette]]
                self.colors[0], self.colors[15] = "#93a1a1", "#002b36"
        desc = Pango.FontDescription.from_string(settings["font"])
        family = json.dumps(desc.get_family() or "Monospace", ensure_ascii=False)
        css = f".nepm, .nepm text {{ color: {self.colors[0]}; background-color: {self.colors[15]}; font-family: {family}; font-size: {desc.get_size()/Pango.SCALE}pt; }}"
        self.provider.load_from_data(css.encode())
        GLib.idle_add(self.update_ruler)
        self.refresh()

    def refresh(self):
        self.scanner.reset(self.path, settings["palette"], self.enabled)
        self.highlight()

    def schedule(self, *_):
        if self.timer:
            GLib.source_remove(self.timer)
        self.timer = GLib.timeout_add(100, self.rescan)

    def rescan(self):
        self.timer = None
        self.highlight()
        return False

    def highlight(self):
        buf = self.buffer
        spans, mode, pending = self.scanner.scan(buf.get_text(*buf.get_bounds(), True))
        self.mode.set_text(mode)
        for tag in self.tags.values():
            buf.remove_tag(tag, *buf.get_bounds())
        for span in spans:
            key = span.fg, span.bg
            if key not in self.tags:
                self.tags[key] = buf.create_tag(None)
            tag = self.tags[key]
            if 0 <= span.fg < 16:
                tag.props.foreground = self.colors[span.fg]
            if 0 <= span.bg < 16:
                tag.props.background = self.colors[span.bg]
            if span.bg == -2:
                tag.props.underline = Pango.Underline.SINGLE
            buf.apply_tag(tag, buf.get_iter_at_offset(span.start),
                          buf.get_iter_at_offset(span.start + span.length))
        if pending:
            self.schedule()

    def cleanup(self, *_):
        if self.timer:
            GLib.source_remove(self.timer)
            self.timer = None
        self.scanner.close()
        Gtk.StyleContext.remove_provider_for_display(self.get_display(), self.provider)

    def pick_macro(self, link=False):
        def chosen(dialog, result):
            try:
                path = dialog.open_finish(result).get_path()
                if path and not self.busy:
                    self.dispatch("link" if link else "macro", path)
            except GLib.Error:
                pass
        Gtk.FileDialog(title="Link trusted E commands" if link else "Run trusted macro").open(self, None, chosen)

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
        self.refresh()
        self.buffer.set_modified(False)
        self.title_changed(self.buffer)
        self.status.set_text("Saved " + str(path))
        if after:
            after()

    def confirm_close(self, *_):
        if self.busy:
            self.status.set_text("Wait for the macro to finish")
            return True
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

    def clear_filter(self, *_):
        if self.visibility:
            self.visibility = b""
            self.view.set_buffer(self.buffer)
            self.view.set_editable(not self.busy)

    def overwrite_hex(self, digit):
        preview = self.view.get_buffer()
        caret = preview.get_iter_at_mark(preview.get_insert())
        row, col = caret.get_line(), caret.get_line_offset()
        original = self.buffer.get_text(*self.buffer.get_bounds(), True).encode()
        reply = library.hex_edit(original, row+1, col+1, digit)
        if reply[:1] == b"E":
            self.status.set_text(reply[1:].decode())
            return
        if reply[1:] != original:
            self.clear_filter()
            self.replace_document(reply[1:].decode())
        self.show_filter(b"HEX", (row, col+1))

    def replace_document(self, value):
        self.buffer.begin_user_action()
        try:
            self.buffer.delete(*self.buffer.get_bounds())
            self.buffer.insert(self.buffer.get_start_iter(), value)
        finally:
            self.buffer.end_user_action()

    def show_filter(self, value, digit_position=None):
        if not value:
            self.clear_filter()
            return
        original = self.buffer.get_text(*self.buffer.get_bounds(), True).encode()
        preview = Gtk.TextBuffer()
        preview.set_text(library.line_preview(original, value).decode())
        if value == b"HEX":
            current = self.buffer.get_iter_at_mark(self.buffer.get_insert()).get_line()
            row, col = digit_position or (current*3+1, 0)
            it = preview.get_iter_at_line(min(row, preview.get_line_count()-1))[1]
            if not it.ends_line():
                it.forward_to_line_end()
                it.set_line_offset(min(col, max(0, it.get_line_offset()-1)))
            preview.place_cursor(it)
        else:
            preview.place_cursor(preview.get_start_iter())
        self.visibility = value
        self.view.set_buffer(preview)
        self.view.set_editable(False)
        self.view.scroll_mark_onscreen(preview.get_insert())
        self.status.set_text("HEX    Overtype a digit    HEX OFF to exit" if value == b"HEX" else "Filtered    RESET to edit")

    def filter_lines(self, request):
        buf = self.view.get_buffer()
        caret = buf.get_iter_at_mark(buf.get_insert())
        if self.visibility and request.lower().startswith("mark ") and not buf.get_has_selection():
            raise ValueError("Select lines first")
        start, end = buf.get_selection_bounds() or (caret, caret)
        first = start.get_line()+1
        last = max(first, end.get_line()+int(not end.starts_line()))
        original = self.buffer.get_text(*self.buffer.get_bounds(), True).encode()
        reply = library.line_filter(request.encode(), original, self.visibility, first, last)
        code, value = reply[:1], reply[1:]
        if code == b"E":
            raise ValueError(value.decode())
        if code == b"V":
            self.show_filter(value)
        elif code == b"L":
            self.dispatch("find", value.decode())
        elif code == b"C":
            self.view.get_clipboard().set(value.decode())
        elif code in (b"R", b"D", b"T"):
            retained = self.visibility if code == b"T" else b""
            self.clear_filter()
            if code != b"R":
                self.replace_document(value.decode())
            self.status.set_text("")
            self.show_filter(retained)
        else:
            return False
        return True

    def shell_command(self, command):
        if not command:
            raise ValueError("Use OS command or !command")
        directory = self.path.parent if self.path else None
        self.status.set_text("Running OS command…")

        def display(title, output):
            self.status.set_text(title)
            popup = Gtk.Window(title=title, transient_for=self, modal=True,
                               default_width=640, default_height=400)
            view = Gtk.TextView(editable=False, monospace=True, cursor_visible=False)
            view.get_buffer().set_text(output.replace("\0", "�"))
            popup.set_child(Gtk.ScrolledWindow(child=view))
            popup.present()
            return GLib.SOURCE_REMOVE

        def run():
            try:
                result = subprocess.run(["/bin/sh", "-c", command], cwd=directory,
                                        stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                        stderr=subprocess.STDOUT, errors="replace")
                GLib.idle_add(display, f"OS exit {result.returncode}", result.stdout)
            except OSError as error:
                GLib.idle_add(display, "OS command failed", str(error))

        threading.Thread(target=run, daemon=True).start()

    def execute(self, entry, binding=None):
        request = binding or entry.get_text().strip()
        if self.busy or not request:
            return
        name, _, arg = request.partition(" ")
        name, arg = name.lower(), arg.strip()
        if name == "retrieve":
            if arg not in ("", "-", "+"):
                self.status.set_text("Use RETRIEVE or RETRIEVE +")
            else:
                self.recall(1 if arg == "+" else -1)
            return
        if binding is None:
            self.history.append(request)
            self.index = len(self.history)
        entry.set_text("")
        self.view.grab_focus()
        try:
            if name == "os" or request.startswith("!"):
                self.shell_command(arg if name == "os" else request[1:].strip())
                return
            if name == "splitj" or (name[:2] in ("ts", "tf") and (len(name) == 2 or name[2:].isdigit())):
                if self.visibility:
                    raise ValueError("Leave the preview before editing lines")
                buf = self.buffer
                original = buf.get_text(*buf.get_bounds(), True)
                caret = buf.get_iter_at_mark(buf.get_insert())
                value, point = paragraph_edit(request, original, caret.get_offset())
                if value != original:
                    self.replace_document(value)
                buf.place_cursor(buf.get_iter_at_offset(point))
                self.view.scroll_mark_onscreen(buf.get_insert())
                return
            if name in ("columns", "cols"):
                return self.columns(arg)
            if name in ("keys", "key", "pfline"):
                return self.key_command(name, arg)
            if library and name in ("hex", "all", "x", "exclude", "show", "reset", "f", "find", "del", "delete", "mark", "c", "change"):
                if self.filter_lines(request):
                    return
            if name in macros.linked:
                return macros.run(self, "linked", request)
            if name == "menu":
                return self.preference("menus", not settings["menus"])
            if name == "syntax":
                return self.dispatch(name, arg)
            reply = subprocess.check_output(
                ["rxvm", str(PROGRAM), "-a", request], text=True, timeout=5)
            op, _, arg = reply.rstrip("\r\n").partition(" ")
            if op == "error" and name.isascii() and name.replace("_", "a").isalnum() and any(
                    (ROOT / folder / (name+".x")).is_file() for folder in ("xmacros", "macros", "orig/xmacros")):
                return macros.run(self, "macro", request)
            self.dispatch(op, arg)
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            self.status.set_text(str(error))

    def dispatch(self, op, arg=""):
        if op != "macro" or arg == "upper":
            self.clear_filter()
        buf = self.buffer
        caret = buf.get_iter_at_mark(buf.get_insert())
        selection = buf.get_selection_bounds()
        if op == "syntax":
            if arg.lower() not in ("", "off", "on", "reload"):
                raise ValueError("Use syntax on, off or reload")
            self.enabled = arg.lower() != "off" if arg else not self.enabled
            self.refresh()
        elif op == "open" and arg:
            self.new((self.path.parent if self.path else Path.home()) / Path(arg).expanduser())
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
        elif op in ("macro", "link") and arg:
            macros.run(self, op, arg)
        else:
            raise ValueError(arg if op == "error" else "Unsupported or incomplete command")
        if not self.visibility and op in ("line", "find", "macro"):
            self.view.scroll_mark_onscreen(buf.get_insert())


if __name__ == "__main__":
    app = Gtk.Application(application_id="org.nepm.Editor", flags=Gio.ApplicationFlags.NON_UNIQUE)
    app.connect("activate", lambda app: Editor(app))
    sys.exit(app.run(sys.argv))
