import AppKit

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    .resolvingSymlinksInPath()
let targets = ["build/nepm.app/Contents/MacOS/nepm", "build/check"].map {
    root.appendingPathComponent($0).path
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let workspace = NSWorkspace.shared
func instances() -> [NSRunningApplication] {
    workspace.runningApplications.filter { app in
        guard let path = app.executableURL?.resolvingSymlinksInPath().path else { return false }
        return !app.isTerminated && targets.contains(path)
    }
}

for app in instances() {
    if app.isTerminated { continue }
    let pid = app.processIdentifier
    print("Requesting Quit from nepm (PID \(pid)). Check for unsaved documents.")
    guard app.terminate() || app.isTerminated else {
        fail("Could not request Quit from PID \(pid).")
    }
    let deadline = ProcessInfo.processInfo.systemUptime + 60
    while !app.isTerminated {
        if ProcessInfo.processInfo.systemUptime >= deadline {
            fail("PID \(pid) is still running. Quit may have been cancelled. Stopping here.")
        }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
    }
}
if !instances().isEmpty { fail("Another nepm instance started during shutdown.") }
print("No running nepm windows or applications from this build.")
