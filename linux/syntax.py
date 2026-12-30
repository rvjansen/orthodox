"""Bindings to the same scalar-offset scanner used by nx2."""
import ctypes as c
import json
import os
from pathlib import Path
import sys

ROOT = Path(os.environ.get("NEPMHOME") or Path(__file__).resolve().parents[1]).expanduser().resolve()
PALETTES = json.loads((ROOT / "gui/palettes.json").read_text())


class Span(c.Structure):
    _fields_ = [("start", c.c_size_t), ("length", c.c_size_t),
                ("bg", c.c_int), ("fg", c.c_int)]


def load():
    suffix = "dylib" if sys.platform == "darwin" else "so"
    lib = c.CDLL(str(ROOT / f"build/libnepm_syntax.{suffix}"))
    for name in ("keywords_open", "keywords_open_lpex"):
        fn = getattr(lib, name)
        fn.argtypes = [c.c_char_p, c.c_char_p]
        fn.restype = c.c_void_p
    for name, result in (("keywords_mode", c.c_char_p), ("keywords_status", c.c_int),
                         ("keywords_close", None)):
        fn = getattr(lib, name)
        fn.argtypes = [c.c_void_p]
        fn.restype = result
    lib.keywords_scan.argtypes = [c.c_void_p, c.c_char_p, c.c_size_t, c.c_int,
                                  c.POINTER(c.c_size_t)]
    lib.keywords_scan.restype = c.POINTER(Span)
    lib.line_filter.argtypes = [c.c_char_p]*3 + [c.c_int]*2
    lib.line_filter.restype = c.c_char_p
    lib.text_flow.argtypes = [c.c_char_p, c.c_char_p, c.POINTER(c.c_int), c.c_int]
    lib.text_flow.restype = c.c_char_p
    lib.hex_edit.argtypes = [c.c_char_p, c.c_int, c.c_int, c.c_int]
    lib.hex_edit.restype = c.c_char_p
    lib.line_preview.argtypes = [c.c_char_p]*2
    lib.line_preview.restype = c.c_char_p
    return lib


try:
    library = load()
except OSError:
    library = None


def paragraph_edit(request, text, offset):
    if not library:
        raise ValueError("Build nepm_syntax for TS and TF")
    point = c.c_int(offset)
    reply = library.text_flow(request.encode(), text.encode(), c.byref(point), 0)
    if not reply.startswith(b"T"):
        raise ValueError(reply[1:].decode())
    return reply[1:].decode(), point.value


class Scanner:
    handle = None

    def close(self):
        if self.handle:
            library.keywords_close(self.handle)
            self.handle = None

    def reset(self, path, palette, enabled):
        self.close()
        if enabled and library:
            fn = library.keywords_open if palette in ("EPM", "Solarized") else library.keywords_open_lpex
            self.handle = fn(bytes(ROOT), path.name.encode() if path else b"")

    def scan(self, text):
        if not self.handle:
            return [], "Text" if library else "Build nepm_syntax", False
        data = text.encode()
        count = c.c_size_t()
        ptr = library.keywords_scan(self.handle, data, len(data), 0, c.byref(count))
        status = library.keywords_status(self.handle)
        mode = library.keywords_mode(self.handle).decode()
        mode += {-1: " · EPM fallback", 0: "", 1: " · DSLSH…", 2: " · DSLSH"}[status]
        return ptr[:count.value] if count.value else [], mode, status == 1
