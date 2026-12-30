import Foundation
#if !NEPM_HELPER
import Darwin
#endif

func xMacro(_ spec: String, text: String, range: NSRange, filename: String, visibility: String = "") throws -> XEdit {
    let doc = try XDocument(text,range,filename)
    doc.filter.mask = visibility
    try doc.run(spec)
    return doc.edit
}

func namedMacroPath(_ name: String) -> String? {
    guard name.range(of:"^[A-Za-z0-9_]+([.]([xX]|crexx))?$",options:.regularExpression) != nil else { return nil }
    let base = name.lowercased()
    let files = base.contains(".") ? [base] : [base+".x",base+".crexx"]
    for file in files {
        for dir in ["xmacros","macros","orig/xmacros"] {
            let path = projectRoot+"/"+dir+"/"+file
            if FileManager.default.fileExists(atPath:path) { return path }
        }
    }
    return nil
}

private struct Window {
    let title: String, cols: Int, capacity: Int
    var items = [String](), actions = [String](), selected = 0
}

private final class XDocument {
    let eol: String, filename: String
    var lines: [String]
    var filter = MacroFilter()
    var trailing = false
    var y = 0, x = 0
    var mark: (Int,Int,Int?,Int?)?
    var message = ""
    var menus = [[String]]()
    var choose: (XPopup) -> Int = { popup in
        Thread.isMainThread ? popup.choose() : DispatchQueue.main.sync { popup.choose() }
    }

    init(_ text: String, _ range: NSRange, _ filename: String) throws {
        self.filename = filename
        let sep = text.contains("\r\n") ? "\r\n" : text.contains("\r") ? "\r" : "\n"
        eol = sep
        lines = text.components(separatedBy:sep)
        guard !lines.contains(where: { $0.contains("\r") || $0.contains("\n") }) else {
            throw Failure("Mixed line endings")
        }
        func point(_ offset: Int) -> (Int,Int) {
            let parts = (text as NSString).substring(to:offset).components(separatedBy:sep)
            return (parts.count-1,parts.last!.unicodeScalars.count)
        }
        (y,x) = point(range.location)
        if range.length > 0 {
            let (row,col) = point(NSMaxRange(range))
            mark = row == y ? (y,y,x,col-1) : (y,row-(col == 0 ? 1 : 0),nil,nil)
        }
        if lines.last == "" && y < lines.count-1 {
            lines.removeLast()
            trailing = true
        }
    }

    var edit: XEdit {
        let prefix = lines.prefix(y).reduce(0) { $0 + $1.utf16.count + eol.utf16.count }
        let offset = prefix + String(lines[y].unicodeScalars.prefix(x)).utf16.count
        return XEdit(text:lines.joined(separator:eol)+(trailing ? eol : ""),
                     offset:offset,message:message,menuOperations:menus,visibility:filter.mask)
    }

    func extract(_ name: String, row: Int) throws -> [String] {
        switch name {
        case "ESCAPE": return ["\u{1b}"]
        case "INSERT": return ["1"]
        case "LASTMSG": return [message]
        case "CMDLINE": return ["0"]
        case "LINE","CURLINE":
            let hex = String(lines[row].unicodeScalars.prefix(40)).utf8.map { String(format:"%02X",$0) }.joined()
            return [lines[row],"1","0","","0",hex,"0"]
        case "CURSOR": return [String(y+1),String(x+1),"1","1","0",String(y+1)]
        case "SIZE": return [String(lines.count)]
        case "FILENAME": return [filename]
        case "LINETEXT": return lines
        case "MARK","MARKTEXT":
            guard let (a,b,l,r) = mark else { return [] }
            if name == "MARK" {
                return [filename,String(a+1),String(b+1),String((l ?? -1)+1),String((r ?? -1)+1),"1","0"]
            }
            guard let left = l, let right = r else { return Array(lines[a...b]) }
            return lines[a...b].map { String($0.unicodeScalars.prefix(right+1).dropFirst(left)) }
        default: throw Failure("Unsupported EXTRACT /"+name+"/")
        }
    }

    func command(_ text: String, _ depth: Int, _ window: inout Window?,
                 _ set: (String,String) -> Void) throws -> Int {
        var words = text.drop(while: { $0.isWhitespace })
        while words.prefix(8).uppercased() == "COMMAND " {
            words = words.dropFirst(8).drop(while: { $0.isWhitespace })
        }
        let op = words.prefix(while: { $0 != " " }).uppercased()
        let arg = String(words.dropFirst(op.count+1))
        let value = arg.trimmingCharacters(in:.whitespaces)
        if Paragraph.handles(op) {
            let original = edit
            let (result,point) = try Paragraph.apply(String(words),original.text,original.offset,filter.mask)
            (lines,trailing) = MacroFilter.split(result,separator:eol)
            let prefix = (result as NSString).substring(to:point).components(separatedBy:eol)
            y = min(lines.count,prefix.count)-1
            x = prefix.last!.unicodeScalars.count
            mark = nil
            return 0
        }
        if MacroFilter.verbs.contains(op.lowercased()) && !(op == "DELETE" && (value.isEmpty || value == "1")) {
            let source = edit.text
            let (rc,replacement) = try filter.execute(String(words),source,y+1,&message)
            if let replacement {
                (lines,trailing) = MacroFilter.split(replacement,separator:eol)
                y = 0
                x = 0
                mark = nil
            }
            return rc
        }
        if !filter.mask.isEmpty && ["REPLACE","DELETE","INPUT","KEYIN","BACKSPACE","JOIN"].contains(op) {
            throw Failure("RESET before editing filtered text")
        }
        let line = lines[y].unicodeScalars
        switch op {
        case "BUILDSUBMENU","BUILDMENUITEM","SHOWMENU":
            var fields = [op.lowercased()], field = "", quoted = false
            var chars = arg[...]
            while let ch = chars.popFirst() {
                if ch == "\"" {
                    if quoted && chars.first == "\"" { field.append(chars.removeFirst()) }
                    else { quoted.toggle() }
                } else if ch == "," && !quoted {
                    fields.append(field.trimmingCharacters(in:.whitespaces))
                    field = ""
                } else { field.append(ch) }
            }
            guard !quoted else { throw Failure("Unclosed menu quote") }
            menus.append(fields + [field.trimmingCharacters(in:.whitespaces)])
        case "WINCLEAR": window = nil
        case "WINDOW":
            if value.uppercased() == "_RESET" { window = nil; break }
            let f = value.split(maxSplits:3,whereSeparator: { $0.isWhitespace })
            guard f.count >= 3, let rows = Int(f[0]), let cols = Int(f[1]), let cap = Int(f[2]),
                  min(rows,cols,cap) > 0 else { return -6 }
            window = Window(title:f.count == 4 ? String(f[3]) : "",cols:min(cols,1000),capacity:cap)
        case "WINLINE":
            guard let w = window else { return 21 }
            guard w.items.count < w.capacity else { return -6 }
            let parts = arg.replacingOccurrences(of:"\\\\",with:"\0").components(separatedBy:"\\n")
            let label = parts[0].replacingOccurrences(of:"\0",with:"\\")
                .replacingOccurrences(of:"\u{1b}[BEST]|\\s+$",with:"",options:.regularExpression)
            window?.items.append(label)
            window?.actions.append(parts.dropFirst().joined(separator:"\\n").replacingOccurrences(of:"\0",with:"\\"))
        case "WINSELECT":
            guard let w = window else { return 21 }
            guard let n = value.isEmpty ? w.items.count : Int(value), n >= 0 else { return -6 }
            window?.selected = max(0,min(n,w.items.count)-1)
        case "WINWAIT":
            guard value.isEmpty else { throw Failure("WINWAIT GETKEY is unsupported") }
            guard let w = window, !w.items.isEmpty else { return 21 }
            window = nil
            let i = choose(XPopup(title:w.title,items:w.items,selected:w.selected,cols:w.cols))
            set("WINWAIT.0","1")
            set("WINWAIT.1",i < 0 ? "ESCAPE" : "ENTER")
            guard w.actions.indices.contains(i) else { return 17 }
            if !w.actions[i].isEmpty { _ = try command(w.actions[i],depth,&window,set) }
        case "SETRESULT": set("RESULT",arg)
        case "REFRESH": break
        case "EXTRACT":
            var name = value.trimmingCharacters(in:CharacterSet(charactersIn:"/")).uppercased()
            var row = y
            if name.hasPrefix("LINE ") {
                guard let n = Int(name.dropFirst(5).trimmingCharacters(in:.whitespaces)),
                      n > 0 && n <= lines.count else { return -6 }
                name = "LINE"
                row = n-1
            }
            let values = try extract(name,row:row)
            set(name+".0",String(values.count))
            for (i,v) in values.enumerated() { set(name+"."+String(i+1),v) }
        case "MACRO": try run(arg,depth+1)
        case "MSG","MESSAGE","EMSG": message = arg
        case "REPLACE": lines[y] = arg
        case "DELETE" where value == "1" || value.isEmpty:
            lines.remove(at:y)
            if lines.isEmpty { lines = [""]; trailing = false }
            y = min(y,lines.count-1)
            mark = nil
        case "INPUT":
            lines.insert(arg,at:y+1)
            mark = nil
        case "KEYIN":
            lines[y] = String(line.prefix(x))+arg+String(line.dropFirst(x))
            x += arg.unicodeScalars.count
        case "BACKSPACE":
            if x > 0 {
                lines[y] = String(line.prefix(x-1))+String(line.dropFirst(x))
                x -= 1
            }
        case "JOIN":
            guard y+1 < lines.count else { return 1 }
            let next = lines.remove(at:y+1)
            lines[y] += (x < line.count ? " " : "")+next
            mark = nil
        case "TOP": y = 0
        case "BOTTOM": y = lines.count-1
        case "UP","DOWN":
            guard let n = value == "*" ? lines.count : Int(value.isEmpty ? "1" : value),
                  n > Int.min/2 && n < Int.max/2 else { return -6 }
            let dest = y + (op == "UP" ? -n : n)
            y = min(max(0,dest),lines.count-1)
            x = min(x,lines[y].unicodeScalars.count)
            return dest == y ? 0 : 1
        case "CURSOR":
            let f = value.uppercased().split(separator:" ")
            if f == ["DATA"] { break }
            if f == ["EOL"] || f == ["EOL","STAY"] { x = line.count; break }
            func coord(_ old: Int, _ s: Substring) -> Int {
                guard let n = Int(s), n < Int.max/2 else { return -1 }
                return s.first == "+" || s.first == "-" ? old+n : n-1
            }
            guard (1...2).contains(f.count) else { return -6 }
            let row = coord(y,f[0]), col = coord(x,f.count == 2 ? f[1] : "+0")
            guard lines.indices.contains(row), col >= 0 else { return -6 }
            (y,x) = (row,col)
        case "MARK":
            let mode = value.uppercased()
            if mode == "CLEAR" { mark = nil; break }
            let block = mode == "BLOCK"
            guard block || mode == "LINE" else { return -6 }
            var row = y, col = x
            if let (a,b,l,r) = mark, a == b, l == r, block == (l != nil) {
                row = a
                col = l ?? x
            }
            mark = (min(row,y),max(row,y),block ? min(col,x) : nil,block ? max(col,x) : nil)
        default: throw Failure("Unsupported ADDRESS X command: "+op)
        }
        x = min(x,lines[y].unicodeScalars.count)
        return 0
    }

    func run(_ spec: String, _ depth: Int = 0) throws {
        guard depth <= 5 else { throw Failure("Too many nested macros") }
        let fm = FileManager.default
        func absolute(_ path: String) -> Bool {
            (path as NSString).isAbsolutePath
        }
        var path = (spec as NSString).expandingTildeInPath
        var args = ""
        if !absolute(path) || !fm.fileExists(atPath:path) {
            let name = String(spec.prefix(while: { $0 != " " }))
            args = String(spec.dropFirst(name.count+1))
            path = (name as NSString).expandingTildeInPath
            if !absolute(path) {
                guard name.range(of:"^[A-Za-z0-9_]+(\\.[xX])?$",options:.regularExpression) != nil else {
                    throw Failure("Use a macro name or absolute .x path")
                }
                let file = (name as NSString).deletingPathExtension.lowercased()+".x"
                for dir in ["xmacros","macros","orig/xmacros"] {
                    path = projectRoot+"/"+dir+"/"+file
                    if fm.fileExists(atPath:path) { break }
                }
                path = resolved
            }
        }
        guard path.lowercased().hasSuffix(".x") || path.hasSuffix(".crexx"), fm.isReadableFile(atPath:path) else {
            throw Failure("X macro not found: "+spec)
        }
        let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at:dir,withIntermediateDirectories:false)
        defer { try? fm.removeItem(at:dir) }

        // Each nested macro needs its own VM because SAA callbacks are not reentrant.
        #if NEPM_HELPER
        let failed = Failure("Lost connection to nxhost")
        let requests = Pipe(), responses = Pipe()
        let socket = responses.fileHandleForWriting
        let process = Process()
        process.currentDirectoryURL = dir
        process.executableURL = toolsDirectory.appendingPathComponent("nxhost" + executableSuffix)
        process.arguments = [toolsDirectory.appendingPathComponent("xhost.rxbin").path,path,args]
        #if !os(Windows)
        process.arguments?.append("--stdio")
        #endif
        process.standardInput = responses
        process.standardOutput = requests
        #else
        var fds = [Int32](repeating:-1,count:2)
        let failed = Failure("Lost connection to nxhost")
        guard socketpair(AF_UNIX,SOCK_STREAM,0,&fds) == 0 else { throw failed }
        let input = FileHandle(fileDescriptor:fds[1],closeOnDealloc:true)
        let socket = FileHandle(fileDescriptor:fds[0],closeOnDealloc:true)
        var yes: Int32 = 1
        guard setsockopt(fds[0],SOL_SOCKET,SO_NOSIGPIPE,&yes,4) == 0 else { throw failed }
        let process = Process()
        process.currentDirectoryURL = dir
        process.executableURL = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("nxhost")
        process.arguments = [resources.appendingPathComponent("xhost.rxbin").path,path,args,"--stdin-socket"]
        process.standardInput = input
        process.standardOutput = FileHandle.nullDevice
        #endif
        try process.run()
        defer {
            if process.isRunning { process.terminate() }
            process.waitUntilExit()
        }
        #if !NEPM_HELPER
        try input.close()
        #endif
        var window: Window?
        var buffer = Data()
        #if !NEPM_HELPER
        var chunk = [UInt8](repeating:0,count:16384)
        #endif
        while true {
            #if NEPM_HELPER
            let data = requests.fileHandleForReading.availableData
            guard !data.isEmpty else { throw failed }
            buffer.append(data)
            #else
            let count = Darwin.read(fds[0],&chunk,16384)
            if count < 0 && errno == EINTR { continue }
            guard count > 0 else { throw failed }
            buffer.append(contentsOf:chunk.prefix(count))
            #endif
            guard buffer.last == 0 else { continue }
            let payload = String(decoding:buffer.dropFirst().dropLast(),as:UTF8.self)
            switch buffer.first {
            case 68: // D, done
                process.waitUntilExit()
                guard process.terminationStatus == 0 else { throw failed }
                return
            case 69: throw Failure(payload) // E, error
            case 67: // C, command followed by variable updates and an RC
                var reply = Data()
                let rc = try command(payload,depth,&window) { key,value in
                    reply.append(contentsOf:("V"+key+"="+value+"\0").utf8)
                }
                reply.append(contentsOf:("R"+String(rc)+"\0").utf8)
                try socket.write(contentsOf:reply)
            default: throw failed
            }
            buffer.removeAll(keepingCapacity:true)
        }
    }
}

func testXHost() throws {
    func macro(_ spec: String, _ source: String, _ offset: Int = 0,
               mark: (Int,Int,Int?,Int?)? = nil, selection: Int = -1) throws -> XEdit {
        let doc = try XDocument(source,NSRange(location:offset,length:0),"demo")
        doc.mark = mark
        doc.choose = { _ in selection }
        try doc.run(spec)
        return doc.edit
    }
    let longest = try macro("longest","a\nlong\nties\nb")
    precondition(longest.offset == 2 && longest.message == "Longest line is 4 bytes long")
    for (source,expected) in [("\r\na\r\n  \r\nb\r\n","a\r\nb\r\n"),("\n\n",""),("a\n\nb","a\nb")] {
        let result = try macro("noblanks",source)
        precondition(result.text == expected)
    }
    let copy = try macro("copydown","a b\nx123\ny",6,mark:(0,2,1,2))
    precondition(copy.text == "a b\nx b3\ny b" && copy.offset == 6)
    let fill = try macro("fillblck","xab\nycd\nz",6,mark:(0,2,1,5))
    precondition(fill.text == "xababa\nycdcdc\nzababa" && fill.offset == 9)
    let picked = try macro("chooser red green blue","😀",2,selection:1)
    let cancelled = try macro("chooser red green blue","")
    precondition(picked.text == "😀green" && picked.offset == 7 && cancelled.text.isEmpty)
    let colour = try macro("colour","[]",1,selection:1)
    let escape = try macro("colour.crexx","[]",1)
    precondition(colour.text == "[green]" && escape.text == "[]" && escape.offset == 1)
    let menu = try macro("datemenu","")
    precondition(menu.menuOperations?.count == 4)
    let date = DateFormatter()
    date.locale = Locale(identifier:"en_US_POSIX")
    for (spec,format) in [("today","MM/dd/yy"),("date iso","yyyy-MM-dd"),("date","d MMM yyyy"),
                          ("date short","MM/dd/yyyy"),("today e","dd/MM/yy"),("date s","yyyyMMdd"),
                          ("date l","MMMM d, yyyy"),("date long","MMMM d, yyyy"),("date full","EEEE, MMMM d, yyyy")] {
        date.dateFormat = format
        let result = try macro(spec,"[]",1)
        precondition(result.text == "["+date.string(from:Date())+"]")
    }
}
