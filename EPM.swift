import Foundation

// Tokenize before splitting statements so quoted delimiters remain literal.
struct EModule {
    typealias Statement = (line: Int, words: [String])
    var commands: [String: [Statement]] = [:]
    var names: [String] = []

    init(_ source: String) throws {
        let lexer = try NSRegularExpression(pattern: #"/\*[\s\S]*?\*/|--[^\r\n]*|'(?:''|[^'\r\n])*'|"(?:""|[^"\r\n])*"|\r\n|[\r\n;]|[.\w]+|\|\||<>|==|<=|>=|\S"#)
        var line = 1, start = 1, firstOffset = 0, lastOffset = 0
        var words = [String](), active = [String]()
        let text = source as NSString
        for match in lexer.matches(in: source, range: NSRange(location:0,length:text.length)) {
            let token = text.substring(with:match.range)
            defer { line += token.filter(\.isNewline).count }
            if token.hasPrefix("/*") || token.hasPrefix("--") { continue }
            if token == ";" || token.first?.isNewline == true {
                guard let first = words.first else { continue }
                if first == "defc" {
                    active = words.dropFirst().filter { $0 != "," && $0 != "=" }
                    guard !active.isEmpty else { throw Failure("Missing command name on line \(start)") }
                    for name in active {
                        guard name.range(of: #"^[a-z_][a-z_0-9]*$"#, options:.regularExpression) != nil else {
                            throw Failure("Invalid defc on line \(start)")
                        }
                        names.append(name)
                        commands[name] = []
                    }
                } else if ["defproc","definit","defkeys","defload","defmain","def","defexit","defselect"].contains(first) {
                    active = []
                } else {
                    // Preserve delimiters, interior spaces and case in literal filter commands.
                    if MacroFilter.verbs.contains(first) && words.dropFirst().first != "=" {
                        let range = NSRange(location:firstOffset,length:lastOffset-firstOffset)
                        words = [first,text.substring(with:range)]
                    }
                    for name in active { commands[name]?.append((start,words)) }
                }
                words = []
            } else {
                if words.isEmpty { start = line; firstOffset = match.range.location }
                lastOffset = NSMaxRange(match.range)
                if token == "'" || token == "\"" { throw Failure("Unclosed string on line \(line)") }
                words.append(token.first == "'" || token.first == "\"" ? token : token.lowercased())
            }
        }
        guard !names.isEmpty else { throw Failure("No defc commands found in E source") }
    }

    static func load(_ url: URL) throws -> EModule {
        let data = try Data(contentsOf:url)
        guard let source = String(data:data,encoding:.utf8) ?? String(data:data,encoding:.isoLatin1) else {
            throw Failure("Cannot decode E source")
        }
        return try EModule(source + "\n")
    }
}

enum Paragraph {
    static func handles(_ op: String) -> Bool {
        if op.lowercased() == "splitj" { return true }
        let prefix = op.prefix(2).lowercased()
        return (prefix == "ts" || prefix == "tf") && op.dropFirst(2).allSatisfy { $0.isASCII && $0.isNumber }
    }

    static func apply(_ request: String, _ text: String, _ offset: Int, _ mask: String) throws -> (String,Int) {
        guard mask.isEmpty else { throw Failure("Leave the preview before editing lines") }
        var point = Int32(offset)
        let reply = String(cString:text_flow(request,text,&point,1))
        guard reply.first == "T" else { throw Failure(String(reply.dropFirst())) }
        return (String(reply.dropFirst()),Int(point))
    }
}

// A macro edits a private document. Return its visibility with the text
// so a failed invocation cannot leave a partial filter in the editor.
struct MacroFilter {
    static let verbs = ["hex","all","x","exclude","show","reset","f","find","del","delete","c","change"]
    var mask = ""

    mutating func execute(_ request: String, _ text: String, _ row: Int,
                          _ message: inout String) throws -> (Int, String?) {
        let reply = String(cString:line_filter_macro(request,text,mask,Int32(row),Int32(row)))
        let value = String(reply.dropFirst())
        switch reply.first {
        case "V": mask = value
        case "R": mask = ""
        case "T": return (0,value)
        case "D":
            mask = ""
            return (0,value)
        case "E":
            message = value
            return (value == "No matches" ? 1 : -6,nil)
        default: throw Failure("Expected a line filter command or FIND with ALL")
        }
        return (0,nil)
    }

    static func split(_ text: String, separator: String) -> ([String], Bool) {
        var parts = text.components(separatedBy:separator)
        let trailing = parts.count > 1 && parts.last == ""
        if trailing { parts.removeLast() }
        return (parts,trailing)
    }
}

// Evaluate a command against a private copy. Commit only on success.
final class EBuffer {
    var lines: [String]
    var row: Int
    var col: Int
    var message = ""
    var menuOperations = [[String]]()
    var vars: [String:String]
    let argument: String
    let separator: String
    var filter = MacroFilter()
    var trailing: Bool
    var text: String { lines.joined(separator:separator) + (trailing ? separator : "") }
    var cursor: Int {
        let prefix = lines.prefix(row-1).reduce(0) { $0 + $1.utf16.count + separator.utf16.count }
        return prefix + lines[row-1].prefix(col-1).utf16.count
    }

    init(_ input: String, offset: Int, argument: String, filename: String) throws {
        separator = input.contains("\r\n") ? "\r\n" : input.contains("\r") ? "\r" : "\n"
        var parts = input.components(separatedBy:separator)
        guard !parts.contains(where: { $0.contains(where: \.isNewline) }) else {
            throw Failure("E macros require consistent line endings")
        }
        trailing = parts.count > 1 && parts.last == ""
        if trailing { parts.removeLast() }
        lines = parts
        let before = (input as NSString).substring(to:offset).components(separatedBy:separator)
        row = min(parts.count,before.count)
        col = before.count > row ? parts[row-1].count + 1 : (before.last?.count ?? 0) + 1
        self.argument = argument
        vars = [".filename":filename,"rc":"0"]
    }

    func number(_ s: String) throws -> Int {
        guard let n = Int(s), (-100000000...100000000).contains(n) else { throw Failure("Invalid number \(s)") }
        return n
    }

    func evaluate(_ words: [String]) throws -> String {
        var i = 0
        func take(_ token: String) -> Bool {
            if i < words.count && words[i] == token { i += 1; return true }
            return false
        }
        func atom() throws -> String {
            guard i < words.count else { throw Failure("Missing expression") }
            let t = words[i]
            i += 1
            if t == "(" {
                let value = try expression(0)
                guard take(")") else { throw Failure("Expected )") }
                return value
            }
            if t == "-" { return String(try -number(atom())) }
            if t.first == "'" || t.first == "\"" {
                let q = String(t.prefix(1))
                return String(t.dropFirst().dropLast()).replacingOccurrences(of:q+q,with:q)
            }
            if take("(") {
                let value = try expression(0)
                var args = [value]
                while take(",") { args.append(try expression(0)) }
                guard take(")") else { throw Failure("Expected )") }
                switch (t,args.count) {
                case ("arg",1) where value == "1": return argument
                case ("upcase",1): return value.uppercased()
                case ("lowcase",1): return value.lowercased()
                case ("strip",1): return value.trimmingCharacters(in:.whitespaces)
                case ("length",1): return String(value.count)
                case ("substr",2),("substr",3):
                    let start = try number(args[1])
                    let count = try args.count == 3 ? number(args[2]) : value.count
                    guard start > 0 && count >= 0 else { throw Failure("Invalid substr range") }
                    return String(value.dropFirst(start-1).prefix(count))
                default: throw Failure("Unsupported function \(t)")
                }
            }
            switch t {
            case ".line": return String(row)
            case ".col": return String(col)
            case ".last": return String(lines.count)
            default:
                if let value = vars[t] { return value }
                if Int(t) != nil { return t }
                throw Failure("Unknown variable \(t)")
            }
        }
        func expression(_ minPriority: Int) throws -> String {
            var left = try atom()
            while i < words.count && words[i] != ")" && words[i] != "," {
                let op = words[i]
                let priority = ["=":1,"==":1,"<>":1,"<":1,">":1,">=":1,"<=":1,"||":2,"+":3,"-":3][op] ?? 2
                if priority < minPriority { break }
                if priority != 2 || op == "||" { i += 1 }
                let right = try expression(priority+1)
                switch op {
                case "+": left = String(try number(left) + number(right))
                case "-": left = String(try number(left) - number(right))
                case "=","==": left = left == right ? "1" : "0"
                case "<>": left = left != right ? "1" : "0"
                case "<",">","<=",">=":
                    let a = try number(left), b = try number(right)
                    left = (op == "<" ? a < b : op == ">" ? a > b : op == "<=" ? a <= b : a >= b) ? "1" : "0"
                default: left += right
                }
                guard left.utf8.count <= 4_000_000 else { throw Failure("Expression too large") }
            }
            return left
        }
        let result = try expression(0)
        guard i == words.count else { throw Failure("Unexpected \(words[i])") }
        return result
    }

    func run(_ body: [EModule.Statement]) throws {
        var conditions = [Bool]()
        for (line,w) in body {
            do {
                let op = w[0]
                var args = Array(w.dropFirst())
                if op == "if" {
                    guard args.last == "then" else { throw Failure("Expected then") }
                    args.removeLast()
                    if conditions.contains(false) { conditions.append(false) }
                    else { conditions.append(try evaluate(args) != "0") }
                    continue
                }
                if op == "else" || op == "endif" {
                    guard let prior = conditions.popLast() else { throw Failure("Unexpected \(op)") }
                    if op == "else" { conditions.append(!prior) }
                    continue
                }
                if conditions.contains(false) { continue }
                if op == "return" { return }
                if args.first == "=" {
                    let value = try evaluate(Array(args.dropFirst()))
                    switch op {
                    case ".line":
                        let n = try number(value)
                        guard lines.indices.contains(n-1) else { throw Failure("Line outside document") }
                        row = n
                    case ".col":
                        col = try number(value)
                        guard (1...100000).contains(col) else { throw Failure("Invalid column") }
                    default:
                        guard !op.hasPrefix(".") else { throw Failure("Unsupported field \(op)") }
                        vars[op] = value
                    }
                    continue
                }
                let paragraph = Paragraph.handles(op)
                if op == "command" || paragraph || MacroFilter.verbs.contains(op) {
                    let request = op == "command" ? try evaluate(args) : paragraph ? w.joined(separator:" ") : w[1]
                    if Paragraph.handles(String(request.prefix(while: { !$0.isWhitespace }))) {
                        let (result,point) = try Paragraph.apply(request,text,cursor,filter.mask)
                        (lines,trailing) = MacroFilter.split(result,separator:separator)
                        let prefix = (result as NSString).substring(to:point).components(separatedBy:separator)
                        row = min(lines.count,prefix.count)
                        col = prefix.last!.count+1
                        vars["rc"] = "0"
                        continue
                    }
                    let (rc,replacement) = try filter.execute(request,text,row,&message)
                    vars["rc"] = String(rc)
                    if let replacement {
                        (lines,trailing) = MacroFilter.split(replacement,separator:separator)
                        row = 1
                        col = 1
                    }
                    continue
                }
                if !filter.mask.isEmpty && ["replaceline","insertline","deleteline","keyin"].contains(op) {
                    throw Failure("RESET before editing filtered text")
                }
                if ["buildsubmenu","buildmenuitem","showmenu"].contains(op) {
                    var fields = [op], expression = [String]()
                    var nesting = 0
                    for token in args + [","] {
                        if token == "," && nesting == 0 {
                            fields.append(expression == ["\\","0"] ? "" : try evaluate(expression))
                            expression.removeAll()
                        } else {
                            if token == "(" { nesting += 1 }
                            if token == ")" { nesting -= 1 }
                            expression.append(token)
                        }
                    }
                    guard nesting == 0 else { throw Failure("Unbalanced menu expression") }
                    menuOperations.append(fields)
                    continue
                }
                var depth = 0, target = row
                for (i,t) in args.enumerated() {
                    if t == "(" { depth += 1 }
                    if t == ")" { depth -= 1 }
                    if depth == 0 && t == "," {
                        target = try number(evaluate(Array(args.dropFirst(i+1))))
                        args = Array(args.prefix(i))
                        break
                    }
                }
                if op == "deleteline" && !args.isEmpty { target = try number(evaluate(args)) }
                guard target > 0 && target <= lines.count + (op == "insertline" ? 1 : 0) else {
                    throw Failure("Line outside document")
                }
                switch op {
                case "getline":
                    guard args.count == 1 else { throw Failure("Expected variable") }
                    vars[args[0]] = lines[target-1]
                case "replaceline": lines[target-1] = try evaluate(args)
                case "insertline": lines.insert(try evaluate(args),at:target-1)
                case "deleteline":
                    lines.remove(at:target-1)
                    if lines.isEmpty { lines = [""] }
                    row = min(row,lines.count)
                case "keyin":
                    let value = try evaluate(args)
                    var current = lines[row-1]
                    current += String(repeating:" ",count:max(0,col-1-current.count))
                    current.insert(contentsOf:value,at:current.index(current.startIndex,offsetBy:col-1))
                    lines[row-1] = current
                    col += value.count
                case "sayerror": message = try evaluate(args)
                default: throw Failure("Unsupported E statement \(op)")
                }
            } catch { throw Failure("E line \(line) — \(error.localizedDescription)") }
        }
        if !conditions.isEmpty { throw Failure("Missing endif") }
    }
}

struct MenuState: Codable {
    struct Entry: Codable {
        let id: Int
        let label: String
        let command: String
        let separator: Bool
    }
    struct Group: Codable {
        let id: Int
        var title: String
        var entries = [Entry]()
    }
    var sets: [String:[Group]] = ["default":[]]
    var active = "default"

    mutating func update(_ operations: [[String]]) throws {
        guard !operations.isEmpty else { return }
        var pending = self
        for fields in operations { try pending.record(fields) }
        self = pending
    }

    mutating func record(_ fields: [String]) throws {
        guard fields.count >= 2, !fields[1].isEmpty else { throw Failure("Expected a menu name") }
        let name = fields[1].lowercased()
        if fields[0] == "showmenu" {
            guard (2...3).contains(fields.count), sets[name] != nil else {
                throw Failure("Unknown menu set: " + name)
            }
            active = name
            return
        }
        guard fields.count >= 4, let id = Int(fields[2]), id > 0 else {
            throw Failure("Expected a positive submenu ID")
        }
        var groups = sets[name] ?? []
        let index = groups.firstIndex { $0.id == id }
        switch fields[0] {
        case "buildsubmenu":
            let title = fields[3].replacingOccurrences(of:"~",with:"").trimmingCharacters(in:.whitespaces)
            guard fields.count <= 7, !title.isEmpty, title.lowercased() != "nepm" else {
                throw Failure("Invalid submenu title or arguments")
            }
            if let index { groups[index].title = title }
            else { groups.append(Group(id:id,title:title)) }
        case "buildmenuitem":
            guard let index, (6...8).contains(fields.count), let itemID = Int(fields[3]), itemID > 0 else {
                throw Failure("Define the submenu first and supply an item ID, label and command")
            }
            let separator = fields.count > 6 && fields[6] == "4"
            let label = fields[4].replacingOccurrences(of:"~",with:"")
            guard separator || (!label.isEmpty && !fields[5].trimmingCharacters(in:.whitespaces).isEmpty) else {
                throw Failure("Expected a menu label and command")
            }
            let entry = Entry(id:itemID,label:label,command:fields[5],separator:separator)
            if let i = groups[index].entries.firstIndex(where: { $0.id == itemID }) {
                groups[index].entries[i] = entry
            } else { groups[index].entries.append(entry) }
        default: throw Failure("Unknown menu operation")
        }
        sets[name] = groups
    }

}
