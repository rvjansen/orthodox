import Foundation

// One request per process. Only explicit WINWAIT prompts need a round trip.
let toolsDirectory = URL(fileURLWithPath:CommandLine.arguments[0]).deletingLastPathComponent()
let projectRoot = ProcessInfo.processInfo.environment["NEPMHOME"] ?? FileManager.default.currentDirectoryPath
#if os(Windows)
let executableSuffix = ".exe"
#else
let executableSuffix = ""
#endif

struct Failure: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

func send<T: Encodable>(_ value: T) throws {
    var data = try JSONEncoder().encode(value)
    data.append(10)
    try FileHandle.standardOutput.write(contentsOf:data)
}

struct XPopup: Encodable {
    let title: String, items: [String], selected: Int, cols: Int
    func choose() -> Int {
        do { try send(self) } catch { return -1 }
        return Int(readLine() ?? "") ?? -1
    }
}

struct XEdit {
    let text: String
    let offset: Int
    let message: String
    let menuOperations: [[String]]?
    var visibility = ""
}

struct Request: Decodable {
    let kind: String, spec: String, text: String, filename: String
    let offset: Int, length: Int
    let menus: MenuState?
    let module: String?
    let visibility: String?
}

struct Reply: Encodable {
    var visibility: String?
    var text: String?
    var offset: Int?
    var message = ""
    var menus: MenuState?
    var names: [String]?
    var module: String?
}

// Keep source and diagnostics out of the protocol and command line.
func filter(_ path: String, _ input: String) throws -> String {
    let fm = FileManager.default
    let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at:dir,withIntermediateDirectories:false)
    defer { try? fm.removeItem(at:dir) }
    try fm.copyItem(at:URL(fileURLWithPath:path),to:dir.appendingPathComponent("filter.rexx"))
    let source = dir.appendingPathComponent("input")
    let result = dir.appendingPathComponent("output")
    let hex = input.utf8.map { String(format:"%02X",$0) }.joined()
    try Data((hex+"\n").utf8).write(to:source)
    for (name,file) in [("rxc","filter.rexx"),("rxas","filter.rxas"),("rxvm","filter.rxbin")] {
        guard let bin = ProcessInfo.processInfo.environment["NX2_TOOLS"] else { throw Failure("Set NX2_TOOLS to the cREXX bin directory") }
        let process = Process()
        process.executableURL = URL(fileURLWithPath:bin).appendingPathComponent(name+executableSuffix)
        process.currentDirectoryURL = dir
        process.arguments = [file]
        try Data().write(to:result)
        process.standardInput = try FileHandle(forReadingFrom:source)
        process.standardOutput = try FileHandle(forWritingTo:result)
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Failure(name+" failed: "+(try String(contentsOf:result,encoding:.utf8))) }
    }
    let output = try String(contentsOf:result,encoding:.utf8).trimmingCharacters(in:.newlines)
    var bytes = [UInt8]()
    var rest = output[...]
    while !rest.isEmpty {
        guard rest.prefix(2).count == 2, let byte = UInt8(rest.prefix(2),radix:16), byte != 0 else {
            throw Failure("Expected hexadecimal UTF-8 macro output")
        }
        bytes.append(byte)
        rest = rest.dropFirst(2)
    }
    guard let value = String(bytes:bytes,encoding:.utf8) else { throw Failure("Invalid UTF-8") }
    return value
}

func execute(_ r: Request) throws -> Reply {
    let text = r.text as NSString
    var range = NSRange(location:r.offset,length:r.length)
    guard r.offset >= 0, r.offset <= text.length, r.length >= 0,
          r.length <= text.length-r.offset else { throw Failure("Invalid selection") }
    let edit: XEdit
    switch r.kind {
    case "link","e","linked":
        let source: String
        if let module = r.module { source = module }
        else {
            let data = try Data(contentsOf:URL(fileURLWithPath:r.spec))
            guard let decoded = String(data:data,encoding:.utf8) ?? String(data:data,encoding:.isoLatin1)
                else { throw Failure("Cannot decode E source") }
            source = decoded
        }
        let module = try EModule(source+"\n")
        if r.kind == "link" {
            return Reply(message:"Linked "+module.names.joined(separator:", "),names:module.names,module:source)
        }
        let parts = r.spec.split(separator:" ",maxSplits:1)
        let name = r.kind == "linked" ? parts.first?.lowercased() ?? "" : module.names[0]
        guard let body = module.commands[name] else { throw Failure("Unknown E command") }
        let argument = r.kind == "linked" && parts.count > 1 ? String(parts[1]) : ""
        let buffer = try EBuffer(r.text,offset:r.offset,argument:argument,filename:r.filename)
        buffer.filter.mask = r.visibility ?? ""
        try buffer.run(body)
        edit = XEdit(text:buffer.text,offset:buffer.cursor,message:buffer.message,menuOperations:buffer.menuOperations,visibility:buffer.filter.mask)
    case "rexx":
        if range.length == 0 { range = text.lineRange(for:range) }
        let value = try filter(r.spec,text.substring(with:range))
        edit = XEdit(text:text.replacingCharacters(in:range,with:value),offset:range.location+value.utf16.count,message:"",menuOperations:nil)
    case "x":
        edit = try xMacro(r.spec,text:r.text,range:range,filename:r.filename,visibility:r.visibility ?? "")
    default: throw Failure("Unknown macro type")
    }
    var reply = Reply(text:edit.text,offset:edit.offset,message:edit.message)
    reply.visibility = edit.visibility
    if let operations = edit.menuOperations, !operations.isEmpty {
        var menus = r.menus ?? MenuState()
        try menus.update(operations)
        reply.menus = menus
    }
    return reply
}

do {
    let input = Data((readLine() ?? "").utf8)
    try send(execute(JSONDecoder().decode(Request.self,from:input)))
} catch {
    try? send(["error":error.localizedDescription])
}
