import json
import os
from pathlib import Path
import shutil
import subprocess
from threading import Event, Thread

from gi.repository import GLib, Gtk
from syntax import ROOT

linked = {}
menus = None


def units(text):
    return len(text.encode("utf-16-le")) // 2


def run(editor, kind, spec):
    buf = editor.buffer
    text = buf.get_text(*buf.get_bounds(), True)
    caret = buf.get_iter_at_mark(buf.get_insert())
    start, end = buf.get_selection_bounds() or (caret, caret)
    if kind in ("link", "macro"):
        path = (editor.path.parent if editor.path else Path.home()) / Path(spec).expanduser()
        if kind == "link":
            spec = str(path)
        else:
            kind = path.suffix.lower().lstrip(".")
            if kind in ("rexx", "e") or (kind == "x" and "/" in spec):
                spec = str(path)
            else:
                kind = "x"
    request = dict(visibility=editor.visibility.decode(), kind=kind, spec=spec, filename=str(editor.path or ""), text=text,
                   offset=units(text[:start.get_offset()]),
                   length=units(text[start.get_offset():end.get_offset()]), menus=menus,
                   module=linked.get(spec.partition(" ")[0].lower()) if kind == "linked" else None)
    editor.busy = True
    editor.view.set_editable(False)
    editor.status.set_text("Running " + spec)

    def prompt(reply, event, result):
        dialog = Gtk.AlertDialog(message=reply["title"] or "Choose",
                                 buttons=reply["items"] + ["Cancel"],
                                 default_button=reply["selected"], cancel_button=len(reply["items"]))

        def chosen(dialog, task):
            try:
                index = dialog.choose_finish(task)
                if 0 <= index < len(reply["items"]):
                    result[0] = index
            finally:
                event.set()
        dialog.choose(editor, None, chosen)

    def worker():
        env = dict(os.environ, NEPMHOME=str(ROOT))
        if shutil.which("rxvm"):
            env.setdefault("NX2_TOOLS", str(Path(shutil.which("rxvm")).parent))
        try:
            with subprocess.Popen([ROOT / "build/nepm-helper"], env=env, stdin=subprocess.PIPE,
                                  stdout=subprocess.PIPE, text=True, encoding="utf-8") as process:
                try:
                    process.stdin.write(json.dumps(request)+"\n")
                    process.stdin.flush()
                    while True:
                        reply = json.loads(process.stdout.readline())
                        if "items" not in reply:
                            break
                        event, result = Event(), [-1]
                        GLib.idle_add(prompt, reply, event, result)
                        event.wait()
                        process.stdin.write(str(result[0])+"\n")
                        process.stdin.flush()
                except Exception:
                    process.kill()
                    raise
                if process.wait():
                    raise ValueError("Macro helper failed")
        except (ValueError, OSError) as exc:
            reply = {"error": str(exc)}
        GLib.idle_add(finish, editor, text, reply)
    Thread(target=worker, daemon=True).start()


def finish(editor, original, reply):
    global menus
    editor.busy = False
    editor.view.set_editable(not editor.visibility)
    buf = editor.buffer
    if "error" in reply:
        editor.status.set_text(reply["error"])
        return
    if original != buf.get_text(*buf.get_bounds(), True):
        editor.status.set_text("Document changed during macro")
        return
    for name in reply.get("names", []):
        linked[name] = reply["module"]
    if "menus" in reply:
        menus = reply["menus"]
        for window in editor.get_application().get_windows():
            window.render_menus()
    if "text" in reply:
        editor.clear_filter()
        value = reply["text"]
        if value != original:
            buf.begin_user_action()
            buf.delete(*buf.get_bounds())
            buf.insert(buf.get_start_iter(), value)
            buf.end_user_action()
        if value != original or "menus" not in reply:
            offset = len(value.encode("utf-16-le")[:2*reply["offset"]].decode("utf-16-le"))
            buf.place_cursor(buf.get_iter_at_offset(offset))
            editor.view.scroll_mark_onscreen(buf.get_insert())
        editor.show_filter(reply.get("visibility", "").encode())
    if reply["message"] or not editor.visibility:
        editor.status.set_text(reply["message"])
