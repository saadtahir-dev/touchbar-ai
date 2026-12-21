// Sessions are opt-in: they need hooks in the settings of Claude Code, Codex, Antigravity and Cursor.
// scripts/session-hooks-setup.mjs adds and removes them and keeps the marker file.

import AppKit

enum SessionHooks {
    private static let setup = Paths.support.appendingPathComponent("runtime/scripts/session-hooks-setup.mjs")

    static var connected: Bool { FileManager.default.fileExists(atPath: Paths.support.appendingPathComponent("sessions-connected").path) }
    // Something to connect: at least one of the tools has been used on this Mac.
    static var available: Bool {
        [".claude", ".codex", ".gemini/config", ".cursor"].contains { FileManager.default.fileExists(atPath: Paths.home.appendingPathComponent($0).path) }
    }

    // The Node.js the installer chose for the collector.
    private static var node: String? {
        let agent = Paths.home.appendingPathComponent("Library/LaunchAgents/com.touchbarlayers.quota.plist")
        return (NSDictionary(contentsOf: agent)?["ProgramArguments"] as? [String])?.first
    }

    @MainActor
    static func ask() -> Bool {
        let alert = NSAlert()
        alert.messageText = tr("Connect sessions")
        alert.informativeText = tr("Sessions consent")
        alert.addButton(withTitle: tr("Continue"))
        alert.addButton(withTitle: tr("Cancel"))
        NSApp.activate() // a menu bar app is never in front by itself
        return alert.runModal() == .alertFirstButtonReturn
    }

    static func set(_ on: Bool, done: @escaping @MainActor () -> Void) {
        guard let node else { log("session hooks: no Node.js in the collector's launch agent"); Task { await failed(""); await done() }; return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: node)
        p.arguments = on ? [setup.path, "add", node] : [setup.path, "remove"]
        let err = Pipe()
        p.standardOutput = FileHandle.nullDevice
        p.standardError = err
        p.terminationHandler = { p in
            let text = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            let ok = p.terminationStatus == 0
            log("session hooks \(on ? "add" : "remove"): exit \(p.terminationStatus) \(text)")
            Task { if !ok { await failed(text) }; await done() }
        }
        do { try p.run() } catch { log("session hooks failed: \(error.localizedDescription)"); Task { await failed(error.localizedDescription); await done() } }
    }

    @MainActor
    private static func failed(_ details: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = tr("Some settings could not be changed. They were left as they were.")
        alert.informativeText = details
        NSApp.activate()
        alert.runModal()
    }
}
