import AppKit

let resources = Bundle.main.resourceURL!
struct Failure: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

struct XPopup {
    let title: String
    let items: [String]
    let selected: Int
    let cols: Int

    func choose() -> Int {
        let alert = NSAlert()
        alert.messageText = title.isEmpty ? "Make a selection" : title
        let menu = NSPopUpButton(frame:NSRect(x:0,y:0,width:min(560,max(260,cols*8)),height:28))
        for item in items {
            menu.menu?.addItem(withTitle:item,action:nil,keyEquivalent:"")
        }
        menu.selectItem(at:selected)
        alert.accessoryView = menu
        alert.addButton(withTitle:"OK")
        alert.addButton(withTitle:"Cancel")
        alert.window.initialFirstResponder = menu
        return alert.runModal() == .alertFirstButtonReturn ? menu.indexOfSelectedItem : -1
    }
}

// Separate files keep large macro inputs and diagnostics out of argv and pipes.
func run(_ program: String, _ args: [String], input: String = "") throws -> String {
    let fm = FileManager.default
    let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: dir, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: dir) }
    let bin = resources.appendingPathComponent("../MacOS/rxc").standardizedFileURL
    let tools = try fm.isExecutableFile(atPath: bin.path) ? bin.deletingLastPathComponent().path + "/" :
        String(contentsOf: resources.appendingPathComponent("toolpath"), encoding: .utf8)
    func invoke(_ tool: String, _ arguments: [String]) throws -> String {
        let p = Process()
        p.currentDirectoryURL = dir
        p.executableURL = URL(fileURLWithPath: tool.hasPrefix("/") ? tool : tools + tool)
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
    return try invoke("rxvm", [file.path] + args)
}

// OS commands operate on saved files, independently of the macro VM.
func shellOutput(_ command: String, in directory: URL?) throws -> (Int32,String) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath:"/bin/sh")
    process.arguments = ["-c",command]
    process.currentDirectoryURL = directory
    process.standardInput = FileHandle.nullDevice
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe
    try process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return (process.terminationStatus,String(decoding:data,as:UTF8.self))
}

struct XEdit {
    let text: String
    let offset: Int
    let message: String
    let menuOperations: [[String]]?
    var visibility = ""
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
].map(paletteColor)

private func paletteColor(_ rgb: Int) -> NSColor {
    NSColor(srgbRed:CGFloat(rgb >> 16)/255, green:CGFloat((rgb >> 8) & 255)/255,
            blue:CGFloat(rgb & 255)/255, alpha:1)
}
// VisualAge for C++ 4.0 for OS/2, VACPP/MACROS/PALETTES in FONT index order.
private let lpexPalettes: [(String,[NSColor])] = [
    ("Default", [
        0x000000, 0x0000aa, 0x009200, 0x0092aa, 0x800000, 0xaa00aa, 0x808000, 0xcccccc,
        0x838383, 0x0000ff, 0x00ff00, 0x00ffff, 0xff0000, 0xff00ff, 0xffff00, 0xffffff
    ].map(paletteColor)),
    ("Black", [
        0x5fbe00, 0xff8c00, 0xffc8d7, 0xc800ff, 0x00ffff, 0xffffa0, 0xffffff, 0xb4ffff,
        0x0affa0, 0x50a0ff, 0x00ffff, 0xffc382, 0xffff00, 0xff00ff, 0xff0000, 0x000000
    ].map(paletteColor)),
    ("Gray", [
        0x000000, 0xaf4b4b, 0x646464, 0xe10000, 0xa57341, 0x006e00, 0xfafafa, 0x50a0ff,
        0x009600, 0x4b4bff, 0x9650f0, 0xafafaf, 0x009696, 0xff00ff, 0xff9696, 0xdcdcdc
    ].map(paletteColor)),
    ("Indigo", [
        0xe1e1fa, 0x00ff00, 0xff0064, 0x00c8c8, 0xff00ff, 0xffff00, 0x647d00, 0x646464,
        0xf0f0f0, 0x00ff00, 0x006464, 0x00c8c8, 0xff0000, 0xff9696, 0x000000, 0x4600a0
    ].map(paletteColor)),
]

// Solarized accents in EPM index order. Keep explicit dark/light pairs intact.
private let solarizedPalette = [
    0x002b36, 0x268bd2, 0x859900, 0x2aa198, 0xdc322f, 0xd33682, 0xcb4b16, 0x586e75,
    0x657b83, 0x268bd2, 0x859900, 0x2aa198, 0xcb4b16, 0x6c71c4, 0xb58900, 0xfdf6e3
].map(paletteColor)

private final class PaletteController: NSObject {
    let menu = NSMenu(title:"Syntax Palette")
    let defaults: UserDefaults
    private let key = "SyntaxPalette"
    private(set) var colors: [NSColor]?
    private(set) var solarized = false
    private var darkColors: [NSColor]?
    private var lightColors: [NSColor]?

    func lpexColors(dark: Bool) -> [NSColor]? { dark ? darkColors : lightColors }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        super.init()
        for title in ["EPM"] + lpexPalettes.map({ "LPEX " + $0.0 }) + ["Solarized"] {
            menu.addItem(withTitle:title,action:#selector(selectPalette(_:)),keyEquivalent:"").target = self
        }
        restore()
    }

    func restore() {
        let saved = defaults.string(forKey:key)
        let index = menu.items.firstIndex { $0.title == saved } ?? 0
        solarized = menu.items[index].title == "Solarized"
        colors = index == 0 || solarized ? nil : lpexPalettes[index-1].1
        darkColors = colors
        lightColors = colors
        if let colors, colors[15].brightnessComponent > 0.8 {
            // Preserve the LPEX hues, lifting dark inks off the charcoal canvas.
            darkColors = colors.map { $0.blended(withFraction:0.45,of:.white) ?? $0 }
            darkColors?[0] = paletteColor(0xe4e4e4)
            darkColors?[15] = paletteColor(0x1e1e1e)
        } else if let colors {
            // Black and Indigo have bright inks designed for a dark canvas.
            lightColors = colors.map { $0.blended(withFraction:0.5,of:.black) ?? $0 }
            lightColors?[15] = paletteColor(colors[15] == paletteColor(0) ? 0xffffff : 0xf4f1ff)
        }
        for (i,item) in menu.items.enumerated() { item.state = i == index ? .on : .off }
    }

    @objc func selectPalette(_ sender: NSMenuItem) {
        defaults.set(sender.title,forKey:key)
        restore()
        for case let editor as Editor in NSDocumentController.shared.documents { editor.highlight() }
    }
}

let projectRoot: String = {
    if let home = ProcessInfo.processInfo.environment["NEPMHOME"], !home.isEmpty {
        return URL(fileURLWithPath:(home as NSString).expandingTildeInPath).standardizedFileURL.path
    }
    if FileManager.default.fileExists(atPath: resources.appendingPathComponent("nepm.pro").path) {
        return resources.path
    }
    return (try? String(contentsOf:resources.appendingPathComponent("projectpath"),
                        encoding:.utf8)) ?? FileManager.default.currentDirectoryPath
}()

private final class Syntax {
    private var appliedPalette: [NSColor]?
    private var appliedDark: Bool?
    private var appliedSolarized = false
    var definitions: OpaquePointer?
    var name: String?
    private var parsed = false
    var state: Int32 { keywords_status(definitions) }
    var mode: String {
        switch state {
        case 1: return parsed ? "DSLSH" : "DSLSH…"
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
        let dark = view.effectiveAppearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua
        let palette = paletteController.lpexColors(dark:dark)
        let solarized = paletteController.solarized
        var inks = palette ?? (solarized ? solarizedPalette : epmPalette)
        if appliedPalette != palette || appliedDark != dark || appliedSolarized != solarized {
            if (appliedPalette == nil) != (palette == nil) { name = nil }
            appliedPalette = palette
            appliedDark = dark
            appliedSolarized = solarized
            if solarized {
                view.backgroundColor = inks[dark ? 0 : 15]
                view.textColor = paletteColor(dark ? 0x839496 : 0x657b83)
            } else {
                view.backgroundColor = palette?[15] ?? (dark ? paletteColor(0x1e1e1e) : .textBackgroundColor)
                view.textColor = palette?[0] ?? .textColor
            }
            view.insertionPointColor = view.textColor ?? .textColor
            view.enclosingScrollView?.backgroundColor = view.backgroundColor
        }
        layout.removeTemporaryAttribute(.underlineStyle, forCharacterRange:range)
        if !enabled {
            keywords_close(definitions)
            definitions = nil
            name = nil
            return
        }
        if name != filename {
            parsed = false
            keywords_close(definitions)
            definitions = palette == nil ? keywords_open(projectRoot,filename)
                                         : keywords_open_lpex(projectRoot,filename)
            name = filename
        }
        guard let definitions else { return }
        let backgrounds = inks
        if solarized {
            inks[dark ? 0 : 15] = view.textColor ?? .textColor
            if dark { inks[7] = paletteColor(0x93a1a1) }
        }
        var count = 0
        let spans = text.withCString { keywords_scan(definitions,$0,text.utf8.count,1,&count) }
        if state == 2 { parsed = true }
        for span in UnsafeBufferPointer(start:spans,count:count) {
            let r = NSRange(location:span.start,length:span.length)
            if span.bg == LPEX_UNDERLINE {
                layout.addTemporaryAttribute(.underlineStyle,value:NSUnderlineStyle.single.rawValue,forCharacterRange:r)
            }
            if span.bg >= 0 {
                layout.addTemporaryAttribute(.backgroundColor,value:backgrounds[Int(span.bg)],forCharacterRange:r)
            }
            if span.fg >= 0 {
                let index = Int(span.fg)
                var ink = index
                if palette == nil && !solarized && span.bg < 0 {
                    if dark && index < 7 { ink += 8 }
                    if !dark && [7,10,11,14,15].contains(index) { ink = index == 7 ? 8 : index-8 }
                }
                let color = span.bg >= 0 ? backgrounds[ink] : inks[ink]
                layout.addTemporaryAttribute(.foregroundColor,value:color,forCharacterRange:r)
            }
        }
    }
}

// Named EPM menu sets overlay the application's standard menus.
typealias MacroMenus = MenuState
extension MenuState {
    mutating func apply(_ operations: [[String]]) throws {
        guard !operations.isEmpty else { return }
        try update(operations)
        render()
    }

    func render() {
        let marker = NSUserInterfaceItemIdentifier("nepm.macro")
        for root in menus.items {
            if root.identifier == marker { menus.removeItem(root); continue }
            guard let menu = root.submenu else { continue }
            for item in menu.items where item.identifier == marker { menu.removeItem(item) }
        }
        for group in sets[active] ?? [] {
            let menu: NSMenu
            if let existing = menus.items.dropFirst().compactMap(\.submenu).first(where: {
                $0.title.caseInsensitiveCompare(group.title) == .orderedSame
            }) {
                menu = existing
            } else {
                menu = NSMenu(title:group.title)
                let root = NSMenuItem(title:group.title,action:nil,keyEquivalent:"")
                root.identifier = marker
                root.submenu = menu
                menus.insertItem(root,at:menus.numberOfItems-1)
            }
            for entry in group.entries {
                let item = entry.separator ? NSMenuItem.separator() :
                    NSMenuItem(title:entry.label,action:#selector(Editor.runMenuCommand(_:)),keyEquivalent:"")
                item.identifier = marker
                item.representedObject = entry.command
                menu.addItem(item)
            }
        }
        for doc in NSDocumentController.shared.documents.compactMap({ $0 as? Editor }) {
            doc.refreshMenuRow()
        }
    }
}

var macroMenus = MacroMenus()

final class MenuRowPreference: NSObject {
    private let defaults: UserDefaults
    private let key = "HideOS2MenuRow"
    let item = NSMenuItem(title:"Show Menu Row",action:#selector(toggle(_:)),keyEquivalent:"")
    var visible: Bool { !defaults.bool(forKey:key) }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        super.init()
        item.target = self
        item.state = visible ? .on : .off
    }

    @objc func toggle(_ sender: NSMenuItem) {
        defaults.set(visible,forKey:key)
        item.state = visible ? .on : .off
        for case let editor as Editor in NSDocumentController.shared.documents {
            editor.menuRow.isHidden = !visible
        }
    }
}

final class MenuHeading: NSButton {
    private var hoverArea: NSTrackingArea?
    private var hovering = false { didSet { needsDisplay = true } }
    var menuOpen = false { didSet { needsDisplay = true } }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area = hoverArea { removeTrackingArea(area) }
        let area = NSTrackingArea(rect:bounds, options:[.activeInKeyWindow,.mouseEnteredAndExited],
                                  owner:self,userInfo:nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }

    override func draw(_ dirtyRect: NSRect) {
        if menuOpen || hovering {
            NSColor.controlAccentColor.withAlphaComponent(menuOpen ? 0.30 : 0.15).setFill()
            NSBezierPath(roundedRect:bounds,xRadius:4,yRadius:4).fill()
        }
        super.draw(dirtyRect)
    }

    func finishTracking() {
        menuOpen = false
        hovering = window.map { bounds.contains(convert($0.mouseLocationOutsideOfEventStream,from:nil)) } ?? false
    }
}

private final class EditorFont: NSObject {
    private let defaults: UserDefaults
    private let key = "EditorFont"
    private let standard = NSFont.monospacedSystemFont(ofSize:15,weight:.regular)
    private(set) var font: NSFont

    init(defaults: UserDefaults) {
        self.defaults = defaults
        if let data = defaults.data(forKey:key),
           let saved = try? NSKeyedUnarchiver.unarchivedObject(ofClass:NSFont.self,from:data) {
            font = saved
        } else {
            font = standard
        }
        super.init()
    }

    func install(in menu: NSMenu) {
        menu.addItem(.separator())
        for (title,action,key) in [
            ("Font…",#selector(showPanel(_:)),"t"),
            ("Increase Font Size",#selector(larger(_:)),"+"),
            ("Decrease Font Size",#selector(smaller(_:)),"-"),
            ("Reset Font",#selector(reset(_:)),"0")
        ] {
            menu.addItem(withTitle:title,action:action,keyEquivalent:key).target = self
        }
        let manager = NSFontManager.shared
        manager.target = self
        manager.action = #selector(selectFont(_:))
    }

    @objc private func showPanel(_ sender: Any) {
        NSFontManager.shared.setSelectedFont(font,isMultiple:false)
        NSFontManager.shared.orderFrontFontPanel(sender)
    }

    @objc private func selectFont(_ manager: NSFontManager) { apply(manager.convert(font)) }
    @objc private func larger(_ sender: Any) { resize(by:1) }
    @objc private func smaller(_ sender: Any) { resize(by:-1) }
    @objc private func reset(_ sender: Any) { apply(standard) }

    private func resize(by delta: CGFloat) {
        apply(NSFontManager.shared.convert(font,toSize:max(1,font.pointSize + delta)))
    }

    func apply(_ newFont: NSFont) {
        font = newFont
        if font == standard {
            defaults.removeObject(forKey:key)
        } else if let data = try? NSKeyedArchiver.archivedData(withRootObject:font,requiringSecureCoding:true) {
            defaults.set(data,forKey:key)
        }
        NSFontManager.shared.setSelectedFont(font,isMultiple:false)
        for case let editor as Editor in NSDocumentController.shared.documents {
            editor.view.font = font
            editor.filtered.font = font
            editor.updateRuler()
            editor.highlight()
        }
    }
}

// Display-only ruler. Its origin follows the active text view when it scrolls.
final class ColumnRuler: NSView {
    weak var editor: Editor?
    var middle = false
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    @objc func refresh() { needsDisplay = true }
    override func draw(_ dirtyRect: NSRect) {
        guard let editor else { return }
        let text: NSTextView = editor.visibility.isEmpty ? editor.view : editor.filtered
        guard let font = text.font else { return }
        let attrs: [NSAttributedString.Key:Any] = [.font: font, .foregroundColor: NSColor.labelColor]
        let cell = max(1, ("0" as NSString).size(withAttributes:attrs).width)
        let origin = text.textContainerOrigin.x + (text.textContainer?.lineFragmentPadding ?? 0)
        let x = convert(NSPoint(x:origin,y:0),from:text).x
        NSColor.controlBackgroundColor.withAlphaComponent(middle ? 0.88 : 1).setFill()
        bounds.fill()
        let start = max(0,Int(-x / cell))
        for i in start..<(start + Int(bounds.width/cell) + 2) {
            let digits = String((i/10 + 1)*10)
            let slot = i%10
            let ch = slot >= 10-digits.count ? String(digits.dropFirst(slot+digits.count-10).prefix(1)) : (slot == 4 ? "+" : ".")
            (ch as NSString).draw(at:NSPoint(x:x+CGFloat(i)*cell,y:1),withAttributes:attrs)
        }
    }
}

final class PreviewTextView: NSTextView {
    override func keyDown(with event: NSEvent) {
        if let editor = delegate as? Editor, editor.visibility == "HEX",
           event.modifierFlags.intersection([.command,.control,.option]).isEmpty,
           let key = event.characters, key.count == 1, let digit = key.first?.asciiValue,
           digit >= 32 && digit < 127 {
            editor.overwriteHex(Int32(digit))
        } else {
            super.keyDown(with:event)
        }
    }
}

final class EditorTextView: NSTextView {
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        (delegate as? Editor)?.highlight()
    }
}

// Keep the scrollbar gutter visible even when the entire document fits.
private final class EditorScroller: NSScroller {
    override class var isCompatibleWithOverlayScrollers: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if !isEnabled {
            NSColor.labelColor.withAlphaComponent(0.10).setFill()
            bounds.fill()
        }
        NSColor.separatorColor.setStroke()
        NSBezierPath(rect:bounds.insetBy(dx:0.5,dy:0.5)).stroke()
    }
}

final class EditorWindow: NSWindow {
    weak var editor: Editor?
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown,
           event.modifierFlags.intersection([.command,.control,.option]).isEmpty,
           let code = event.charactersIgnoringModifiers?.unicodeScalars.first?.value,
           (0xf704...0xf71b).contains(code),
           editor?.functionKey(Int(code-0xf704)+1, shifted:event.modifierFlags.contains(.shift)) == true {
            return
        }
        super.sendEvent(event)
    }
}

@objc(Editor) class Editor: NSDocument, NSTextViewDelegate, NSTextFieldDelegate {
    let view = EditorTextView()
    let filtered = PreviewTextView()
    let ruler = ColumnRuler()
    let rulerSpace = NSView()
    var rulerHeight: NSLayoutConstraint?
    var rulerPosition: NSLayoutConstraint?
    func updateRuler() {
        guard let scroll = view.enclosingScrollView else { return }
        let height = ceil((view.font?.boundingRectForFont.height ?? 16) + 4)
        rulerHeight?.constant = height
        rulerSpace.isHidden = ruler.isHidden || ruler.middle
        rulerPosition?.isActive = false
        rulerPosition = ruler.middle ? ruler.centerYAnchor.constraint(equalTo:scroll.centerYAnchor)
                                      : ruler.bottomAnchor.constraint(equalTo:scroll.topAnchor)
        rulerPosition?.isActive = true
        ruler.needsDisplay = true
    }
    let filterScroll = NSScrollView()
    var visibility = ""
    let command = NSTextField()
    let status = NSTextField(labelWithString: "")
    let pfline = NSTextField(labelWithString:"")
    var bindings = [Int:String]()
    var shiftLegend = false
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

    @objc func runMenuCommand(_ sender: NSMenuItem) {
        if let command = sender.representedObject as? String { performCommand(command) }
    }

    func refreshMenuRow() {
        for button in menuRow.arrangedSubviews { button.removeFromSuperview() }
        menuRow.isHidden = !menuRowPreference.visible
        menuRow.spacing = 2
        for item in menus.items.dropFirst() {
            guard let menu = item.submenu else { continue }
            let button = MenuHeading(title: menu.title, target: self, action: #selector(dropDown(_:)))
            button.isBordered = false
            button.font = .systemFont(ofSize: 13, weight: .medium)
            button.widthAnchor.constraint(equalToConstant: button.intrinsicContentSize.width + 16).isActive = true
            menuRow.addArrangedSubview(button)
        }
    }

    func buildControls() {
        refreshMenuRow()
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

    func heading(at screenPoint: NSPoint) -> MenuHeading? {
        guard let window = menuRow.window, !menuRow.isHiddenOrHasHiddenAncestor else { return nil }
        let point = window.convertPoint(fromScreen:screenPoint)
        return menuRow.arrangedSubviews.compactMap { $0 as? MenuHeading }.first {
            $0.bounds.contains($0.convert(point,from:nil))
        }
    }

    @objc func dropDown(_ sender: MenuHeading) {
        trackMenus(from:sender) { NSEvent.mouseLocation }
    }

    func trackMenus(from sender: MenuHeading, pointer: @escaping () -> NSPoint) {
        var next: MenuHeading? = sender
        while let button = next, let window = button.window, !menuRow.isHidden,
              let source = menus.items.compactMap(\.submenu).first(where: { $0.title == button.title }) {
            next = nil
            let popup = localMenu(source)
            button.menuOpen = true
            // AppKit runs a nested tracking loop while a popup is open.
            // End it before presenting the next menu so Escape dismisses the entire session.
            var last = pointer()
            let timer = Timer(timeInterval:1.0/60, repeats:true) { [weak self] _ in
                let point = pointer()
                guard point != last else { return }
                last = point
                guard let other = self?.heading(at:point), other !== button else { return }
                next = other
                popup.cancelTrackingWithoutAnimation()
            }
            RunLoop.main.add(timer,forMode:.eventTracking)
            let rect = window.convertToScreen(button.convert(button.bounds,to:nil))
            let selected = popup.popUp(positioning:nil,at:NSPoint(x:rect.minX,y:rect.minY),in:nil)
            timer.invalidate()
            button.finishTracking()
            if selected { break }
        }
    }

    @objc func tool(_ sender: NSButton) {
        for menu in menus.items.compactMap(\.submenu) {
            if let item = menu.item(withTitle: sender.title), item.representedObject == nil, let action = item.action {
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
        panel.message = "Choose a trusted X2 (.x), Level B (.crexx), filter (.rexx) or EPM (.E) macro to change the selection or current line."
        if panel.runModal() == .OK, let url = panel.url {
            performCommand("macro " + url.path)
        }
    }
    func performCommand(_ request: String) {
        do { try execute(request) } catch { presentError(error) }
    }
    @objc func previousFile(_ sender: Any) { performCommand("prev") }
    @objc func nextFile(_ sender: Any) { performCommand("next") }
    @objc func showCommands(_ sender: Any) { command.selectText(nil) }
    @objc func showHelp(_ sender: Any) {
        let alert = NSAlert()
        alert.messageText = "nepm  •  New EPM"
        alert.informativeText = """
        Press Esc for the command line. Return runs a command. ↑ and ↓ recall commands.

        os command / !command     Run a shell command
        keys        Show function keys
        key F12 = retrieve     Recall older commands
        key F11 = retrieve +   Recall newer commands
        e path     Open a file
        s / q        Save / close
        n / p        Next / previous file
        f text       Find text
        g 42         Go to line 42
        splitj        Split and rejoin in place
        ts / tf72    Split text / reflow to column 72
        upper      Uppercase selection or line
        link path.e     Load E commands
        colour     Run a Level B popup macro
        macro path.rexx     Run a trusted cREXX filter
        macro xupper     Run an X2 .x macro
        """
        alert.runModal()
    }

    override func makeWindowControllers() {
        let w = EditorWindow(contentRect: NSMakeRect(0,0,850,590),
                         styleMask: [.titled,.closable,.resizable,.miniaturizable], backing: .buffered, defer: false)
        w.editor = self
        w.appearance = NSApp.appearance
        addWindowController(NSWindowController(window: w))
        let scroll = NSScrollView()
        scroll.scrollerStyle = .legacy
        scroll.autohidesScrollers = false
        scroll.verticalScroller = EditorScroller(frame:NSRect(x:0,y:0,width:16,height:100))
        scroll.horizontalScroller = EditorScroller(frame:NSRect(x:0,y:0,width:100,height:16))
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        view.isRichText = false
        view.allowsUndo = true
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticSpellingCorrectionEnabled = false
        view.font = editorFont.font
        view.textContainerInset = NSSize(width: 12, height: 12)
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = true
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = false
        view.textContainer?.containerSize = view.maxSize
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
        pfline.isHidden = true
        pfline.lineBreakMode = .byTruncatingTail
        pfline.setContentCompressionResistancePriority(.defaultLow, for:.horizontal)
        rulerSpace.isHidden = true
        let stack = NSStackView(views: [menuRow, tools, rulerSpace, scroll, command, status, pfline])
        stack.spacing = 5
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.edgeInsets = NSEdgeInsets(top: 5,left: 8,bottom: 7,right: 8)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setHuggingPriority(.init(1), for: .vertical)
        scroll.setContentHuggingPriority(.init(1), for: .vertical)
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 100).isActive = true
        for item in [scroll,command,status,pfline] {
            item.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -16).isActive = true
        }
        let content = w.contentView!
        content.addSubview(stack)
        filtered.isEditable = false
        filtered.delegate = self
        filtered.isVerticallyResizable = true
        filtered.isHorizontallyResizable = true
        filtered.maxSize = view.maxSize
        filtered.textContainer?.widthTracksTextView = false
        filtered.textContainer?.containerSize = view.maxSize
        filterScroll.hasHorizontalScroller = true
        filtered.autoresizingMask = [.width]
        filterScroll.documentView = filtered
        filterScroll.hasVerticalScroller = true
        filterScroll.isHidden = true
        filterScroll.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(filterScroll)
        ruler.isHidden = true
        ruler.editor = self
        ruler.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(ruler)
        rulerHeight = ruler.heightAnchor.constraint(equalToConstant:20)
        rulerHeight?.isActive = true
        rulerSpace.heightAnchor.constraint(equalTo:ruler.heightAnchor).isActive = true
        ruler.leadingAnchor.constraint(equalTo:scroll.leadingAnchor).isActive = true
        ruler.trailingAnchor.constraint(equalTo:scroll.trailingAnchor).isActive = true
        for clip in [scroll.contentView,filterScroll.contentView] {
            clip.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(ruler,selector:#selector(ColumnRuler.refresh),
                name:NSView.boundsDidChangeNotification,object:clip)
        }
        updateRuler()
        NSLayoutConstraint.activate([
            filterScroll.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            filterScroll.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            filterScroll.topAnchor.constraint(equalTo: scroll.topAnchor),
            filterScroll.bottomAnchor.constraint(equalTo: scroll.bottomAnchor)
        ])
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
        if !visibility.isEmpty {
            status.stringValue = visibility == "HEX" ? "HEX    Overtype a digit    HEX OFF to exit" : "Filtered    RESET to edit"
            return
        }
        let s = view.string as NSString
        let offset = view.selectedRange().location
        let prefix = s.substring(to: offset)
        let line = 1 + prefix.filter { $0.isNewline }.count
        let column = 1 + prefix.reversed().prefix { !$0.isNewline }.count
        status.stringValue = "Ln \(line)   Col \(column)     UTF-8     \(colours ? syntax.mode : "Text")"
    }
    func textDidChange(_ notification: Notification) { clearFilter(); highlight(); position() }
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
        case "cancelOperation:": view.window?.makeFirstResponder(visibility.isEmpty ? view : filtered)
        case "insertNewline:":
            let request = textView.string.trimmingCharacters(in: .whitespaces)
            view.window?.makeFirstResponder(visibility.isEmpty ? view : filtered)
            command.stringValue = ""
            if !request.isEmpty {
                if request.split(separator:" ").first?.lowercased() != "retrieve" {
                    history.append(request)
                    index = history.count
                }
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
        buffer.filter.mask = visibility
        try buffer.run(body)
        try macroMenus.apply(buffer.menuOperations)
        let result = buffer.text
        if original.utf8.elementsEqual(result.utf8) == false {
            view.insertText(result, replacementRange:NSRange(location:0,length:original.utf16.count))
        }
        let keepSelection = !buffer.menuOperations.isEmpty && buffer.cursor == view.selectedRange().location
            && original.utf8.elementsEqual(result.utf8)
        let point = keepSelection ? view.selectedRange() : NSRange(location:buffer.cursor,length:0)
        view.setSelectedRange(point)
        view.scrollRangeToVisible(point)
        position()
        showFilter(buffer.filter.mask)
        if !buffer.message.isEmpty { status.stringValue = buffer.message }
    }

    func runX(_ spec: String) throws {
        guard view.isEditable else { throw Failure("Macro already running") }
        let text = view.string
        let range = view.selectedRange()
        let initialMask = visibility
        let filename = fileURL?.path ?? displayName ?? ""
        view.isEditable = false
        status.stringValue = "Running \(spec)…"
        DispatchQueue.global().async {
            let result = Result { try xMacro(spec,text:text,range:range,filename:filename,visibility:initialMask) }
            DispatchQueue.main.async {
                self.view.isEditable = true
                self.position()
                do {
                    let edit = try result.get()
                    guard self.view.string.utf8.elementsEqual(text.utf8) else {
                        throw Failure("Document changed during macro")
                    }
                    try macroMenus.apply(edit.menuOperations ?? [])
                    if !edit.text.utf8.elementsEqual(text.utf8) {
                        self.view.insertText(edit.text,replacementRange:NSRange(location:0,length:text.utf16.count))
                    }
                    let keepSelection = edit.menuOperations?.isEmpty == false && edit.offset == range.location
                        && edit.text.utf8.elementsEqual(text.utf8)
                    let caret = keepSelection ? range : NSRange(location:edit.offset,length:0)
                    self.view.setSelectedRange(caret)
                    self.view.scrollRangeToVisible(caret)
                    self.position()
                    self.showFilter(edit.visibility)
                    if !edit.message.isEmpty { self.status.stringValue = edit.message }
                } catch { self.presentError(error) }
            }
        }
    }

    func findLiteral(_ arg: String) throws {
        let text = view.string as NSString
        var range = view.selectedRange()
        let start = NSMaxRange(range)
        range = text.range(of:arg,options:.caseInsensitive,range:NSRange(location:start,length:text.length-start))
        if range.location == NSNotFound { range = text.range(of:arg,options:.caseInsensitive) }
        guard range.location != NSNotFound else { throw Failure("Text not found") }
        view.setSelectedRange(range)
        view.scrollRangeToVisible(range)
    }

    func clearFilter() {
        guard !visibility.isEmpty else { return }
        visibility = ""
        ruler.refresh()
        filterScroll.isHidden = true
        view.window?.makeFirstResponder(view)
        position()
    }

    func overwriteHex(_ digit: Int32) {
        guard visibility == "HEX", view.isEditable else { return }
        let offset = filtered.selectedRange().location
        let prefix = (filtered.string as NSString).substring(to:offset)
        let rows = prefix.components(separatedBy:"\n")
        let col = rows.last!.utf16.count
        let reply = String(cString:hex_edit(view.string,Int32(rows.count),Int32(col+1),digit))
        guard reply.first == "T" else {
            status.stringValue = String(reply.dropFirst())
            return
        }
        let value = String(reply.dropFirst())
        if value.utf8.elementsEqual(view.string.utf8) == false {
            clearFilter()
            view.insertText(value,replacementRange:NSRange(location:0,length:view.string.utf16.count))
        }
        showFilter("HEX",digitPosition:(rows.count-1,col+1))
    }

    func showFilter(_ value: String, digitPosition: (Int,Int)? = nil) {
        if value.isEmpty { clearFilter(); return }
        visibility = value
        filtered.string = String(cString: line_preview(view.string,value))
        filtered.font = view.font
        filterScroll.isHidden = false
        ruler.refresh()
        var offset = 0
        if value == "HEX" {
            let lines = filtered.string.components(separatedBy:"\n")
            let current = (view.string as NSString).substring(to:view.selectedRange().location).filter { $0.isNewline }.count
            let (row,col) = digitPosition ?? (current*3+1,0)
            let index = min(row,lines.count-1)
            offset = lines.prefix(index).reduce(0) { $0 + $1.utf16.count + 1 }
            offset += min(col,max(0,lines[index].utf16.count-1))
        }
        filtered.setSelectedRange(NSRange(location:offset,length:0))
        filtered.scrollRangeToVisible(filtered.selectedRange())
        view.window?.makeFirstResponder(filtered)
        position()
    }

    func filterLines(_ request: String) throws -> Bool {
        let active = visibility.isEmpty ? view : filtered
        if !visibility.isEmpty && request.lowercased().hasPrefix("mark ") && active.selectedRange().length == 0 {
            throw Failure("Select lines first")
        }
        let range = active.selectedRange()
        let source = active.string as NSString
        func row(_ offset: Int) -> Int32 {
            Int32(1 + source.substring(to: offset).filter { $0.isNewline }.count)
        }
        let reply = String(cString: line_filter(request,view.string,visibility,row(range.location),
                                                 row(max(range.location,NSMaxRange(range)-1))))
        let value = String(reply.dropFirst())
        switch reply.first {
        case "E": throw Failure(value)
        case "L": try findLiteral(value)
        case "R": clearFilter()
        case "V":
            showFilter(value)
        case "D","T":
            let retained = reply.first == "T" ? visibility : ""
            guard view.isEditable else { throw Failure("Document is read-only") }
            clearFilter()
            view.insertText(value,replacementRange:NSRange(location:0,length:view.string.utf16.count))
            showFilter(retained)
        case "C":
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(value,forType:.string)
        default: return false
        }
        return true
    }

    func functionKey(_ base: Int, shifted: Bool = false) -> Bool {
        let number = shifted && base <= 12 ? base+12 : base
        guard let action = bindings[number], view.isEditable else { return false }
        if command.currentEditor() != nil && action.split(separator:" ").first?.lowercased() != "retrieve" {
            return false
        }
        performCommand(action)
        return true
    }

    func keyCommand(_ op: String, _ arg: String) throws {
        if op == "retrieve" {
            guard ["", "-", "+"].contains(arg) else { throw Failure("Use RETRIEVE or RETRIEVE +") }
            index = min(history.count,max(0,index + (arg == "+" ? 1 : -1)))
            command.selectText(nil)
            let value = index == history.count ? "" : history[index]
            command.stringValue = value
            command.currentEditor()?.selectedRange = NSRange(location:value.utf16.count,length:0)
            return
        }
        if op == "keys" {
            let alert = NSAlert()
            alert.messageText = "Function keys"
            let scroll = NSScrollView(frame:NSRect(x:0,y:0,width:440,height:240))
            let list = NSTextView(frame:scroll.bounds)
            list.isEditable = false
            list.font = .monospacedSystemFont(ofSize:13,weight:.regular)
            list.string = (1...24).map { n in
                let label = n > 12 ? "F\(n) (Shift-F\(n-12))" : "F\(n)"
                return label + "\t" + (bindings[n] ?? "Unassigned")
            }.joined(separator:"\n")
            scroll.hasVerticalScroller = true
            scroll.documentView = list
            alert.accessoryView = scroll
            alert.runModal()
            return
        }
        if op == "key" {
            let fields = arg.split(separator:"=",maxSplits:1,omittingEmptySubsequences:false)
                .map { $0.trimmingCharacters(in:.whitespaces) }
            let input = fields[0].uppercased()
            let prefix = input.hasPrefix("SHIFT-") ? 6 : input.hasPrefix("S-") ? 2 : 0
            let key = String(input.dropFirst(prefix))
            guard let base = Int(key.dropFirst()), (1...(prefix == 0 ? 24 : 12)).contains(base),
                  key == "F\(base)", fields.last != "" else {
                throw Failure("Use KEY F1 through KEY F24, optionally followed by = command")
            }
            let n = prefix == 0 ? base : base+12
            let name = "F\(n)"
            if fields.count == 2 { bindings[n] = fields[1].lowercased() == "nop" ? nil : fields[1] }
            status.stringValue = name + "    " + (bindings[n] ?? "Unassigned")
        } else if ["","auto","normal","shift"].contains(arg.lowercased()) {
            shiftLegend = arg.lowercased() == "shift"
        } else { throw Failure("Use PFLINE AUTO or PFLINE SHIFT") }
        let visible = bindings.keys.sorted().filter { !shiftLegend || $0 > 12 }
        pfline.stringValue = visible.map { "F\($0) " + bindings[$0]! }.joined(separator:"    ")
        if shiftLegend && visible.isEmpty { pfline.stringValue = "Shift-F1 through Shift-F12 unassigned" }
        pfline.isHidden = pfline.stringValue.isEmpty
    }

    func execute(_ request: String) throws {
        let tokens = request.split(separator:" ",maxSplits:1)
        let op = tokens.first?.lowercased() ?? ""
        if op == "os" || op.hasPrefix("!") {
            let line = request.trimmingCharacters(in:.whitespaces)
            let shell = line.dropFirst(op == "os" ? 2 : 1).trimmingCharacters(in:.whitespaces)
            guard !shell.isEmpty else { throw Failure("Use OS command or !command") }
            let directory = fileURL?.deletingLastPathComponent()
            status.stringValue = "Running OS command…"
            DispatchQueue.global().async {
                let result = Result { try shellOutput(shell,in:directory) }
                DispatchQueue.main.async {
                    do {
                        let (code,output) = try result.get()
                        self.status.stringValue = "OS exit \(code)"
                        let alert = NSAlert()
                        alert.messageText = self.status.stringValue
                        let scroll = NSScrollView(frame:NSRect(x:0,y:0,width:580,height:320))
                        let list = NSTextView(frame:scroll.bounds)
                        list.isEditable = false
                        list.font = .monospacedSystemFont(ofSize:13,weight:.regular)
                        list.string = output
                        scroll.hasVerticalScroller = true
                        scroll.documentView = list
                        alert.accessoryView = scroll
                        alert.runModal()
                    } catch { self.presentError(error) }
                }
            }
            return
        }
        if Paragraph.handles(op) {
            guard view.isEditable else { throw Failure("Document is read-only") }
            let original = view.string
            let (value,point) = try Paragraph.apply(request,original,view.selectedRange().location,visibility)
            if !original.utf8.elementsEqual(value.utf8) {
                view.breakUndoCoalescing()
                view.insertText(value,replacementRange:NSRange(location:0,length:original.utf16.count))
                view.breakUndoCoalescing()
                view.undoManager?.setActionName(op == "splitj" ? "Split/Join" : op.hasPrefix("ts") ? "Text Split" : "Text Flow")
            }
            view.setSelectedRange(NSRange(location:point,length:0))
            view.scrollRangeToVisible(view.selectedRange())
            return
        }
        if op == "columns" || op == "cols" {
            let arg = tokens.dropFirst().first?.trimmingCharacters(in:.whitespaces).lowercased() ?? ""
            switch arg {
            case "": ruler.isHidden.toggle(); ruler.middle = false
            case "off": ruler.isHidden = true
            case "on","top","mid","middle": ruler.isHidden = false; ruler.middle = arg.hasPrefix("mid")
            default: throw Failure("Use COLUMNS ON, MIDDLE or OFF")
            }
            updateRuler()
            return
        }
        if ["retrieve","keys","key","pfline"].contains(op) {
            try keyCommand(op,tokens.count > 1 ? tokens[1].trimmingCharacters(in:.whitespaces) : "")
            return
        }
        if ["hex","all","x","exclude","show","reset","f","find","del","delete","mark","c","change"].contains(op),
           try filterLines(request) { return }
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
        if parts.first != "macro" && parts.first != "error" { clearFilter() }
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
        case "find": try findLiteral(arg)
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
                try runX(arg.contains("/") && ["x","crexx"].contains(path.pathExtension.lowercased()) ? path.path : arg)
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
            if let name = tokens.first, !name.contains("."), namedMacroPath(String(name)) != nil {
                try runX(request)
                return
            }
            throw Failure(arg)
        default: throw Failure(arg)
        }
    }
}

if CommandLine.arguments.contains("--test") || CommandLine.arguments.contains("--smoke") {
    let (code, output) = try shellOutput("printf 'MiX  Case' | cat; printf err >&2; exit 7",in:nil)
    precondition(code == 7 && output == "MiX  Caseerr")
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
    try testXHost()
    let x = try xMacro("xupper",text:"λabc\r\nsecond",range:NSRange(location:1,length:0),filename:"demo")
    precondition(x.text == "ΛABC\r\nsecond" && x.offset == 1)
    print("nepm tests passed")
    exit(0)
}

final class AppearanceController: NSObject {
    let menu = NSMenu(title: "Appearance")
    let defaults: UserDefaults
    private let key = "EditorAppearance"
    private let modes: [(String, NSAppearance.Name?)] = [
        ("Follow System", nil), ("Light", .aqua), ("Dark", .darkAqua)
    ]

    init(defaults: UserDefaults) {
        self.defaults = defaults
        super.init()
        for (index, mode) in modes.enumerated() {
            let item = menu.addItem(withTitle: mode.0, action: #selector(selectMode(_:)), keyEquivalent: "")
            item.tag = index
            item.target = self
        }
        restore()
    }

    func restore() {
        let saved = defaults.string(forKey: key)
        let index = modes.firstIndex { $0.1?.rawValue == saved } ?? 0
        NSApp.appearance = modes[index].1.flatMap { NSAppearance(named: $0) }
        for window in NSApp.windows where window.windowController?.document is Editor {
            window.appearance = NSApp.appearance
        }
        for item in menu.items { item.state = item.tag == index ? .on : .off }
    }

    @objc func selectMode(_ sender: NSMenuItem) {
        defaults.set(modes[sender.tag].1?.rawValue, forKey: key)
        restore()
    }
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
let applicationMenu = menu("nepm",[("About nepm","showBuildInfo:",""),("Quit nepm","terminate:","q")])
applicationMenu.insertItem(.separator(), at: 1)
_ = menu("File",[("New","newDocument:","n"),("Open…","openDocument:","o"),("Close","performClose:","w"),("Save","saveDocument:","s"),("Save As…","saveDocumentAs:","S")])
_ = menu("Edit",[("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")])
_ = menu("Search",[("Find…","findText:","f"),("Go to Line…","goToLine:","l")])
let viewMenu = menu("View",[("Toggle Syntax Colours","toggleColours:",""),("Command Line","showCommands:","/")])
let smokeSuite = "nepm.smoke." + UUID().uuidString
let appearanceController = AppearanceController(defaults: CommandLine.arguments.contains("--smoke")
    ? UserDefaults(suiteName: smokeSuite)! : .standard)
let menuRowPreference = MenuRowPreference(defaults:appearanceController.defaults)
viewMenu.addItem(menuRowPreference.item)
viewMenu.addItem(withTitle: "Appearance", action: nil, keyEquivalent: "").submenu = appearanceController.menu
private let paletteController = PaletteController(defaults:appearanceController.defaults)
viewMenu.addItem(withTitle:"Syntax Palette",action:nil,keyEquivalent:"").submenu = paletteController.menu
private let editorFont = EditorFont(defaults:appearanceController.defaults)
editorFont.install(in:viewMenu)
_ = menu("Macro",[("Run Macro…","runMacro:","R"),("Link E Commands…","linkE:","")])
app.windowsMenu = menu("Window",[("Next File","nextFile:","]"),("Previous File","previousFile:","["),("Minimize","performMiniaturize:","m")])
_ = menu("Help",[("nepm Commands","showHelp:","?")])
app.mainMenu = menus
_ = NSDocumentController.shared
if CommandLine.arguments.contains("--smoke") {
    let doc = try NSDocumentController.shared.openUntitledDocumentAndDisplay(false) as! Editor
    try doc.read(from: Data("say 'Hello'\nexit".utf8), ofType: "Text")
    doc.makeWindowControllers()
    doc.showWindows()
    RunLoop.current.run(until:Date().addingTimeInterval(0.15))
    precondition(doc.menuRow.arrangedSubviews.count == 7)
    precondition(doc.tools.arrangedSubviews.compactMap { $0 as? NSButton }.count == 13)
    doc.view.window?.contentView?.layoutSubtreeIfNeeded()
    precondition(doc.view.enclosingScrollView!.bounds.height > 200)
    let scroll = doc.view.enclosingScrollView!
    precondition(scroll.scrollerStyle == .legacy && !scroll.autohidesScrollers)
    let bars = [scroll.verticalScroller!,scroll.horizontalScroller!]
    for bar in bars {
        precondition(bar is EditorScroller && !bar.isHiddenOrHasHiddenAncestor && !bar.visibleRect.isEmpty)
    }
    let rulerText = doc.view.string
    try doc.execute("columns on")
    doc.view.window!.contentView!.layoutSubtreeIfNeeded()
    precondition(!doc.ruler.isHidden && !doc.rulerSpace.isHidden)
    try doc.execute("cols middle")
    doc.view.window!.contentView!.layoutSubtreeIfNeeded()
    precondition(doc.ruler.middle && doc.rulerSpace.isHidden)
    try doc.execute("columns off")
    precondition(doc.ruler.isHidden && doc.view.string == rulerText)
    let originalText = doc.view.string
    doc.view.string = String(repeating:"x",count:500) + String(repeating:"\nline",count:200)
    doc.view.layoutManager?.ensureLayout(for:doc.view.textContainer!)
    precondition(doc.view.frame.width > scroll.contentSize.width)
    precondition(doc.view.frame.height > scroll.contentSize.height)
    doc.view.window!.displayIfNeeded()
    for bar in bars {
        precondition(bar.isEnabled && !bar.rect(for:.knob).isEmpty)
    }
    doc.view.string = originalText
    let window = doc.view.window!
    func checkControls() {
        for control in doc.menuRow.arrangedSubviews + doc.tools.arrangedSubviews + [doc.command, doc.status] {
            precondition(control.window === window && !control.isHiddenOrHasHiddenAncestor)
            precondition(!control.visibleRect.isEmpty, "Control has no visible area: \(control)")
        }
    }
    checkControls()
    let rowToggle = doc.localMenu(viewMenu).item(withTitle:"Show Menu Row")!
    let originalHeight = doc.view.enclosingScrollView!.bounds.height
    precondition(NSApp.sendAction(rowToggle.action!,to:rowToggle.target,from:rowToggle))
    window.contentView!.layoutSubtreeIfNeeded()
    precondition(doc.menuRow.isHidden && menuRowPreference.item.state == .off)
    precondition(!MenuRowPreference(defaults:appearanceController.defaults).visible)
    precondition(doc.view.enclosingScrollView!.bounds.height > originalHeight)
    precondition(NSApp.sendAction(menuRowPreference.item.action!,to:menuRowPreference,from:menuRowPreference.item))
    window.contentView!.layoutSubtreeIfNeeded()
    checkControls()
    let headings = doc.menuRow.arrangedSubviews.compactMap { $0 as? MenuHeading }
    func center(_ heading: MenuHeading) -> NSPoint {
        let rect = window.convertToScreen(heading.convert(heading.bounds,to:nil))
        return NSPoint(x:rect.midX,y:rect.midY)
    }
    for button in headings { precondition(doc.heading(at:center(button)) === button) }
    if CommandLine.arguments.contains("--hover") {
        window.makeKeyAndOrderFront(nil)
        var opened = [String]()
        var current: NSMenu?
        let observer = NotificationCenter.default.addObserver(forName:NSMenu.didBeginTrackingNotification,
                                                               object:nil,queue:nil) { note in
            guard let popup = note.object as? NSMenu else { return }
            current = popup
            opened.append(popup.title)
        }
        let deadline = Date().addingTimeInterval(2)
        let dismiss = Timer(timeInterval:0.05,repeats:true) { _ in
            if opened.count >= 2 || Date() > deadline { current?.cancelTrackingWithoutAnimation() }
        }
        RunLoop.main.add(dismiss,forMode:.eventTracking)
        doc.trackMenus(from:headings[0]) { center(headings[opened.isEmpty ? 0 : 1]) }
        dismiss.invalidate()
        NotificationCenter.default.removeObserver(observer)
        precondition(opened == ["File","Edit"])
        precondition(!headings.contains { $0.menuOpen })
        print("Menu tracking test passed")
    }
    window.setContentSize(NSSize(width: 650, height: 400))
    window.contentView!.layoutSubtreeIfNeeded()
    precondition(doc.view.enclosingScrollView!.bounds.height > 240)
    checkControls()
    window.setContentSize(NSSize(width: 600, height: 280))
    window.contentView!.layoutSubtreeIfNeeded()
    checkControls()
    precondition(doc.view.frame.width > 500)
    func waitForMacro() {
        let until = Date().addingTimeInterval(10)
        while !doc.view.isEditable && Date() < until {
            RunLoop.current.run(until:Date().addingTimeInterval(0.02))
        }
        precondition(doc.view.isEditable)
    }
    try doc.execute("link " + projectRoot + "/macros/tools.e")
    doc.view.setSelectedRange(NSRange(location:0,length:3))
    try doc.execute("toolsmenu")
    try doc.execute("toolsmenu")
    precondition(doc.view.selectedRange().length == 3)
    precondition(doc.menuRow.arrangedSubviews.count == 8)
    let toolsMenu = menus.item(withTitle:"Tools")!.submenu!
    precondition(toolsMenu.numberOfItems == 2)
    let longest = doc.localMenu(toolsMenu).items[1]
    precondition(longest.target === doc)
    precondition(NSApp.sendAction(longest.action!, to:longest.target, from:longest))
    waitForMacro()
    precondition(doc.status.stringValue.contains("Longest line"))
    do {
        try macroMenus.apply([["buildsubmenu","tools","12","Bad"],["showmenu","missing"]])
        preconditionFailure("Accepted an invalid menu")
    } catch { precondition(menus.item(withTitle:"Bad") == nil) }
    doc.view.setSelectedRange(NSRange(location:0,length:3))
    try doc.execute("datemenu")
    waitForMacro()
    precondition(doc.view.selectedRange().length == 3)
    precondition(menus.item(withTitle:"Tools") == nil)
    let editMenu = menus.item(withTitle:"Edit")!.submenu!
    precondition(editMenu.item(withTitle:"Insert ISO Date") != nil)
    try doc.execute("resetmenu")
    waitForMacro()
    precondition(editMenu.item(withTitle:"Insert ISO Date") == nil)
    precondition(doc.menuRow.arrangedSubviews.count == 7)
    let local = doc.localMenu(menus.item(withTitle: "View")!.submenu!)
    let choices = local.item(withTitle: "Appearance")!.submenu!
    for (index, expected) in [(2, NSAppearance.Name.darkAqua), (1, .aqua)] {
        let item = choices.items[index]
        precondition(NSApp.sendAction(item.action!, to: item.target, from: item))
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
        precondition(app.appearance?.name == expected)
        precondition(doc.view.effectiveAppearance.bestMatch(from: [.darkAqua,.aqua]) == expected)
        app.appearance = nil
        appearanceController.restore()
        precondition(app.appearance?.name == expected)
        precondition(appearanceController.menu.items[index].state == .on)
    }
    appearanceController.selectMode(choices.items[0])
    precondition(app.appearance == nil)
    appearanceController.selectMode(choices.items[1])
    let paletteMenu = local.item(withTitle:"Syntax Palette")!.submenu!
    func choosePalette(_ index: Int) {
        let item = paletteMenu.items[index]
        precondition(NSApp.sendAction(item.action!,to:item.target,from:item))
        precondition(paletteController.menu.items[index].state == .on)
    }
    func ink(_ token: String) -> NSColor? {
        let index = (doc.view.string as NSString).range(of:token).location
        return doc.view.layoutManager?.temporaryAttribute(.foregroundColor,atCharacterIndex:index,effectiveRange:nil) as? NSColor
    }
    let previous = doc.view.string
    let savedSelection = doc.view.selectedRange()
    let edited = doc.isDocumentEdited
    let originalInk = ink("say")
    local.performActionForItem(at:local.indexOfItem(withTitle:"Font…"))
    let panel = NSFontPanel.shared
    precondition(panel.isVisible)
    panel.orderOut(nil)
    let proportional = NSFont(name:"Helvetica",size:18)!
    editorFont.apply(proportional)
    let second = try NSDocumentController.shared.openUntitledDocumentAndDisplay(false) as! Editor
    second.makeWindowControllers()
    precondition(second.view.font == proportional)
    precondition(doc.view.font == proportional && !proportional.isFixedPitch)
    precondition(EditorFont(defaults:appearanceController.defaults).font == proportional)
    for (title,size) in [("Increase Font Size",19),("Decrease Font Size",18),("Reset Font",15)] {
        local.performActionForItem(at:local.indexOfItem(withTitle:title))
        precondition(doc.view.font?.pointSize == CGFloat(size))
        precondition(second.view.font == doc.view.font)
        precondition(doc.view.string == previous && doc.view.selectedRange() == savedSelection)
        precondition(doc.isDocumentEdited == edited && ink("say") == originalInk)
    }
    precondition(doc.view.font == NSFont.monospacedSystemFont(ofSize:15,weight:.regular))
    second.close()
    func paneBrightness() -> CGFloat {
        window.displayIfNeeded()
        let rect = NSRect(x:2,y:2,width:4,height:4)
        let image = doc.view.bitmapImageRepForCachingDisplay(in:rect)!
        doc.view.cacheDisplay(in:rect,to:image)
        return image.colorAt(x:1,y:1)!.usingColorSpace(.sRGB)!.brightnessComponent
    }
    try doc.read(from:Data("start: say 'Hello' 42 myVar 'FF'x /* note */".utf8),ofType:"Text")
    for index in paletteMenu.items.indices {
        choosePalette(index)
        let light = doc.view.backgroundColor
        precondition(paneBrightness() > 0.8)
        let solarized = paletteMenu.items[index].title == "Solarized"
        if solarized { precondition(light == paletteColor(0xfdf6e3)) }
        choices.performActionForItem(at:2)
        RunLoop.current.run(until: Date(timeIntervalSinceNow:0.05))
        let canvas = doc.view.backgroundColor
        precondition(paneBrightness() < 0.7)
        precondition(canvas.usingColorSpace(.sRGB)!.brightnessComponent < 0.7)
        precondition(doc.view.enclosingScrollView?.backgroundColor == canvas)
        precondition(doc.view.insertionPointColor != canvas && ink("say") != canvas)
        if solarized {
            precondition(canvas == paletteColor(0x002b36) && ink("say") == solarizedPalette[12])
        }
        doc.toggleColours(doc)
        precondition(doc.view.backgroundColor == canvas && ink("say") == nil)
        doc.toggleColours(doc)
        choices.performActionForItem(at:1)
        RunLoop.current.run(until: Date(timeIntervalSinceNow:0.05))
        precondition(doc.view.backgroundColor == light)
        precondition(paneBrightness() > 0.8)
    }
    for (i,pair) in lpexPalettes.enumerated() {
        choosePalette(i+1)
        let palette = pair.1
        appearanceController.selectMode(choices.items[palette[15].brightnessComponent > 0.8 ? 1 : 2])
        RunLoop.current.run(until: Date(timeIntervalSinceNow:0.05))
        precondition(doc.view.backgroundColor == palette[15] && doc.view.insertionPointColor == palette[0])
        precondition(ink("say") == palette[9] && ink("Hello") == palette[0])
        precondition(ink("42") == palette[4] && ink("myVar") == palette[1])
        precondition(ink("note") == palette[3] && ink("FF") == palette[4])
        precondition(doc.view.layoutManager?.temporaryAttribute(.underlineStyle,atCharacterIndex:0,effectiveRange:nil) != nil)
        precondition(PaletteController(defaults:appearanceController.defaults).colors == palette)
    }
    appearanceController.selectMode(choices.items[1])
    choosePalette(0)
    precondition(doc.view.backgroundColor == NSColor.textBackgroundColor)
    precondition(doc.view.layoutManager?.temporaryAttribute(.underlineStyle,atCharacterIndex:0,effectiveRange:nil) == nil)
    try doc.read(from:Data(previous.utf8),ofType:"Text")
    appearanceController.defaults.removePersistentDomain(forName: smokeSuite)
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
    for ext in ["sim","SIMULA"] {
        doc.fileURL = URL(fileURLWithPath:"/tmp/keyword-test."+ext)
        try doc.read(from:Data("BeGiN comment 😀\ninteger; commentCount := 1.5&&-2; ! note; OutText(\"!\"); END demo;".utf8),ofType:"Text")
        choosePalette(1)
        let palette = lpexPalettes[0].1
        precondition(ink("BeGiN") == palette[9] && ink("integer") == palette[3])
        precondition(ink("commentCount") != palette[3] && ink("&&") == palette[4])
        precondition(ink("note") == palette[3] && ink("!\"") == palette[5])
        precondition(ink("END") == palette[9] && ink("demo") == palette[3])
        choosePalette(0)
    }
    doc.fileURL = URL(fileURLWithPath:"/tmp/keyword-test.c")
    try doc.read(from:Data("😀 int n; /* one\ntwo */".utf8),ofType:"Text")
    choosePalette(1)
    precondition(ink("int") == paletteColor(0x0000ff) && ink("one") == paletteColor(0x0092aa))
    choosePalette(0)
    appearanceController.defaults.removePersistentDomain(forName: smokeSuite)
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
        // Like nx2, keep the DSLSH badge stable during subsequent parses.
        try doc.read(from:Data("options levelb\nsay 42".utf8),ofType:"Text")
        doc.position()
        precondition(doc.status.stringValue.hasSuffix("DSLSH"))
        choosePalette(4)
        doc.position()
        let paletteTimeout = Date().addingTimeInterval(15)
        while !doc.status.stringValue.hasSuffix("DSLSH") && Date() < paletteTimeout {
            RunLoop.current.run(until:Date().addingTimeInterval(0.05))
        }
        precondition(doc.status.stringValue.hasSuffix("DSLSH"))
        precondition(ink("42") == paletteController.lpexColors(dark:false)?[4])
        appearanceController.defaults.removePersistentDomain(forName: smokeSuite)
        print("DSLSH document test passed")
    }
    doc.view.string = "skip\nO'Brien\nwarn\n"
    try doc.execute("X ALL")
    try doc.execute("F 'O'Brien' ALL")
    try doc.execute("F \"warn\" ALL")
    precondition(doc.visibility == "-++")
    try doc.execute("DEL ALL X")
    precondition(doc.view.string == "O'Brien\nwarn\n")
    try doc.execute("link " + projectRoot + "/macros/filter.e")
    try doc.execute("showmatches warn")
    precondition(doc.visibility == "-+")
    try doc.execute("C /r/R/*")
    precondition(doc.visibility == "-+" && doc.view.string == "O'Brien\nwaRn\n")
    try doc.execute("keeponlyvisible")
    precondition(doc.view.string == "waRn\n" && doc.visibility.isEmpty)
    doc.view.string = "ABC\nxyz"
    doc.view.setSelectedRange(NSRange(location:0,length:0))
    try doc.execute("HEX ON")
    precondition(doc.filtered.string == "ABC\n444\n123\nxyz\n777\n89A")
    doc.overwriteHex(54)
    precondition(doc.view.string == "aBC\nxyz")
    try doc.execute("HEX")
    precondition(doc.visibility.isEmpty)
    doc.view.undoManager?.undo()
    precondition(doc.view.string == "ABC\nxyz")
    try doc.execute("KEY F12 = retrieve")
    try doc.execute("KEY F11 = retrieve +")
    doc.history = ["g 1","g 2"]
    doc.index = 2
    for (number,expected) in [(12,"g 2"),(12,"g 1"),(11,"g 2")] {
        precondition(doc.functionKey(number) && doc.command.stringValue == expected)
    }
    precondition(doc.pfline.stringValue.contains("F12 retrieve"))
    try doc.execute("KEY SHIFT-F1 = retrieve")
    try doc.execute("KEY S-F12 = retrieve +")
    try doc.execute("PFLINE SHIFT")
    precondition(doc.pfline.stringValue == "F13 retrieve    F24 retrieve +")
    precondition(doc.functionKey(1,shifted:true) && doc.command.stringValue == "g 1")
    precondition(doc.functionKey(24) && doc.command.stringValue == "g 2")
    doc.view.string = "one two\nthree\n\nfour"
    doc.view.setSelectedRange(NSRange(location:3,length:0))
    try doc.execute("SPLITJ")
    precondition(doc.view.string == "one\n two\nthree\n\nfour" && doc.view.selectedRange().location == 3)
    try doc.execute("SPLITJ")
    precondition(doc.view.string == "one two\nthree\n\nfour" && doc.view.selectedRange().location == 3)
    try doc.execute("TS0")
    precondition(doc.view.string == "one\ntwo\nthree\n\nfour" && doc.view.selectedRange().location == 4)
    // AppKit groups undo operations by event. Simulate separate command entries.
    RunLoop.current.run(until: Date(timeIntervalSinceNow:0.05))
    try doc.execute("TF12")
    precondition(doc.view.string == "one\ntwo three\n\nfour")
    doc.view.undoManager?.undo()
    precondition(doc.view.string == "one\ntwo\nthree\n\nfour")
    print("Document smoke test passed")
    exit(0)
}
class Startup: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    @objc func showBuildInfo(_ sender: Any) {
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "nepm",
            .applicationVersion: "Built " + buildStamp,
            .version: ""
        ])
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if NSDocumentController.shared.documents.isEmpty {
            NSDocumentController.shared.newDocument(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }
}
let startup = Startup()
app.delegate = startup
applicationMenu.items[0].target = startup
app.run()
