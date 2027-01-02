// Compiled into a separate copy of the AppKit host by screenshots.sh.
// Use the smoke-test preferences suite, never the reader's defaults.
if CommandLine.arguments.contains("--figures") {
    let root = URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
    let target = root.appendingPathComponent("build/manual/captures")
    func settle(_ delay:Double) async { try? await Task.sleep(nanoseconds:UInt64(delay*1e9)) }
    @MainActor func capture(_ w:NSWindow, _ name:String) async throws {
        w.center()
        app.activate(ignoringOtherApps:true)
        w.makeKeyAndOrderFront(nil)
        await settle(0.25)
        let file = target.appendingPathComponent(name + ".png")
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        let p = Process()
        p.executableURL = URL(fileURLWithPath:"/usr/sbin/screencapture")
        p.arguments = ["-x","-o","-l",String(w.windowNumber),file.path]
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw Failure("Cannot capture " + name) }
        w.orderOut(nil)
    }
    @MainActor func figures() async throws {
        app.activate(ignoringOtherApps:true)
        await settle(0.4)
        paletteController.selectPalette(paletteController.menu.item(withTitle:"Solarized")!)
        let orders = [
            "Customer         Stock                   Count      Price",
            "Adams            Green covers               12      18.00",
            "Bell             White cards                24      12.00",
            "Cole             Blue covers                36      54.00",
            "Davis            White paper                48      24.00",
            "Evans            Buff paper                 60      30.00",
            "Foster           Green cards                72      36.00",
            "Gray             Blue labels                84      42.00",
            "Hill             White labels               96      48.00"]
        for dark in [false,true] {
            appearanceController.selectMode(appearanceController.menu.items[dark ? 2 : 1])
            let prefix = dark ? "docs/screenshots/" : "doc/nepm/images/"
            let names = ["nepm-macos","nepm-tools"] + (dark ? [] : ["columns-middle","columns-top","hex"])
            for name in names {
                let doc = try NSDocumentController.shared.openUntitledDocumentAndDisplay(false) as! Editor
                let columns = name.hasPrefix("columns")
                let file = columns ? "orders.rexx" : name == "hex" ? "bytes.txt" : name == "nepm-tools" ? "macros/tools.e" : "nepm.rexx"
                let url = root.appendingPathComponent(file)
                var lines = orders
                if name == "columns-middle" { lines.insert(contentsOf:["",""],at:5) }
                let data = try columns ? Data(lines.joined(separator:"\n").utf8) :
                    name == "hex" ? Data("ABC\nBlue paper\nCafé".utf8) : Data(contentsOf:url)
                try doc.read(from:data,ofType:"Text")
                doc.fileURL = url
                doc.makeWindowControllers()
                let w = doc.windowControllers[0].window!
                w.setContentSize(NSSize(width:columns ? 770 : 860,height:name == "nepm-macos" ? 560 : 365))
                doc.showWindows()
                await settle(0.15)
                if columns {
                    doc.view.setSelectedRange(NSRange(location:17,length:0))
                    try doc.execute(name == "columns-top" ? "cols on" : "cols middle")
                } else if name == "hex" {
                    try doc.execute("hex on")
                } else if name == "nepm-tools" {
                    try doc.execute("link " + url.path)
                    try doc.execute("toolsmenu")
                    doc.command.stringValue = "macro resetmenu"
                }
                try await capture(w,prefix+name)
                if name == "nepm-tools" { macroMenus = MacroMenus(); macroMenus.render() }
                doc.close()
            }
            // Render the preserved terminal cell captures in real NSWindows.
            let folder = root.appendingPathComponent("build/manual/nx2")
            let images = try FileManager.default.contentsOfDirectory(atPath:"doc/nx2/images")
                .filter { $0.hasSuffix(".tex") }.map { String($0.dropLast(4)) }.sorted()
            let screens = dark ? ["screen","help-index","eos2"] : ["screen","hex","help-index"] + images
            for name in screens {
                let pdf = folder.appendingPathComponent((dark ? "dark-" : "") + name + ".pdf")
                guard let image = NSImage(contentsOf:pdf) else { throw Failure("Missing " + pdf.path) }
                let size = NSSize(width:round(image.size.width*2),height:round(image.size.height*2))
                let w = NSWindow(contentRect:NSRect(origin:.zero,size:size),
                    styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
                w.appearance = app.appearance
                w.title = "nx2"
                let view = NSImageView(frame:NSRect(origin:.zero,size:size))
                view.imageScaling = .scaleAxesIndependently
                view.image = image
                w.contentView = view
                let dest = dark ? prefix + (["screen":"nx2","help-index":"nx2-help","eos2":"nx2-eos2"][name]!)
                    : "doc/nx2/" + (["screen","hex"].contains(name) ? "" : "images/") + name
                try await capture(w,dest)
            }
        }
        appearanceController.defaults.removePersistentDomain(forName:smokeSuite)
    }
    Task { @MainActor in
        do { try await figures(); exit(0) }
        catch { print(error); exit(1) }
    }
    app.run()
}
