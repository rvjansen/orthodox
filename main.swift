import AppKit

let resources = Bundle.main.resourceURL!
struct Failure: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

// Separate files keep large macro inputs and diagnostics out of argv and pipes.
func run(_ program: String, _ args: [String], input: String = "") throws -> String {
    let fm = FileManager.default
    let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: dir, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: dir) }
    let bin = try String(contentsOf: resources.appendingPathComponent("toolpath"), encoding: .utf8)
    func invoke(_ tool: String, _ arguments: [String]) throws -> String {
        let p = Process()
        p.currentDirectoryURL = dir
        p.executableURL = URL(fileURLWithPath: tool.hasPrefix("/") ? tool : bin + tool)
        p.arguments = arguments
        let paths = ["in","out","err"].map { dir.appendingPathComponent($0) }
        for (path, value) in zip(paths, [input,"",""]) { try Data(value.utf8).write(to: path) }
        p.standardInput = try FileHandle(forReadingFrom: paths[0])
        p.standardOutput = try FileHandle(forWritingTo: paths[1])
        p.standardError = try FileHandle(forWritingTo: paths[2])
        try p.run()
        p.waitUntilExit()
        let out = try String(contentsOf: paths[1], encoding: .utf8)
        if p.terminationStatus != 0 {
            let err = try String(contentsOf: paths[2], encoding: .utf8)
            throw Failure("\(tool) failed \(err) \(out)")
        }
        return out.trimmingCharacters(in: .newlines)
    }
    var file = resources.appendingPathComponent(program + ".rxbin")
    if program.hasSuffix(".rexx") {
        try fm.copyItem(at: URL(fileURLWithPath: program), to: dir.appendingPathComponent("macro.rexx"))
        _ = try invoke("rxc", ["macro.rexx"])
        _ = try invoke("rxas", ["macro.rxas"])
        file = dir.appendingPathComponent("macro.rxbin")
    }
    if program == "xhost" {
        let python = try String(contentsOf:resources.appendingPathComponent("pythonpath"),encoding:.utf8)
            .trimmingCharacters(in:.newlines)
        let root = projectRoot
        return try invoke(python,[root+"/xhost.py",root,bin,file.path])
    }
    return try invoke("rxvm", [file.path] + args)
}

struct XEdit: Decodable {
    let text: String
    let offset: Int
    let message: String
}

func xMacro(_ spec: String, text: String, range: NSRange, filename: String) throws -> XEdit {
    let state: [String:Any] = ["spec":spec,"text":text,"offset":range.location,
                               "length":range.length,"filename":filename]
    let input = try JSONSerialization.data(withJSONObject:state)
    let reply = try run("xhost",[],input:String(decoding:input,as:UTF8.self))
    let edit = try JSONDecoder().decode(XEdit.self,from:Data(reply.utf8))
    guard edit.offset >= 0 && edit.offset <= edit.text.utf16.count else {
        throw Failure("Invalid X macro cursor position")
    }
    return edit
}

func transform(_ name: String, _ source: String) throws -> String {
    guard name == "upper" || name.hasSuffix(".rexx") else { throw Failure("Use macro path/to/file.rexx") }
    let hex = source.utf8.map { String(format: "%02X", $0) }.joined()
    let result = try run(name, [], input: hex + "\n")
    var bytes = [UInt8]()
    var remaining = result[...]
    while !remaining.isEmpty {
        guard remaining.prefix(2).count == 2, let b = UInt8(remaining.prefix(2), radix: 16) else {
            throw Failure("Expected hexadecimal macro output")
        }
        bytes.append(b)
        remaining = remaining.dropFirst(2)
    }
    guard let text = String(bytes: bytes, encoding: .utf8) else { throw Failure("Invalid UTF-8") }
    return text
}

// OS/2's 16 logical colours. Adapt dark ink on the default dark canvas.
private let epmPalette: [NSColor] = [
    0x000000, 0x000080, 0x008000, 0x008080, 0x800000, 0x800080, 0x805000, 0xc0c0c0,
    0x808080, 0x4070ff, 0x50e050, 0x40e0e0, 0xff5050, 0xef50ef, 0xffff00, 0xffffff
].map { rgb in
    NSColor(srgbRed:CGFloat(rgb >> 16)/255, green:CGFloat((rgb >> 8) & 255)/255,
            blue:CGFloat(rgb & 255)/255, alpha:1)
}
private let projectRoot: String = {
    if let home = ProcessInfo.processInfo.environment["NEPMHOME"], !home.isEmpty {
        return URL(fileURLWithPath:(home as NSString).expandingTildeInPath).standardizedFileURL.path
    }
    return (try? String(contentsOf:resources.appendingPathComponent("projectpath"),
                        encoding:.utf8)) ?? FileManager.default.currentDirectoryPath
}()

private final class Syntax {
    var definitions: OpaquePointer?
    var name: String?
    var state: Int32 { keywords_status(definitions) }
    var mode: String {
        switch state {
        case 1: return "DSLSH…"
        case 2: return "DSLSH"
        case -1: return "EPM fallback"
        default: return String(cString:keywords_mode(definitions))
        }
    }
    deinit { keywords_close(definitions) }

    func apply(to view: NSTextView, filename: String, enabled: Bool) {
        guard let layout = view.layoutManager else { return }
        let text = view.string
        let range = NSRange(location:0,length:text.utf16.count)
        layout.removeTemporaryAttribute(.foregroundColor, forCharacterRange:range)
        layout.removeTemporaryAttribute(.backgroundColor, forCharacterRange:range)
        if !enabled {
            keywords_close(definitions)
            definitions = nil
            name = nil
            return
        }
        if name != filename {
            keywords_close(definitions)
            definitions = keywords_open(projectRoot,filename)
            name = filename
        }
        guard let definitions else { return }
        var count = 0
        let spans = text.withCString { keywords_scan(definitions,$0,text.utf8.count,1,&count) }
        let dark = view.effectiveAppearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua
        for span in UnsafeBufferPointer(start:spans,count:count) {
            let r = NSRange(location:span.start,length:span.length)
            if span.bg >= 0 {
                layout.addTemporaryAttribute(.backgroundColor,value:epmPalette[Int(span.bg)],forCharacterRange:r)
            }
            if span.fg >= 0 {
                let index = Int(span.fg)
                var ink = index
                if span.bg < 0 {
                    if dark && index < 7 { ink += 8 }
                    if !dark && [7,10,11,14,15].contains(index) { ink = index == 7 ? 8 : index-8 }
                }
                layout.addTemporaryAttribute(.foregroundColor,value:epmPalette[ink],forCharacterRange:r)
            }
        }
    }
}

@objc(Editor) class Editor: NSDocument, NSTextViewDelegate, NSTextFieldDelegate {
    let view = NSTextView()
    let command = NSTextField()
    let status = NSTextField(labelWithString: "")
    var history = [String]()
    var index = 0

    override func read(from data: Data, ofType typeName: String) throws {
        guard let s = String(data: data, encoding: .utf8), !s.utf8.contains(0) else {
            throw Failure("Expected UTF-8 text")
        }
        view.string = s
        highlight()
    }
    override func data(ofType typeName: String) throws -> Data { Data(view.string.utf8) }

    let menuRow = NSStackView()
    let tools = NSStackView()
    var colours = true

    func buildControls() {
        menuRow.spacing = 2
        for item in menus.items.dropFirst() {
            guard let menu = item.submenu else { continue }
            let button = NSButton(title: menu.title, target: self, action: #selector(dropDown(_:)))
            button.isBordered = false
            button.font = .systemFont(ofSize: 13, weight: .medium)
            button.widthAnchor.constraint(equalToConstant: button.intrinsicContentSize.width + 16).isActive = true
            menuRow.addArrangedSubview(button)
        }
        let groups = [
            [("New","doc.badge.plus"),("Open…","folder"),("Save","square.and.arrow.down")],
            [("Undo","arrow.uturn.backward"),("Redo","arrow.uturn.forward")],
            [("Cut","scissors"),("Copy","doc.on.doc"),("Paste","doc.on.clipboard")],
            [("Find…","magnifyingglass"),("Go to Line…","number"),("Run Macro…","play.fill")],
            [("Previous File","chevron.left"),("Next File","chevron.right")]
        ]
        tools.spacing = 3
        for group in groups {
            if !tools.arrangedSubviews.isEmpty {
                let separator = NSBox()
                separator.boxType = .separator
                separator.heightAnchor.constraint(equalToConstant: 19).isActive = true
                separator.widthAnchor.constraint(equalToConstant: 1).isActive = true
                tools.addArrangedSubview(separator)
            }
            for (label, icon) in group {
                let button = NSButton(title: label, target: self, action: #selector(tool(_:)))
                button.bezelStyle = .smallSquare
                button.image = NSImage(systemSymbolName: icon, accessibilityDescription: label)
                button.imagePosition = .imageOnly
                button.toolTip = label
                button.widthAnchor.constraint(equalToConstant: 32).isActive = true
                button.heightAnchor.constraint(equalToConstant: 27).isActive = true
                tools.addArrangedSubview(button)
            }
        }
    }

    func localMenu(_ menu: NSMenu) -> NSMenu {
        let copy = menu.copy() as! NSMenu
        for item in copy.items {
            if let action = item.action, responds(to: action) { item.target = self }
        }
        return copy
    }

    @objc func dropDown(_ sender: NSButton) {
        guard let menu = menus.items.compactMap(\.submenu).first(where: { $0.title == sender.title }) else { return }
        localMenu(menu).popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.maxY), in: sender)
    }

    @objc func tool(_ sender: NSButton) {
        for menu in menus.items.compactMap(\.submenu) {
            if let item = menu.item(withTitle: sender.title), let action = item.action {
                NSApp.sendAction(action, to: responds(to: action) ? self : item.target, from: item)
                return
            }
        }
    }

    @objc func findText(_ sender: Any) {
        view.window?.makeFirstResponder(view)
        let item = NSMenuItem()
        item.tag = NSTextFinder.Action.showFindInterface.rawValue
        view.performFindPanelAction(item)
    }
    @objc func goToLine(_ sender: Any) {
        command.stringValue = "goto "
        command.selectText(nil)
        command.currentEditor()?.selectedRange = NSRange(location: 5, length: 0)
    }
    @objc func toggleColours(_ sender: Any) {
        colours.toggle()
        highlight()
        position()
    }
    @objc func linkE(_ sender: Any) {
        let panel = NSOpenPanel()
        panel.prompt = "Link"
        panel.message = "Load commands from a trusted EPM .E source file."
        if panel.runModal() == .OK, let url = panel.url { performCommand("link " + url.path) }
    }
    @objc func runMacro(_ sender: Any) {
        let panel = NSOpenPanel()
        panel.prompt = "Run"
        panel.message = "Choose a trusted X2 (.x), cREXX (.rexx) or EPM (.E) macro to change the selection or current line."
        if panel.runModal() == .OK, let url = panel.url {
            performCommand("macro " + url.path)
        }
    }
    func performCommand(_ request: String) {
        do { try execute(request) } catch { presentError(error) }
    }
    @objc func uppercaseText(_ sender: Any) { performCommand("upper") }
    @objc func previousFile(_ sender: Any) { performCommand("prev") }
    @objc func nextFile(_ sender: Any) { performCommand("next") }
    @objc func showCommands(_ sender: Any) { command.selectText(nil) }
    @objc func showHelp(_ sender: Any) {
        let alert = NSAlert()
        alert.messageText = "nepm  •  New EPM"
        alert.informativeText = """
        Press Esc for the command line. Return runs a command. ↑ and ↓ recall commands.

        e path     Open a file
        s / q        Save / close
        n / p        Next / previous file
        f text       Find text
        g 42         Go to line 42
        upper      Uppercase selection or line
        link path.e     Load E commands
        macro path.rexx     Run a trusted cREXX filter
        macro xupper     Run an X2 .x macro
        """
        alert.runModal()
    }

    override func makeWindowControllers() {
        let w = NSWindow(contentRect: NSMakeRect(0,0,850,590),
                         styleMask: [.titled,.closable,.resizable,.miniaturizable], backing: .buffered, defer: false)
        addWindowController(NSWindowController(window: w))
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        view.isRichText = false
        view.allowsUndo = true
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticSpellingCorrectionEnabled = false
        view.font = .monospacedSystemFont(ofSize: 15, weight: .regular)
        view.textContainerInset = NSSize(width: 12, height: 12)
        view.isVerticallyResizable = true
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = true
        view.delegate = self
        scroll.documentView = view
        command.placeholderString = "Esc   Command     e · save · find · goto · next · prev · upper · macro"
        command.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        command.delegate = self
        status.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
        status.textColor = .secondaryLabelColor
        buildControls()
        view.usesFindBar = true
        scroll.borderType = .bezelBorder
        let stack = NSStackView(views: [menuRow, tools, scroll, command, status])
        stack.spacing = 5
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.edgeInsets = NSEdgeInsets(top: 5,left: 8,bottom: 7,right: 8)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setHuggingPriority(.init(1), for: .vertical)
        scroll.setContentHuggingPriority(.init(1), for: .vertical)
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 100).isActive = true
        for item in [scroll,command,status] {
            item.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -16).isActive = true
        }
        let content = w.contentView!
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor)
        ])
        w.minSize = NSSize(width: 600,height: 300)
        w.center()
        w.makeFirstResponder(view)
        highlight()
        position()
    }

    private let syntax = Syntax()
    override var fileURL: URL? {
        didSet {
            if oldValue != fileURL { highlight(); position() }
        }
    }
    private var waitingForSyntax = false
    private func pollSyntax() {
        guard !waitingForSyntax else { return }
        waitingForSyntax = true
        DispatchQueue.main.asyncAfter(deadline:.now()+0.08) { [weak self] in
            guard let self else { return }
            self.waitingForSyntax = false
            if self.syntax.state == 1 {
                self.pollSyntax()
            } else if self.syntax.state != 0 {
                self.highlight()
                self.position()
            }
        }
    }
    func highlight() {
        syntax.apply(to:view,filename:fileURL?.lastPathComponent ?? "",enabled:colours)
        if syntax.state == 1 { pollSyntax() }
    }
    func position() {
        let s = view.string as NSString
        let offset = view.selectedRange().location
        let prefix = s.substring(to: offset)
        let line = 1 + prefix.filter { $0.isNewline }.count
        let column = 1 + prefix.reversed().prefix { !$0.isNewline }.count
        status.stringValue = "Ln \(line)   Col \(column)     UTF-8     \(colours ? syntax.mode : "Text")"
    }
    func textDidChange(_ notification: Notification) { highlight(); position() }
    func textViewDidChangeSelection(_ notification: Notification) { position() }
    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == NSSelectorFromString("cancelOperation:") else { return false }
        command.selectText(nil)
        return true
    }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch NSStringFromSelector(selector) {
        case "moveUp:", "moveDown:":
            index = min(history.count,max(0,index + (NSStringFromSelector(selector) == "moveUp:" ? -1 : 1)))
            textView.string = index == history.count ? "" : history[index]
        case "cancelOperation:": view.window?.makeFirstResponder(view)
        case "insertNewline:":
            let request = textView.string.trimmingCharacters(in: .whitespaces)
            view.window?.makeFirstResponder(view)
            command.stringValue = ""
            if !request.isEmpty {
                history.append(request)
                index = history.count
                do { try execute(request) } catch { presentError(error) }
            }
        default: return false
        }
        return true
    }
    static var linked = [String:[EModule.Statement]]()

    func applyE(_ body: [EModule.Statement], argument: String) throws {
        guard view.isEditable else { throw Failure("Macro already running") }
        let original = view.string
        let buffer = try EBuffer(original, offset:view.selectedRange().location,
                                 argument:argument, filename:fileURL?.path ?? displayName)
        try buffer.run(body)
        let result = buffer.text
        if original.utf8.elementsEqual(result.utf8) == false {
            view.insertText(result, replacementRange:NSRange(location:0,length:original.utf16.count))
        }
        let point = NSRange(location:buffer.cursor,length:0)
        view.setSelectedRange(point)
        view.scrollRangeToVisible(point)
        position()
        if !buffer.message.isEmpty { status.stringValue = buffer.message }
    }

    func runX(_ spec: String) throws {
        guard view.isEditable else { throw Failure("Macro already running") }
        let text = view.string
        let range = view.selectedRange()
        let filename = fileURL?.path ?? displayName ?? ""
        view.isEditable = false
        status.stringValue = "Running \(spec)…"
        DispatchQueue.global().async {
            let result = Result { try xMacro(spec,text:text,range:range,filename:filename) }
            DispatchQueue.main.async {
                self.view.isEditable = true
                self.position()
                do {
                    let edit = try result.get()
                    guard self.view.string.utf8.elementsEqual(text.utf8) else {
                        throw Failure("Document changed during macro")
                    }
                    if !edit.text.utf8.elementsEqual(text.utf8) {
                        self.view.insertText(edit.text,replacementRange:NSRange(location:0,length:text.utf16.count))
                    }
                    let caret = NSRange(location:edit.offset,length:0)
                    self.view.setSelectedRange(caret)
                    self.view.scrollRangeToVisible(caret)
                    self.position()
                    if !edit.message.isEmpty { self.status.stringValue = edit.message }
                } catch { self.presentError(error) }
            }
        }
    }

    func execute(_ request: String) throws {
        let tokens = request.split(separator:" ",maxSplits:1)
        if let name = tokens.first, let body = Self.linked[name.lowercased()] {
            try applyE(body, argument:tokens.count > 1 ? String(tokens[1]) : "")
            return
        }
        if tokens.first?.lowercased() == "syntax" {
            switch tokens.dropFirst().first?.lowercased() ?? "" {
            case "": colours.toggle()
            case "off": colours = false
            case "on","reload": colours = true
            default: throw Failure("Use syntax on, off or reload")
            }
            syntax.name = nil
            highlight()
            position()
            return
        }
        let reply = try run("nepm", ["-a",request])
        let parts = reply.split(separator:" ",maxSplits:1)
        let arg = parts.count > 1 ? String(parts[1]).trimmingCharacters(in:.whitespaces) : ""
        let dc = NSDocumentController.shared
        let text = view.string as NSString
        var range = view.selectedRange()
        let path = URL(fileURLWithPath: (arg as NSString).expandingTildeInPath,
                       relativeTo: fileURL?.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser)
        switch parts.first {
        case "open":
            if arg.isEmpty { dc.openDocument(nil) }
            else {
                dc.openDocument(withContentsOf:path,display:true) { _,_,error in
                    if let error { NSApp.presentError(error) }
                }
            }
        case "new": dc.newDocument(nil)
        case "close": view.window?.performClose(nil)
        case "save": save(nil)
        case "next","prev":
            let docs = dc.documents
            if let i = docs.firstIndex(of:self) {
                docs[(i + (parts.first == "next" ? 1 : docs.count-1)) % docs.count].showWindows()
            }
        case "find":
            let start = NSMaxRange(range)
            range = text.range(of:arg,options:.caseInsensitive,range:NSRange(location:start,length:text.length-start))
            if range.location == NSNotFound { range = text.range(of:arg,options:.caseInsensitive) }
            guard range.location != NSNotFound else { throw Failure("Text not found") }
            view.setSelectedRange(range)
            view.scrollRangeToVisible(range)
        case "line":
            guard let number = Int(arg), number > 0 else { throw Failure("Enter a line number") }
            var offset = 0
            for _ in 1..<number {
                guard offset < text.length else { throw Failure("Line outside document") }
                let line = text.lineRange(for:NSRange(location:offset,length:0))
                offset = NSMaxRange(line)
                if offset == text.length && view.string.last?.isNewline != true { throw Failure("Line outside document") }
            }
            range = NSRange(location:offset,length:0)
            view.setSelectedRange(range)
            view.scrollRangeToVisible(range)
        case "link":
            let module = try EModule.load(path)
            Self.linked.merge(module.commands) { _,new in new }
            status.stringValue = "Linked " + module.names.joined(separator:", ")
        case "macro":
            guard view.isEditable else { throw Failure("Macro already running") }
            if arg != "upper" && !["e","rexx"].contains(path.pathExtension.lowercased()) {
                try runX(arg.contains("/") && path.pathExtension.lowercased()=="x" ? path.path : arg)
                return
            }
            if path.pathExtension.lowercased() == "e" {
                let module = try EModule.load(path)
                try applyE(module.commands[module.names[0]]!, argument:"")
                return
            }
            if range.length == 0 { range = text.lineRange(for:range) }
            let target = range
            let source = text.substring(with:range)
            let name = arg == "upper" ? arg : path.path
            status.stringValue = "Running \(arg)…"
            view.isEditable = false
            DispatchQueue.global().async {
                let result = Result { try transform(name,source) }
                DispatchQueue.main.async {
                    self.view.isEditable = true
                    self.position()
                    do {
                        let replacement = try result.get()
                        guard NSMaxRange(target) <= (self.view.string as NSString).length,
                              (self.view.string as NSString).substring(with:target) == source else {
                            throw Failure("Document changed during macro")
                        }
                        self.view.insertText(replacement,replacementRange:target)
                    } catch { self.presentError(error) }
                }
            }
        case "error":
            if let name = tokens.first, name.range(of:"^[A-Za-z0-9_]+$",options:.regularExpression) != nil {
                let root = projectRoot
                if ["xmacros","macros","orig/xmacros"].contains(where:{
                    FileManager.default.fileExists(atPath:root+"/"+$0+"/"+name.lowercased()+".x")
                }) {
                    try runX(request)
                    return
                }
            }
            throw Failure(arg)
        default: throw Failure(arg)
        }
    }
}

if CommandLine.arguments.contains("--test") {
    let reply = try run("nepm", ["-a","e My File"])
    precondition(reply == "open My File")
    let output = try transform("upper","abc\nλ xyz")
    precondition(output == "ABC\nλ XYZ")
    let external = try transform(projectRoot + "/macros/upper.rexx","test")
    precondition(external == "TEST")
    let sample = try EModule("defc sample\ngetline a; replaceline upcase(substr(a,2))\ninsertline 'a;--b',.last+1\n")
    let buffer = try EBuffer("abc\r\n",offset:0,argument:"",filename:"")
    try buffer.run(sample.commands["sample"]!)
    precondition(buffer.text == "BC\r\na;--b\r\n")
    if CommandLine.arguments.contains("--originals") {
        for file in ["BUTTONS","CBLOCK","EPMCALC","MYASSIST"] {
            let module = try EModule.load(URL(fileURLWithPath:"orig/" + file + ".E"))
            print(file, module.names)
        }
    }
    let x = try xMacro("xupper",text:"λabc\r\nsecond",range:NSRange(location:1,length:0),filename:"demo")
    precondition(x.text == "ΛABC\r\nsecond" && x.offset == 1)
    print("nepm tests passed")
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let menus = NSMenu()
func menu(_ title: String, _ items: [(String,String,String)]) -> NSMenu {
    let m = NSMenu(title:title)
    menus.addItem(withTitle:title,action:nil,keyEquivalent:"").submenu = m
    for (label,action,key) in items {
        m.addItem(withTitle:label,action:NSSelectorFromString(action),keyEquivalent:key)
    }
    return m
}
_ = menu("nepm",[("Quit nepm","terminate:","q")])
_ = menu("File",[("New","newDocument:","n"),("Open…","openDocument:","o"),("Close","performClose:","w"),("Save","saveDocument:","s"),("Save As…","saveDocumentAs:","S")])
_ = menu("Edit",[("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")])
_ = menu("Search",[("Find…","findText:","f"),("Go to Line…","goToLine:","l")])
_ = menu("View",[("Toggle Syntax Colours","toggleColours:",""),("Command Line","showCommands:","/")])
_ = menu("Macro",[("Run Macro…","runMacro:","R"),("Link E Commands…","linkE:",""),("Uppercase","uppercaseText:","U")])
app.windowsMenu = menu("Window",[("Next File","nextFile:","]"),("Previous File","previousFile:","["),("Minimize","performMiniaturize:","m")])
_ = menu("Help",[("nepm Commands","showHelp:","?")])
app.mainMenu = menus
_ = NSDocumentController.shared
if CommandLine.arguments.contains("--smoke") {
    let doc = try NSDocumentController.shared.openUntitledDocumentAndDisplay(false) as! Editor
    try doc.read(from: Data("say 'Hello'\nexit".utf8), ofType: "Text")
    doc.makeWindowControllers()
    precondition(doc.menuRow.arrangedSubviews.count == 7)
    precondition(doc.tools.arrangedSubviews.compactMap { $0 as? NSButton }.count == 13)
    doc.view.window?.contentView?.layoutSubtreeIfNeeded()
    precondition(doc.view.enclosingScrollView!.bounds.height > 200)
    let window = doc.view.window!
    window.setContentSize(NSSize(width: 650, height: 400))
    window.contentView!.layoutSubtreeIfNeeded()
    precondition(doc.view.enclosingScrollView!.bounds.height > 240)
    precondition(doc.view.frame.width > 500)
    let local = doc.localMenu(menus.item(withTitle: "View")!.submenu!)
    let toggle = local.items[0]
    precondition(toggle.target === doc)
    precondition(NSApp.sendAction(toggle.action!, to: toggle.target, from: toggle))
    precondition(!doc.colours)
    doc.toggleColours(doc)
    try doc.execute("goto 2")
    precondition(doc.view.selectedRange().location == 12)
    try doc.execute("find Hello")
    precondition(doc.view.selectedRange() == NSRange(location:5,length:5))
    precondition(doc.view.layoutManager?.temporaryAttribute(.foregroundColor, atCharacterIndex:0, effectiveRange:nil) != nil)
    try doc.execute("link " + projectRoot + "/macros/lines.e")
    try doc.execute("Pre -- ")
    precondition(doc.view.string == "-- say 'Hello'\nexit")
    try doc.execute("duplicate")
    precondition(doc.view.string == "-- say 'Hello'\n-- say 'Hello'\nexit")
    doc.view.setSelectedRange(NSRange(location:0,length:0))
    try doc.execute("xupper")
    let deadline = Date().addingTimeInterval(10)
    while !doc.view.isEditable && Date() < deadline {
        RunLoop.current.run(until:Date().addingTimeInterval(0.02))
    }
    precondition(doc.view.string.hasPrefix("-- SAY 'HELLO'"))
    doc.fileURL = URL(fileURLWithPath:"/tmp/keyword-test.c")
    try doc.read(from:Data("😀 int n; /* one\ntwo */".utf8),ofType:"Text")
    let layout = doc.view.layoutManager!
    precondition(layout.temporaryAttribute(.foregroundColor, atCharacterIndex:3, effectiveRange:nil) != nil)
    precondition(layout.temporaryAttribute(.foregroundColor, atCharacterIndex:18, effectiveRange:nil) != nil)
    try doc.execute("syntax off")
    precondition(layout.temporaryAttribute(.foregroundColor, atCharacterIndex:3, effectiveRange:nil) == nil)
    try doc.execute("syntax reload")
    precondition(layout.temporaryAttribute(.foregroundColor, atCharacterIndex:3, effectiveRange:nil) != nil)
    if CommandLine.arguments.contains("--dslsh") {
        doc.fileURL = URL(fileURLWithPath:"/tmp/keyword-test.crexx")
        try doc.read(from:Data("options levelb\r\n/* 😀 */\r\nsay 'OK'".utf8),ofType:"Text")
        let timeout = Date().addingTimeInterval(15)
        while !doc.status.stringValue.hasSuffix("DSLSH") && Date() < timeout {
            RunLoop.current.run(until:Date().addingTimeInterval(0.05))
        }
        precondition(doc.status.stringValue.hasSuffix("DSLSH"))
        let literal = (doc.view.string as NSString).range(of:"'OK'")
        var actual = NSRange()
        let colour = layout.temporaryAttribute(.foregroundColor, atCharacterIndex:literal.location,
                                                effectiveRange:&actual)
        precondition(colour != nil && actual == literal)
        print("DSLSH document test passed")
    }
    print("Document smoke test passed")
    exit(0)
}
class Startup: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if NSDocumentController.shared.documents.isEmpty {
            NSDocumentController.shared.newDocument(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }
}
let startup = Startup()
app.delegate = startup
app.run()
