#!/usr/bin/env python3
"""Full-screen terminal editor for nepm."""
import curses as c
import ctypes as ct
import weakref
import functools
import os
import json
import shutil
from pathlib import Path
import re
import stat
import subprocess
import sys
import tempfile
import time
import textwrap
import unicodedata

BUILD = Path(__file__).resolve().parent
if BUILD.name != "build":  # Running the source file directly.
    BUILD = BUILD.parent.parent / "build"
ROOT = Path(os.environ.get("NEPMHOME") or BUILD.parent).expanduser().resolve()
# Each topic is a pair of facing panels, as in TC's 80-column help file.
HELP_PAGES = [
    (("Contents", """Press a number to open a page.

Topic                          Page
-----------------------------------
Contents and first steps . . . .  1
Cursor and function keys . . . .  2
Files and editing  . . . . . . .  3
Line and block marks . . . . . .  4
Search and cREXX macros  . . . .  5

Home returns to this index."""),
     ("First steps", """Type directly in the text area.
Press Esc for the command line.
Enter runs the command.
Up and Down recall past commands.

Try these commands
  e notes.txt     Open a file
  /hello          Find text
  42              Go to line 42
  s               Save
  q               Close""")),
    (("Cursor movement", """Left / Right    One character
Up / Down       One line
Home / End      Start / end of line
PgUp / PgDn     Page up / down
Enter           Next line
Ctrl-J          Insert blank line
Insert          Insert / overwrite
Backspace       Delete to the left
Delete          Delete at cursor

F2 at end of line joins the next."""),
     ("Function keys", """F1     Help
F2     Split or join line
F3     Quit current file
F4     Save current file
F5     Change filename
F6     Edit another file
F7/8   Page up / down
F9     Undo
F10    Redo
F11    Previous file
F12    Next file""")),
    (("File commands", """e path       Open or create a file
new          Start an empty buffer
name path    Set the name for save
s [path]     Save or save as
save -LF     Write Unix line ends
save -CRLF   Write DOS line ends
file         Save and close
q            Close current file
q!           Discard without asking

next / prev  Cycle open files"""),
     ("Editing shortcuts", """Ctrl-S    Save
Ctrl-Q    Close
Ctrl-Z    Undo
Ctrl-Y    Redo
Ctrl-D    Delete line or mark
Ctrl-K    Toggle moving line mark
Ctrl-C    Copy to editor clipboard
Ctrl-X    Cut to editor clipboard
Ctrl-V    Paste above current line

Quit prompt: Y discard, N stay,
W write and close.""")),
    (("Making a mark", """Use the same key at both ends.

Alt-L    Mark whole lines
Alt-B    Mark a rectangle
Alt-U    Clear the mark

You can also use the command line.
Enter mark block at one corner,
move to the opposite corner and
enter mark block again. Use
mark line for whole lines."""),
     ("Using a mark", """Alt-C    Copy to cursor
Alt-M    Move to cursor
Alt-D    Delete marked text

Lines go below the current line.
Blocks start at the cursor.

Command equivalents
  mark copy       mark move
  mark delete     mark clear
  mark upper      mark lower""")),
    (("Locate and change", """/text        Find, ignoring case
l /text/e    Match exact case
l /text/s    Match a whole word
Ctrl-F       Repeat last find

c /old/new/     Replace once
c /old/new/*    Replace to EOF

Search from the cursor. Use top
before a whole-file change.
bottom goes to the last line."""),
     ("cREXX filters", """Use upper to capitalise the current
line or marked text.

To run your own filter, enter
  macro path/to/filter.rexx

X2 macros use ADDRESS X.
  macro xupper
Only run trusted macros.

Undo with F9 or Ctrl-Z.""")),
]


def help_lines(page, width=79):
    paired = width >= 79
    size = 39 if paired else min(39, width)
    inner = size-4
    border = "+" + "-"*(size-2) + "+"
    rule = "|" + "-"*(size-2) + "|"

    def panel(side, topic):
        title,body = topic
        label = f"help {page}{side}"
        name = "nx2 - Terminal Editor" if inner >= 30 else "nx2"
        header = name.ljust(inner-len(label)) + label
        rows = [part for line in body.splitlines()
                for part in (textwrap.wrap(line,inner) or [""])]
        rows.extend([""] * (12-len(rows)))

        def frame(line):
            return "| " + line.ljust(inner) + " |"

        return [border,frame(header),rule,frame(title),rule,
                *map(frame,rows),rule,frame("PgUp/PgDn   1-5   Esc exit"),border]

    left,right = HELP_PAGES[page-1]
    a,b = panel("a",left),panel("b",right)
    return [l+" "+r for l,r in zip(a,b)] if paired else a+[" "*size]+b


def choose_popup(screen, popup):
    items = popup["items"]
    index = popup["selected"]
    try:
        while True:
            height,width = screen.getmaxyx()
            if height<5 or width<12:
                return -1
            rows = min(height-4,popup["rows"],len(items))
            cols = min(width-4,max(24,popup["cols"]))
            box = c.newwin(rows+4,cols+4,(height-rows-4)//2,(width-cols-4)//2)
            box.keypad(True)
            box.bkgd(" ",DATA)
            box.box()
            box.addstr(1,2,clip(popup["title"],0,cols),STATUS)
            first = max(0,min(index-rows//2,len(items)-rows))
            for n in range(first,first+rows):
                label = clip(items[n],0,cols)
                box.addstr(2+n-first,2,label+" "*(cols-cells(label)),MARK if n==index else DATA)
            box.addstr(rows+2,2,clip("Enter select  Esc cancel",0,cols),COMMAND)
            box.move(2+index-first,1)
            key = box.get_wch()
            if key=="\x1b":
                return -1
            if key in ("\r","\n",c.KEY_ENTER):
                return index
            delta = {c.KEY_UP:-1,c.KEY_DOWN:1,c.KEY_PPAGE:-rows,c.KEY_NPAGE:rows,
                     c.KEY_HOME:-len(items),c.KEY_END:len(items)}.get(key,0)
            index = min(len(items)-1,max(0,index+delta))
    finally:
        screen.touchwin()
        screen.refresh()


def invoke_interactive(args,cwd,data,screen):
    request = Path(cwd)/"popup.json"
    with subprocess.Popen(args,cwd=cwd,stdin=subprocess.PIPE,stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE,env=dict(os.environ,NEPM_POPUP="1")) as proc:
        try:
            deadline = time.monotonic()+30
            while True:
                try:
                    out,err = proc.communicate(data,timeout=.05)
                    break
                except subprocess.TimeoutExpired:
                    data = None
                    if request.exists():
                        popup = json.loads(request.read_text())
                        request.unlink()
                        choice = choose_popup(screen,popup)
                        temp = Path(cwd)/"selection.tmp"
                        temp.write_text(str(choice))
                        temp.replace(Path(cwd)/"selection")
                        deadline = time.monotonic()+30
                    elif time.monotonic()>deadline:
                        raise ValueError("X macro timed out")
        except BaseException:
            proc.kill()
            raise
    if proc.returncode:
        raise ValueError((err or out).decode(errors="replace").strip() or "X macro failed")
    return out.decode()


def invoke(args, cwd, data=b""):
    result = subprocess.run(args, cwd=cwd, input=data, capture_output=True, timeout=30)
    if result.returncode:
        raise ValueError((result.stderr or result.stdout).decode(errors="replace").strip()
                         or f"{args[0]} failed")
    return result.stdout.decode().rstrip("\r\n")


def transform(name, text):
    with tempfile.TemporaryDirectory() as tmp:
        binary = BUILD / "upper.rxbin"
        if name != "upper":
            path = Path(name).expanduser()
            if path.suffix.lower() != ".rexx":
                raise ValueError("Expected macro path.rexx")
            Path(tmp, "filter.rexx").write_bytes(path.read_bytes())
            invoke(["rxc", "filter.rexx"], tmp)
            invoke(["rxas", "filter.rxas"], tmp)
            binary = Path(tmp, "filter.rxbin")
        result = invoke(["rxvm", binary], tmp, (text.encode().hex().upper()+"\n").encode())
        if not re.fullmatch(r"(?:[a-fA-F0-9]{2})*", result):
            raise ValueError("Macro did not return hex-encoded text")
        return bytes.fromhex(result).decode()


class Buffer:
    def __init__(self, path=None):
        self.path = path
        self.syntax = None
        self.colours = True
        self.saved_path = path
        self.original = path.read_bytes() if path and path.exists() else None
        data = self.original or b""
        if b"\0" in data:
            raise ValueError("Binary file")
        self.eol = "\r\n" if b"\r\n" in data else "\n"
        text = data.decode().replace(self.eol, "\n")
        if "\r" in text:
            raise ValueError("Mixed or unsupported line endings")
        self.lines = text.split("\n")
        self.row = self.col = self.top = self.left = 0
        self.mark = None
        self.undo, self.redo = [], []
        self.version = self.saved = self.sequence = 0

    @property
    def dirty(self):
        return self.version != self.saved or self.path != self.saved_path

    @property
    def line(self):
        return self.lines[self.row]

    def move(self, row, col):
        self.row = max(0, min(len(self.lines)-1, row))
        self.col = max(0, min(len(self.line), col))

    def region(self):
        if not self.mark:
            return self.row,self.row+1
        kind,start,end = self.mark
        a,b = start[0],self.row if kind=="live" else end[0]
        return min(a,b),max(a,b)+1

    def columns(self):
        if self.mark and self.mark[0]=="block":
            a,b = self.mark[1][1],self.mark[2][1]
            return min(a,b),max(a,b)+1

    def put_region(self, result):
        lo,hi = self.region()
        if self.columns():
            left,right = self.columns()
            if len(result) != hi-lo:
                raise ValueError("A block replacement must keep the same line count")
            result = [s[:left]+r+s[right:] for s,r in zip(self.lines[lo:hi],result)]
        self.replace(lo,hi,result,lo,self.col)

    def snapshot(self):
        return self.lines[:], self.row, self.col, self.version

    def restore(self, source, dest):
        if source:
            dest.append(self.snapshot())
            self.lines, self.row, self.col, self.version = source.pop()
            self.mark = None

    def replace(self, start, end, lines, row, col, merge=False):
        if not merge:
            self.undo.append(self.snapshot())
            del self.undo[:-150]
        self.redo.clear()
        self.sequence += 1
        self.version = self.sequence
        self.lines[start:end] = lines
        if not self.lines:
            self.lines.append("")
        self.mark = None
        self.move(row, col)

    def type(self, key, overwrite, merge=False):
        y, x = self.row, self.col
        a, b = self.line[:x], self.line[x:]
        if key in (c.KEY_BACKSPACE, "\x7f", "\b"):
            if x:
                self.replace(y,y+1,[a[:-1]+b],y,x-1)
            elif y:
                prev = self.lines[y-1]
                self.replace(y-1,y+1,[prev+b],y-1,len(prev))
        elif key == c.KEY_DC:
            if b:
                self.replace(y,y+1,[a+b[1:]],y,x)
            elif y+1 < len(self.lines):
                self.replace(y,y+2,[a+self.lines[y+1]],y,x)
        elif key in ("\r","\n",c.KEY_ENTER):
            self.replace(y,y+1,[a,b],y+1,0)
        elif key == "\t":
            self.replace(y,y+1,[a+"  "+b],y,x+2)
        elif isinstance(key,str) and key.isprintable():
            self.replace(y,y+1,[a+key+b[int(overwrite):]],y,x+1,merge)

    def save(self, path):
        if not path:
            raise ValueError("Use s filename")
        current = path.read_bytes() if path.exists() else None
        if current != (self.original if path == self.saved_path else None):
            raise ValueError("File exists or changed on disk. Save under another name.")
        data = self.eol.join(self.lines).encode()
        with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
            tmp = Path(f.name)
            try:
                f.write(data)
                f.flush()
                if current is not None:
                    tmp.chmod(stat.S_IMODE(path.stat().st_mode))
                os.replace(tmp,path)
            finally:
                tmp.unlink(missing_ok=True)
        self.saved_path = self.path = path
        self.original, self.saved = data, self.version

    def locate(self, arg, change):
        if not arg:
            raise ValueError("Use l /text/ or c /old/new/*")
        fields = arg[1:].split(arg[0])
        if len(fields) < 1+int(change) or not fields[0]:
            raise ValueError("Missing search or replacement")
        flags = fields[1+int(change):]
        options = flags[0].strip().lower() if flags else ""
        if len(flags)>1 or set(options)-set("ce*fls"):
            raise ValueError("Supported options are c, e, f, l, s and *")
        expr = re.escape(fields[0])
        if "s" in options:
            expr = r"\b"+expr+r"\b"
        expr = ("^" if "f" in options else "")+expr+("$" if "l" in options else "")
        pattern = re.compile(expr, re.M | (0 if "e" in options else re.I))
        text = "\n".join(self.lines)
        pos = sum(len(s)+1 for s in self.lines[:self.row])+self.col
        match = pattern.search(text,pos)
        if not match and not change:
            match = pattern.search(text)
        if not match:
            raise ValueError("No match")
        start = match.start()
        y = text.count("\n",0,start)
        x = start - text.rfind("\n",0,start) - 1
        if change:
            tail,count = pattern.subn(lambda _: fields[1],text[start:],count=0 if "*" in options else 1)
            self.replace(0,len(self.lines),(text[:start]+tail).split("\n"),y,x+len(fields[1]))
            return f"{count} changed"
        self.move(y,x+len(fields[0]))
        return f"Found at {y+1}:{x+1}"


class Editor:
    def __init__(self, paths):
        self.buffers = []
        self.index = 0
        for path in paths or [None]:
            self.open(path)
        self.index = 0
        self.last_find = None
        self.typing = None
        self.confirm = False
        self.clip = []
        self.history = []
        self.cmd = None
        self.message = "Esc for commands   F1 for help"
        self.help = self.help_scroll = 0
        self.overwrite = False

    def open(self, name):
        path = Path(name).expanduser().resolve() if name else None
        for i,buf in enumerate(self.buffers):
            if path and buf.path == path:
                self.index = i
                return
        self.buffers.append(Buffer(path))
        self.index = len(self.buffers)-1

    @property
    def buf(self):
        return self.buffers[self.index]

    def prompt(self, initial=""):
        self.cmd = initial
        self.pos = len(initial)
        self.hist = len(self.history)

    def mark_command(self, arg):
        b = self.buf
        action, _, opt = arg.lower().partition(" ")
        action = action or "line"
        if action == "clear":
            b.mark = None
            return
        if action in ("line","block"):
            if opt not in ("","extend"):
                raise ValueError("Expected EXTEND")
            start = end = (b.row,b.col)
            if b.mark:
                kind,anchor,point = b.mark
                if kind == action and (anchor == point or opt):
                    start = anchor
            for other in self.buffers:
                other.mark = None
            b.mark = (action,start,end)
            return
        if not b.mark:
            raise ValueError("No marked text")
        lo,hi = b.region()
        block = b.columns()
        lines = b.lines[:]
        selected = lines[lo:hi]
        if block:
            left,right = block
            selected = [s[left:right] for s in selected]
        if action in ("upper","lower","delete"):
            if action == "delete":
                result = [""]*len(selected) if block else []
            else:
                result = [getattr(s,action)() for s in selected]
            b.put_region(result)
            return
        if action not in ("copy","move"):
            raise ValueError("Unknown MARK option")
        y,x = b.row,b.col
        if block:
            if action == "move":
                if y < hi and y+len(selected)>lo:
                    raise ValueError("Move the block to different rows")
                for i in range(lo,hi):
                    lines[i] = lines[i][:left]+lines[i][right:]
            for i,s in enumerate(selected,y):
                if i == len(lines):
                    lines.append("")
                lines[i] = lines[i][:x].ljust(x)+s.ljust(right-left)+lines[i][x:]
            endcol = x+right-left-1
        else:
            y += 1
            if action == "move":
                if lo < y < hi:
                    raise ValueError("Destination inside mark")
                del lines[lo:hi]
                if y >= hi:
                    y -= hi-lo
            lines[y:y] = selected
            endcol = x
        b.replace(0,len(b.lines),lines,y,x)
        b.mark = ("block" if block else "line",(y,x),(y+len(selected)-1,endcol))

    def run_x(self,spec):
        b = self.buf
        path,_,params = spec.partition(" ")
        if "/" in path and not Path(path).is_absolute():
            if spec.lower().endswith(".x") and Path(spec).expanduser().is_file():
                spec = str(Path(spec).expanduser().resolve())
            else:
                spec = str(Path(path).expanduser().resolve())+" "+params
        state = dict(spec=spec,filename=str(b.path or ""),text="\n".join(b.lines),
                     row=b.row,col=b.col)
        if b.mark:
            lo,hi = b.region()
            columns = b.columns()
            state["mark"] = [lo,hi-1,columns[0] if columns else None,
                             columns[1]-1 if columns else None]
        tools = Path(shutil.which("rxvm") or "rxvm").absolute().parent
        with tempfile.TemporaryDirectory() as tmp:
            args = [sys.executable,ROOT/"xhost.py",ROOT,tools,BUILD/"xhost.rxbin"]
            data = json.dumps(state).encode()
            if hasattr(self,"screen"):
                reply = invoke_interactive(args,tmp,data,self.screen)
            else:
                reply = invoke(args,tmp,data)
        edit = json.loads(reply)
        lines = edit["text"].split("\n")
        if lines != b.lines:
            b.replace(0,len(b.lines),lines,edit["row"],edit["col"])
        else:
            b.move(edit["row"],edit["col"])
        b.mark = None
        if edit["mark"]:
            a,z,l,r = edit["mark"]
            b.mark = ("line" if l is None else "block",(a,l or 0),(z,r or 0))
        self.message = edit["message"]

    def execute(self, request):
        b = self.buf
        op, _, arg = request.strip().partition(" ")
        op = op.lower()
        arg = arg.lstrip()
        lo, hi = b.region()
        self.typing = None
        if op in ("repfind","repeat_find") or (op=="find" and arg.lower()=="repeat"):
            if not self.last_find:
                return self.prompt("l /")
            op,arg = "l",self.last_find
        if request.startswith("/"):
            op,arg = "l",request
        if op in ("next_file","previous_file","previous"):
            op = "next" if op=="next_file" else "prev"
            request = op
        if op.isdecimal():
            op,arg = "line",op
        if op in ("e","edit","s","save","q","quit","new","next","prev","n","p","g","goto","find","macro","upper"):
            reply = invoke(["rxvm",BUILD/"nepm.rxbin","-a",request.strip()],ROOT)
            op,_,rest = reply.partition(" ")
            if op != "save":
                arg = rest
        if op in ("open","new"):
            if op == "open" and not arg:
                return self.prompt("e ")
            self.open(arg)
        elif op in ("rename","name"):
            if not arg:
                return self.prompt("name "+str(b.path or ""))
            path = Path(arg).expanduser().resolve()
            if any(other is not b and other.path == path for other in self.buffers):
                raise ValueError("Already open in another buffer")
            b.path = path
        elif op in ("save","file","f"):
            eol = b.eol
            if arg.upper() in ("-LF","-CRLF"):
                eol = "\n" if arg.upper()=="-LF" else "\r\n"
                arg = ""
            elif arg.startswith("-"):
                raise ValueError("Supported save options: -LF and -CRLF")
            if not arg and not b.path:
                return self.prompt(op+" ")
            path = Path(arg).expanduser().resolve() if arg else b.path
            if any(other is not b and other.path == path for other in self.buffers):
                raise ValueError("Already open in another buffer")
            previous = b.eol
            b.eol = eol
            try:
                b.save(path)
            except (OSError,ValueError):
                b.eol = previous
                raise
            self.message = "Saved " + str(path)
            if op != "save":
                self.execute("close")
        elif op in ("close","q!"):
            if b.dirty and op != "q!":
                self.confirm = True
                self.message = "Throw away changes?  Y discard   N cancel   W write"
                return
            self.buffers.pop(self.index)
            self.index %= max(1,len(self.buffers))
        elif op in ("next","prev"):
            self.index = (self.index+(1 if op=="next" else -1)) % len(self.buffers)
        elif op in ("top","bottom","line"):
            n = 1 if op=="top" else len(b.lines) if op=="bottom" else int(arg)
            if not 1 <= n <= len(b.lines):
                raise ValueError("Line outside file")
            b.move(n-1,0)
        elif op in ("l","locate","find","change","c"):
            change = op in ("change","c")
            if not change:
                self.last_find = arg = "/"+arg+"/c" if op=="find" else arg
            self.message = b.locate(arg,change)
        elif op == "mark":
            self.mark_command(arg)
        elif op == "splitjoin":
            self.execute("join" if b.col==len(b.line) else "split")
        elif op == "split":
            b.type("\n",False)
        elif op == "join":
            if b.row+1 < len(b.lines):
                y = b.row
                sep = "" if b.col==len(b.line) else " "
                b.replace(y,y+2,[b.line+sep+b.lines[y+1]],y,b.col)
        elif op in ("copy","cut","delete"):
            if b.columns():
                if op != "delete":
                    left,right = b.columns()
                    self.clip = [line[left:right] for line in b.lines[lo:hi]]
                if op != "copy":
                    self.mark_command("delete")
                return
            if op != "delete":
                self.clip = b.lines[lo:hi]
            b.mark = None
            if op != "copy":
                b.replace(lo,hi,[],lo,0)
        elif op == "paste" and self.clip:
            b.replace(b.row,b.row,self.clip,b.row,0)
        elif op == "undo":
            b.restore(b.undo,b.redo)
        elif op == "redo":
            b.restore(b.redo,b.undo)
        elif op == "macro" and arg != "upper" and not arg.lower().endswith(".rexx"):
            self.run_x(arg)
        elif op == "macro":
            selected = b.lines[lo:hi]
            if b.columns():
                left,right = b.columns()
                selected = [s[left:right] for s in selected]
            result = transform(arg,"\n".join(selected))
            b.put_region(result.split("\n"))
        elif op == "syntax":
            if arg.lower() not in ("on","off","reload",""):
                raise ValueError("Use syntax on, off or reload")
            b.colours = arg.lower()!="off" if arg else not b.colours
            b.syntax = None
            self.message = "Syntax colours "+("on" if b.colours else "off")
        elif op == "help":
            if arg and arg not in {str(i) for i in range(1,len(HELP_PAGES)+1)}:
                raise ValueError("Choose help page 1 to 5")
            self.help = int(arg or 1)
            self.help_scroll = 0
        elif op and re.fullmatch(r"[a-z0-9_]+",op) and any(
                (folder/(op+".x")).is_file() for folder in (ROOT/"xmacros",ROOT/"macros",ROOT/"orig"/"xmacros")):
            self.run_x(request.strip())
        elif op:
            raise ValueError("Clipboard empty" if op=="paste" else "Unknown command: "+op)

    def key(self,k,height):
        if not isinstance(k,str) or not k.isprintable():
            self.typing = None
        if self.help:
            page = self.help
            if k in ("\x1b",c.KEY_F1,c.KEY_F3,"q","Q"):
                page = 0
            elif k in (c.KEY_HOME,"1","2","3","4","5"):
                page = 1 if k==c.KEY_HOME else int(k)
            elif k in (c.KEY_NPAGE,c.KEY_F8,c.KEY_RIGHT," "):
                page = min(len(HELP_PAGES),page+1)
            elif k in (c.KEY_PPAGE,c.KEY_F7,c.KEY_LEFT):
                page = max(1,page-1)
            elif k in (c.KEY_UP,c.KEY_DOWN):
                self.help_scroll = max(0,self.help_scroll + (1 if k==c.KEY_DOWN else -1))
                return
            else:
                return
            self.help,self.help_scroll = page,0
            return
        if self.confirm:
            self.confirm = False
            if k in ("y","Y"):
                self.execute("q!")
            elif k in ("w","W"):
                self.execute("file")
            return
        if k == "\x1b":
            if self.cmd is None:
                self.prompt()
            else:
                self.cmd = None
            return
        if self.cmd is not None:
            s,i = self.cmd,self.pos
            if k in ("\n","\r",c.KEY_ENTER):
                self.cmd = None
                if s.strip():
                    self.history.append(s)
                    self.execute(s)
                else:
                    self.buf.move(self.buf.top,0)
            elif k in (c.KEY_UP,c.KEY_DOWN):
                self.hist = max(0,min(len(self.history),self.hist+(1 if k==c.KEY_DOWN else -1)))
                self.cmd = (self.history+[""])[self.hist]
                self.pos = len(self.cmd)
            elif k in (c.KEY_LEFT,c.KEY_RIGHT):
                self.pos = max(0,min(len(s),i+(1 if k==c.KEY_RIGHT else -1)))
            elif k in (c.KEY_HOME,c.KEY_END):
                self.pos = 0 if k==c.KEY_HOME else len(s)
            elif k in (c.KEY_BACKSPACE,"\x7f","\b") and i:
                self.cmd,self.pos = s[:i-1]+s[i:],i-1
            elif k == c.KEY_DC:
                self.cmd = s[:i]+s[i+1:]
            elif isinstance(k,str) and k.isprintable():
                self.cmd,self.pos = s[:i]+k+s[i:],i+1
            return
        b = self.buf
        if k in (c.KEY_F7,c.KEY_F8):
            k = c.KEY_PPAGE if k == c.KEY_F7 else c.KEY_NPAGE
        keys = {c.KEY_F1:"help",c.KEY_F2:"splitjoin",
                c.KEY_F3:"q",c.KEY_F4:"save",c.KEY_F5:"rename",c.KEY_F6:"e",
                c.KEY_F9:"undo",c.KEY_F10:"redo",c.KEY_F11:"prev",c.KEY_F12:"next",
                "\x13":"s","\x11":"q","\x1a":"undo","\x19":"redo","\x04":"delete",
                "\x03":"copy","\x18":"cut","\x16":"paste"}
        if k in keys:
            self.execute(keys[k])
        elif k == "\x06":
            self.execute("repfind")
        elif k == "\x0b":
            b.mark = None if b.mark else ("live",(b.row,0),(b.row,0))
        elif k in ("\r",c.KEY_ENTER):
            if b.row+1 < len(b.lines):
                b.move(b.row+1,0)
            else:
                b.replace(b.row+1,b.row+1,[""],b.row+1,0)
        elif k == "\n":
            b.replace(b.row+1,b.row+1,[""],b.row+1,0)
        elif k == c.KEY_IC:
            self.overwrite = not self.overwrite
        elif k in (c.KEY_UP,c.KEY_DOWN,c.KEY_PPAGE,c.KEY_NPAGE):
            delta = {c.KEY_UP:-1,c.KEY_DOWN:1,c.KEY_PPAGE:-height,c.KEY_NPAGE:height}
            dest = b.row+delta[k]
            if k == c.KEY_NPAGE:
                b.top = min(len(b.lines)-1,b.row if b.row>b.top else dest)
                dest = b.top
            elif k == c.KEY_PPAGE:
                if b.row < b.top+height-1:
                    dest = b.row
                b.top = max(0,dest-height+1)
            b.move(dest,b.col)
        elif k in (c.KEY_LEFT,c.KEY_RIGHT,c.KEY_HOME,c.KEY_END):
            if k == c.KEY_HOME and not b.col:
                return b.move(b.row-1,0)
            if k == c.KEY_END and b.col==len(b.line):
                return b.move(b.row+1,sys.maxsize)
            b.move(b.row,{c.KEY_LEFT:b.col-1,c.KEY_RIGHT:b.col+1,c.KEY_HOME:0,c.KEY_END:len(b.line)}[k])
        else:
            token = (b,b.row) if isinstance(k,str) and k.isprintable() else None
            b.type(k,self.overwrite,merge=token is not None and self.typing == token)
            self.typing = token

    def draw(self,w):
        w.erase()
        h,width = w.getmaxyx()
        def put(y,x,s,style=0):
            if y>=h or x>=width-1:
                return
            try:
                w.addstr(y,x,clip(s,0,width-1-x),style)
            except c.error:
                pass
        if h<6 or width<32:
            put(0,0,"Enlarge terminal")
            return
        if self.help:
            lines = help_lines(self.help,width-1)
            height = h-1
            self.help_scroll = min(self.help_scroll,max(0,len(lines)-height))
            top = max(0,(height-len(lines))//2)
            left = (width-len(lines[0]))//2
            for i,line in enumerate(lines[self.help_scroll:self.help_scroll+height]):
                put(top+i,left,line,HELP_LINE)
            nav = "1-5 Page  Home Index  Esc Exit"
            if len(lines)>height:
                nav = "Up/Down Scroll  1-5  Esc Exit"
            if width >= 64:
                nav = f"Help {self.help}/{len(HELP_PAGES)}   PgUp/PgDn   " + nav
            put(h-1,0,nav.center(width-1),STATUS)
            w.move(h-1,0)
            return
        b = self.buf
        height = h-4
        gutter = max(5,len(str(len(b.lines))))+2
        area = width-gutter-1
        b.top = min(b.row,max(b.top,b.row-height+1))
        x = cells(b.line[:b.col].expandtabs(8))
        b.left = min(x,max(b.left,x-area+1))
        title = f" nx2  {self.index+1}/{len(self.buffers)}  {'*' if b.dirty else ' '}{b.path or 'Untitled'}"
        pos = f" {b.row+1}:{b.col+1}  {'OVR' if self.overwrite else 'INS'} "
        put(0,0,title.ljust(width),STATUS)
        put(0,width-len(pos)-1,pos,STATUS)
        lo,hi = b.region()
        if b.colours and (b.syntax is None or b.syntax.path!=b.path):
            b.syntax = Syntax(b.path)
        styles = b.syntax.scan(b.lines,b.version) if b.colours else {}
        if b.colours and b.syntax.status:
            badge = "EPM fallback" if b.syntax.status<0 else "DSLSH"
            if b.syntax.status==1 and not b.syntax.parsed:
                badge += "…"
            if width>55:
                put(0,width-len(pos)-len(badge)-3," "+badge+" ",STATUS)
        for i,line in enumerate(b.lines[b.top:b.top+height],b.top):
            y = i-b.top+1
            marked = b.mark is not None and lo<=i<hi
            style = MARK if marked and not b.columns() else DATA
            put(y,0,f"{i+1:>{gutter-2}} │",SHOW if i==b.row else STATUS)
            visible = clip(line.expandtabs(8),b.left,area)
            put(y,gutter,visible.ljust(area),style)
            if marked and b.columns():
                left,right = b.columns()
                start = max(0,cells(line[:left].expandtabs(8))-b.left)
                end = cells(line[:right].expandtabs(8))-b.left
                if end > start:
                    put(y,gutter+start,clip(visible,start,end-start),MARK)
            if not marked:
                for start,end,bg,fg in styles.get(i,()):
                    x1 = cells(line[:start].expandtabs(8))-b.left
                    if x1>=area:
                        break
                    x2 = cells(line[:end].expandtabs(8))-b.left
                    if x2>0:
                        left = max(0,x1)
                        put(y,gutter+left,clip(visible,left,x2-left),syntax_colour(bg,fg))
        put(h-3,0,self.message,MESSAGE)
        w.hline(h-2,0," ",width,COMMAND)
        put(h-2,0,"===> ",COMMAND)
        put(h-1,0," F1 Help  F2 Split/Join  F3 Quit  F4 Save  F9 Undo  F10 Redo  F11/12 Ring  Esc Cmd ".ljust(width),HELP_LINE)
        if self.cmd is None:
            w.move(b.row-b.top+1,gutter+x-b.left)
        else:
            offset = cells(self.cmd[:self.pos])
            shift = max(0,offset-width+7)
            put(h-2,5,clip(self.cmd,shift,width-6),COMMAND)
            w.move(h-2,5+offset-shift)

    def loop(self,w):
        self.screen = w
        c.raw()
        c.nonl()
        w.keypad(True)
        if hasattr(c,"set_escdelay"):
            c.set_escdelay(70)
        setup_colours(w)
        while self.buffers:
            self.draw(w)
            pending = not self.help and self.buf.syntax and self.buf.syntax.status==1
            w.timeout(80 if pending else -1)
            try:
                k = w.get_wch()
            except c.error:
                if pending:
                    continue
                raise
            if k==c.KEY_RESIZE:
                continue
            self.message = ""
            try:
                if k == "\x1b":
                    self.typing = None
                if k == "\x1b" and self.cmd is None and not self.confirm and not self.help:
                    w.timeout(35)
                    try:
                        following = w.get_wch()
                    except c.error:
                        following = None
                    finally:
                        w.timeout(-1)
                    alt = {"l":"line","b":"block","u":"clear","c":"copy","d":"delete","m":"move"}
                    if following in alt:
                        self.mark_command(alt[following])
                        continue
                    if following is not None:
                        c.unget_wch(following)
                self.key(k,max(1,w.getmaxyx()[0]-4))
            except (OSError,ValueError,subprocess.SubprocessError) as err:
                self.message = str(err).replace("\n"," ")


class Span(ct.Structure):
    _fields_ = [("start",ct.c_size_t),("length",ct.c_size_t),
                ("bg",ct.c_int),("fg",ct.c_int)]


@functools.lru_cache(maxsize=1)
def keyword_library():
    lib = ct.CDLL(str(BUILD/"keywords.dylib"))
    lib.keywords_open.argtypes = [ct.c_char_p,ct.c_char_p]
    lib.keywords_open.restype = ct.c_void_p
    lib.keywords_status.argtypes = [ct.c_void_p]
    lib.keywords_status.restype = ct.c_int
    lib.keywords_close.argtypes = [ct.c_void_p]
    lib.keywords_close.restype = None
    lib.keywords_scan.argtypes = [ct.c_void_p,ct.c_char_p,ct.c_size_t,ct.c_int,ct.POINTER(ct.c_size_t)]
    lib.keywords_scan.restype = ct.POINTER(Span)
    return lib


class Syntax:
    def __init__(self,path,root=ROOT):
        self.path = path
        self.lib = keyword_library()
        self.handle = self.lib.keywords_open(os.fsencode(root),os.fsencode(path.name if path else ""))
        self.cleanup = weakref.finalize(self,self.lib.keywords_close,self.handle)
        self.version = None
        self.rows = {}

        self.status = 0
        self.parsed = False

    def scan(self,lines,version):
        if not self.handle:
            return self.rows
        if self.version == version and (self.status!=1 or self.lib.keywords_status(self.handle)==1):
            return self.rows
        self.version = version
        self.rows = {}
        data = "\n".join(lines).encode()
        count = ct.c_size_t()
        spans = self.lib.keywords_scan(self.handle,data,len(data),0,ct.byref(count))
        self.status = self.lib.keywords_status(self.handle)
        self.parsed |= self.status == 2
        row = base = 0
        for index in range(count.value):
            span = spans[index]
            stop = span.start+span.length
            while row<len(lines) and base+len(lines[row])<=span.start:
                base += len(lines[row])+1
                row += 1
            while row<len(lines) and base<stop:
                start = max(span.start-base,0)
                end = min(stop-base,len(lines[row]))
                if start<end:
                    self.rows.setdefault(row,[]).append((start,end,span.bg,span.fg))
                if stop<=base+len(lines[row]):
                    break
                base += len(lines[row])+1
                row += 1
        return self.rows


# PC palette indices mapped to ANSI. Keep dark inks legible on TC blue.
PC = (0,4,2,6,1,5,3,7,8,12,10,14,9,13,11,15)
syntax_pairs = {}


def syntax_colour(bg,fg):
    if not c.has_colors() or c.COLORS<8 or c.COLOR_PAIRS<8:
        return c.A_REVERSE if bg>=0 else c.A_BOLD
    if bg<0 and fg in (0,1,2,3,4,5,6):
        fg += 8
    ink = 15 if fg<0 else PC[fg]
    paper = (18 if c.COLORS>=256 else c.COLOR_BLUE) if bg<0 else PC[bg]
    # Use fixed light green (#87ff87) and cyan (#00ffff) on the xterm cube.
    if c.COLORS >= 256:
        if fg == 10:
            ink = 120
        elif fg == 11:
            ink = 51
    bold = c.A_BOLD if 8<=ink<16 else 0
    pair = (ink%c.COLORS,paper%c.COLORS)
    if pair not in syntax_pairs:
        index = 7+len(syntax_pairs)
        if index>=min(256,c.COLOR_PAIRS):
            return DATA
        c.init_pair(index,*pair)
        syntax_pairs[pair] = c.color_pair(index)
    return syntax_pairs[pair] | bold


def setup_colours(w):
    # TC's tcdef.pro roles and tconaix.c palette. Use fixed xterm slots
    # instead of redefining colours shared with the user's shell.
    global DATA, HELP_LINE, MARK, COMMAND, STATUS, MESSAGE, SHOW
    if not c.has_colors() or c.COLORS < 8 or c.COLOR_PAIRS < 8:
        DATA = HELP_LINE = 0
        MARK = COMMAND = c.A_REVERSE
        STATUS = MESSAGE = SHOW = c.A_BOLD
        return
    if c.COLORS >= 256:
        blue, turquoise, grey = 18, 30, 244
    else:
        blue, turquoise = c.COLOR_BLUE, c.COLOR_CYAN
        grey = 8 if c.COLORS >= 16 else c.COLOR_BLACK
    pairs = [(c.COLOR_WHITE,blue), (c.COLOR_WHITE,grey),
             (c.COLOR_WHITE,turquoise), (c.COLOR_CYAN,blue),
             (c.COLOR_YELLOW,blue), (c.COLOR_GREEN,blue)]
    for index,(fg,bg) in enumerate(pairs,1):
        c.init_pair(index,fg,bg)
    w.bkgd(" ",c.color_pair(1))
    DATA = HELP_LINE = c.color_pair(1) | c.A_BOLD
    MARK = c.color_pair(2) | c.A_BOLD
    COMMAND = c.color_pair(3) | c.A_BOLD
    STATUS = c.color_pair(4) | c.A_BOLD
    MESSAGE = c.color_pair(5)
    SHOW = c.color_pair(6) | c.A_BOLD
    syntax_pairs.clear()


def cells(s):
    if s.isascii():
        return len(s)
    return sum(0 if unicodedata.combining(ch) else 2 if unicodedata.east_asian_width(ch) in "WF" else 1 for ch in s)


def clip(s,start,size):
    if s.isascii() and s.isprintable():
        return s[start:start+size]
    result = []
    pos = 0
    for ch in s:
        if not ch.isprintable():
            ch = "?"
        step = cells(ch)
        if pos+step>start+size:
            break
        if pos>=start:
            result.append(ch)
        elif pos+step>start:
            result.append(" ")
        pos += step
    return "".join(result)


if __name__=="__main__":
    if "--help" in sys.argv:
        print("\n\n".join("\n".join(help_lines(i)) for i in range(1,len(HELP_PAGES)+1)))
        sys.exit()
    try:
        if not all((BUILD/name).exists() for name in ("nepm.rxbin","upper.rxbin","xhost.rxbin","keywords.dylib")):
            subprocess.run([shutil.which("ninja") or "make","-C",BUILD.parent,"nx2"],check=True)
        editor = Editor(sys.argv[1:])
        c.wrapper(editor.loop)
    except (OSError,ValueError,c.error,subprocess.SubprocessError) as err:
        sys.exit(f"nx2: {err}")
