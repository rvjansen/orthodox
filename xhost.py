"""One isolated cREXX invocation. Only the returned edit is committed."""
import ctypes as c
import csv
import json
import os
from pathlib import Path
import re
import sys
import time
import subprocess


class Request(c.Structure):
    _fields_ = [("environment", c.c_char_p), ("command", c.c_char_p), ("context", c.c_void_p)]


class Response(c.Structure):
    _fields_ = [("rc", c.c_int), ("condition", c.c_char_p), ("diagnostic", c.c_char_p)]


Callback = c.CFUNCTYPE(c.c_int, c.POINTER(Request), c.POINTER(Response), c.c_void_p)


def run_classic(binary, tools, source, argument, editor):
    lib = c.CDLL(str(tools / "libcrexxsaa.dylib"))
    ptr, string, integer = c.c_void_p, c.c_char_p, c.c_int

    def api(name, *args, result=integer):
        f = getattr(lib,"crexxsaa_"+name)
        f.argtypes, f.restype = args,result
        return f

    create = api("create",string,string,c.POINTER(ptr))
    destroy = api("destroy",ptr,result=None)
    register = api("register_address_environment",ptr,string,Callback,ptr)
    select = api("set_address_environment",ptr,string)
    assign = api("address_variable_set",ptr,string,string,c.c_size_t)
    execute = api("run_rxbin",ptr,string,integer,c.POINTER(string),c.POINTER(integer))
    error = api("last_error",ptr,result=string)
    ctx = ptr()
    failures = []

    def check(code):
        if code:
            raise ValueError((error(ctx) or b"cREXX host error").decode(errors="replace"))

    def setvar(name,value):
        data = str(value).encode()
        check(assign(ctx,name.encode(),data,len(data)))

    @Callback
    def dispatch(request,response,_):
        # Never let a Python exception cross the C callback boundary.
        try:
            if not failures:
                response.contents.rc = editor.command(request.contents.command.decode(),setvar)
                return 0
        except Exception as exc:
            failures.append(str(exc))
        response.contents.rc = -6
        return 0

    if create(os.fsencode(tools),os.fsencode(tools/"library.rxbin"),c.byref(ctx)):
        raise ValueError("Cannot initialise libcrexxsaa")
    try:
        check(register(ctx,b"X",dispatch,None))
        check(select(ctx,b"X"))
        args = (string*2)(os.fsencode(source),argument.encode())
        rc = integer()
        check(execute(ctx,os.fsencode(binary),2,args,c.byref(rc)))
        if failures:
            raise ValueError(failures[0])
        if rc.value:
            raise ValueError(f"Macro exited with RC {rc.value}")
    finally:
        destroy(ctx)


class Document:
    def __init__(self,state):
        text = state["text"]
        self.eol = "\r\n" if "\r\n" in text else "\r" if "\r" in text else "\n"
        self.lines = text.split(self.eol)
        if any("\r" in line or "\n" in line for line in self.lines):
            raise ValueError("Mixed line endings")
        self.final = len(self.lines)>1 and self.lines[-1]==""
        if self.final:
            self.lines.pop()
        self.popup = None
        self.supports_menus = state.get("supportsMenus",False)
        self.menu_operations = state.get("menuOperations",[])
        self.filename = state["filename"]
        self.message = state.get("message","")
        self.depth = state.get("depth",0)
        if self.depth>5:
            raise ValueError("Too many nested macros")
        self.mark = state.get("mark")
        if "offset" in state:
            # Cocoa ranges count UTF-16 code units.
            def point(offset):
                prefix = text.encode("utf-16-le")[:2*offset].decode("utf-16-le")
                parts = prefix.split(self.eol)
                return len(parts)-1,len(parts[-1])
            self.y,self.x = point(state["offset"])
            if state["length"]:
                end = point(state["offset"]+state["length"])
                if end[0]==self.y:
                    self.mark = [self.y,self.y,self.x,end[1]-1]
                else:
                    self.mark = [self.y,end[0]-int(end[1]==0),None,None]
        else:
            self.y,self.x = state["row"],state["col"]
        if self.y==len(self.lines):
            self.lines.append("")
            self.final = False

    def output(self):
        text = self.eol.join(self.lines)+(self.eol if self.final else "")
        prefix = self.eol.join(self.lines[:self.y]+[self.lines[self.y][:self.x]])
        return dict(text=text,row=self.y,col=self.x,offset=len(prefix.encode("utf-16-le"))//2,
                    message=self.message,mark=self.mark,menuOperations=self.menu_operations)

    def extract(self,name):
        line = self.lines[self.y]
        if name=="ESCAPE":
            return ["\x1b"]
        if name=="INSERT":
            return [1]  # KEYIN always inserts.
        if name=="LASTMSG":
            return [self.message]
        if name=="CMDLINE":
            return [0]
        if name=="CURLINE":
            return [line,1,0,"",0,line[:40].encode().hex().upper(),0]
        if name=="CURSOR":
            return [self.y+1,self.x+1,1,1,0,self.y+1]
        if name=="SIZE":
            return [len(self.lines)]
        if name=="FILENAME":
            return [self.filename]
        if name=="LINETEXT":
            return self.lines
        if name in ("MARK","MARKTEXT"):
            if not self.mark:
                return []
            a,b,l,r = self.mark
            if name=="MARK":
                return [self.filename,a+1,b+1,0 if l is None else l+1,0 if r is None else r+1,1,0]
            rows = self.lines[a:b+1]
            return rows if l is None else [s[l:r+1] for s in rows]
        raise ValueError("Unsupported EXTRACT /"+name+"/")

    def show_popup(self,setvar):
        popup = self.popup
        self.popup = None
        if not popup or not popup["items"]:
            return 21
        if not os.environ.get("NEPM_POPUP"):
            raise ValueError("Popup requires an interactive editor")
        # Each invocation runs in a private directory shared with its editor.
        request = Path("popup.json")
        answer = Path("selection")
        staging = Path("popup.tmp")
        staging.write_text(json.dumps(popup))
        staging.replace(request)
        parent = os.getppid()
        while not answer.exists():
            if os.getppid()!=parent:
                raise ValueError("Editor closed during popup")
            time.sleep(.04)
        index = int(answer.read_text())
        answer.unlink()
        if setvar:
            setvar("WINWAIT.0",1)
            setvar("WINWAIT.1","ESCAPE" if index==-1 else "ENTER")
        if index==-1:
            return 17
        if not 0<=index<len(self.actions):
            raise ValueError("Invalid popup selection")
        action = self.actions[index]
        if action.strip():
            self.command(action,setvar)
        return 0

    def command(self,text,setvar):
        op,_,arg = text.lstrip().partition(" ")
        op = op.upper()
        if op=="COMMAND":
            return self.command(arg,setvar)
        line = self.lines[self.y]
        if op in ("BUILDSUBMENU","BUILDMENUITEM","SHOWMENU"):
            if not self.supports_menus:
                raise ValueError("Menu commands require the nepm app")
            fields = next(csv.reader([arg],skipinitialspace=True,strict=True))
            self.menu_operations.append([op.lower(),*[value.strip() for value in fields]])
        elif op=="WINCLEAR" or (op=="WINDOW" and arg.strip().upper()=="_RESET"):
            self.popup = None
        elif op=="WINDOW":
            fields = arg.split(None,3)
            if len(fields)<3 or not all(n.isdecimal() and int(n)>0 for n in fields[:3]):
                return -6
            rows,cols,self.capacity = map(int,fields[:3])
            self.popup = dict(title=fields[3] if len(fields)>3 else "",rows=min(rows,1000),
                              cols=min(cols,1000),items=[],selected=0)
            self.actions = []
        elif op=="WINLINE":
            if not self.popup:
                return 21
            if len(self.actions)>=self.capacity:
                return -6
            # Protect doubled backslashes before splitting the literal \n delimiter.
            label,_,action = arg.replace("\\\\","\0").partition("\\n")
            label = re.sub(r"\x1b[BEST]","",label.replace("\0","\\"))
            self.popup["items"].append(label.rstrip())
            self.actions.append(action.replace("\0","\\"))
        elif op=="WINSELECT":
            if not self.popup:
                return 21
            if arg.strip() and not arg.strip().isdigit():
                return -6
            n = int(arg.strip() or len(self.actions))
            self.popup["selected"] = max(0,min(n,len(self.actions))-1)
        elif op=="WINWAIT":
            if arg.strip():
                raise ValueError("WINWAIT GETKEY is unsupported")
            return self.show_popup(setvar)
        elif op=="SETRESULT":
            if setvar:
                setvar("RESULT",arg)
        elif op=="REFRESH":
            return 0
        elif op=="EXTRACT":
            name = arg.strip().strip("/").upper()
            match = re.fullmatch(r"LINE(?:\s+(\d+))?",name)
            if match:
                name = "LINE"
                row = int(match[1])-1 if match[1] else self.y
                if not 0<=row<len(self.lines):
                    return -6
                line = self.lines[row]
                values = [line,1,0,"",0,line[:40].encode().hex().upper(),0]
            else:
                values = self.extract(name)
            for i,v in enumerate([len(values),*values]):
                setvar(f"{name}.{i}",v)
        elif op=="MACRO":
            # Use a fresh VM for nested invocations. The SAA callback is not reentrant.
            state = self.output()
            state.pop("offset")
            state.update(filename=self.filename,spec=arg,depth=self.depth+1,supportsMenus=self.supports_menus)
            nested = subprocess.run([sys.executable,*sys.argv],input=json.dumps(state),
                                    capture_output=True,text=True,timeout=None if os.environ.get("NEPM_POPUP") else 20)
            if nested.returncode:
                raise ValueError(nested.stderr.strip() or "Nested X macro failed")
            reply = json.loads(nested.stdout)
            reply.pop("offset")
            state.update(reply)
            state["depth"] -= 1
            self.__init__(state)
        elif op in ("MSG","MESSAGE","EMSG"):
            self.message = arg
        elif op=="REPLACE":
            self.lines[self.y] = arg
        elif op=="DELETE" and arg.strip() in ("","1"):
            self.lines.pop(self.y)
            if not self.lines:
                self.lines = [""]
                self.final = False
            self.y = min(self.y,len(self.lines)-1)
            self.mark = None
        elif op=="INPUT":
            self.lines.insert(self.y+1,arg)
            self.mark = None
        elif op=="KEYIN":
            self.lines[self.y] = line[:self.x]+arg+line[self.x:]
            self.x += len(arg)
        elif op=="BACKSPACE":
            if self.x:
                self.lines[self.y] = line[:self.x-1]+line[self.x:]
                self.x -= 1
        elif op=="JOIN":
            if self.y+1>=len(self.lines):
                return 1
            self.lines[self.y] += (" " if self.x<len(line) else "")+self.lines.pop(self.y+1)
            self.mark = None
        elif op in ("UP","DOWN","TOP","BOTTOM"):
            delta = len(self.lines) if arg.strip()=="*" else int(arg.strip() or 1)
            dest = dict(UP=self.y-delta,DOWN=self.y+delta,TOP=0,BOTTOM=len(self.lines)-1)[op]
            self.y = min(max(0,dest),len(self.lines)-1)
            self.x = min(self.x,len(self.lines[self.y]))
            return int(dest!=self.y)
        elif op=="CURSOR":
            fields = arg.upper().split()
            if fields==["DATA"]:
                return 0
            if fields in (["EOL"],["EOL","STAY"]):
                self.x = len(line)
            elif len(fields) in (1,2):
                if len(fields)==1:
                    fields.append("+0")
                def coord(old,s):
                    return old+int(s) if s.startswith(("+","-")) else int(s)-1
                y,x = coord(self.y,fields[0]),coord(self.x,fields[1])
                if not 0<=y<len(self.lines) or x<0:
                    return -6
                self.y,self.x = y,x
            else:
                raise ValueError("Unsupported CURSOR "+arg)
        elif op=="MARK" and arg.upper() in ("CLEAR","LINE","BLOCK"):
            block = arg.upper()=="BLOCK"
            if arg.upper()=="CLEAR":
                self.mark = None
            else:
                y,x = self.y,self.x
                if self.mark:
                    a,b,l,r = self.mark
                    if a==b and l==r and block==(l is not None):
                        y,x = a,l
                self.mark = [min(y,self.y),max(y,self.y),
                             min(x,self.x) if block else None,max(x,self.x) if block else None]
        else:
            raise ValueError("Unsupported ADDRESS X command: "+op)
        self.x = min(self.x,len(self.lines[self.y]))
        return 0


def resolve(spec, root):
    # Explicit paths may contain spaces. Bare names use only editor macro roots.
    full = Path(spec).expanduser()
    if full.is_absolute() and full.is_file():
        source,argument = full,""
    else:
        name,_,argument = spec.partition(" ")
        path = Path(name).expanduser()
        if path.is_absolute():
            source = path
        elif re.fullmatch(r"[a-zA-Z0-9_]+(?:\.[xX])?",name):
            candidates = [folder/(path.stem.lower()+".x") for folder in
                          (root/"xmacros",root/"macros",root/"orig"/"xmacros")]
            source = next((f for f in candidates if f.is_file()),candidates[0])
        else:
            raise ValueError("Use a macro name or absolute .x path")
    if source.suffix.lower()!=".x" or not source.is_file():
        raise ValueError(f"X macro not found: {spec}")
    return source,argument


if __name__=="__main__":
    # Separate the JSON reply from any SAY output or VM diagnostics.
    reply = os.fdopen(os.dup(1),"w")
    os.dup2(2,1)
    try:
        settings = json.load(sys.stdin)
        root,tools,binary = map(Path,sys.argv[1:4])
        source,arg = resolve(settings["spec"],root)
        doc = Document(settings)
        run_classic(binary,tools,source,arg,doc)
        if doc.popup:
            doc.show_popup(None)
        json.dump(doc.output(),reply)
        reply.close()
    except Exception as problem:
        sys.exit(str(problem))
