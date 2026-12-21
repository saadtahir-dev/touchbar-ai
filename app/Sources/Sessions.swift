// Open Claude Code, Codex, Antigravity and Cursor sessions. scripts/session-hook.mjs writes one file per session
// into ~/Library/Caches/touchbar-layers/sessions; the rules for the states are in lib/sessions-core.mjs.

import AppKit

struct Session: Decodable, Identifiable, Equatable {
    enum State: String, Decodable {
        case waiting, working, ready

        var label: String {
            switch self {
            case .waiting: tr("Waiting")
            case .working: tr("Working")
            case .ready: tr("Ready")
            }
        }
        var symbol: String {
            switch self {
            case .waiting: "exclamationmark.circle.fill"
            case .working: "arrow.triangle.2.circlepath"
            case .ready: "checkmark.circle.fill"
            }
        }
        var color: NSColor {
            switch self {
            case .waiting: .systemRed
            case .working: .systemOrange
            case .ready: .systemGreen
            }
        }
        // The pill's background on the Touch Bar: dark enough for white text.
        var fill: NSColor {
            switch self {
            case .waiting: NSColor(srgbRed: 0.80, green: 0.10, blue: 0.12, alpha: 1)
            case .working: NSColor(srgbRed: 0.70, green: 0.36, blue: 0.00, alpha: 1)
            case .ready: NSColor(srgbRed: 0.08, green: 0.48, blue: 0.20, alpha: 1)
            }
        }
    }

    let tool: String
    let id: String
    let cwd: String
    let state: State
    let pid: Int32
    let tty: String
    let app: String?
    let at: String

    // The time of the last event is not part of what is shown.
    static func == (a: Session, b: Session) -> Bool { a.id == b.id && a.state == b.state && a.cwd == b.cwd && a.tty == b.tty }

    var title: String { URL(fileURLWithPath: cwd) == Paths.home.standardizedFileURL ? "~" : URL(fileURLWithPath: cwd).lastPathComponent }
    var spoken: String { "\(tool.capitalized), \(title), \(state.label)" }
    var icon: NSImage? {
        let apps = Tool.all.first { $0.id == tool }?.apps ?? ["/Applications/\(tool.capitalized).app"]
        return Tool.icon(tool, app: apps.first { FileManager.default.fileExists(atPath: $0) })
    }

    // A killed tool sends no event, so its file is removed here.
    static func load() -> [Session] {
        let files = (try? FileManager.default.contentsOfDirectory(at: Paths.sessions, includingPropertiesForKeys: nil)) ?? []
        var byTerminal: [String: Session] = [:]
        for file in files where file.pathExtension == "json" {
            guard let data = try? Data(contentsOf: file), let s = try? JSONDecoder().decode(Session.self, from: data) else { continue }
            guard s.isRunning else { try? FileManager.default.removeItem(at: file); continue }
            // Some tools do not say when a conversation is left for a new one in the same terminal: the latest one counts.
            if let other = byTerminal[s.tty], other.at > s.at { continue }
            byTerminal[s.tty] = s
        }
        return byTerminal.values.sorted {
            ($0.state == .waiting ? 0 : 1, $0.title, $0.tty) < ($1.state == .waiting ? 0 : 1, $1.title, $1.tty)
        }
    }

    // A process that started after the session's last event only got the same number.
    private var isRunning: Bool {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size, let last = QuotaLogic.date(at) else { return false }
        return Double(info.pbi_start_tvsec) <= last.timeIntervalSince1970
    }

    // Terminal can show the exact tab; other apps only come to the front.
    func open() {
        guard let app else { return }
        let activate = ActionConfig(action: "launchApp", app: app, url: nil, profile: nil)
        guard Bundle(path: app)?.bundleIdentifier == "com.apple.Terminal" else { Actions.run(activate); return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", Self.showTab, tty]
        p.terminationHandler = { p in
            guard p.terminationStatus != 0 else { return }
            log("showing the Terminal tab failed: automation not allowed or tab closed")
            DispatchQueue.main.async { Actions.run(activate) }
        }
        do { try p.run() } catch { Actions.run(activate) }
    }

    private static let showTab = """
        on run argv
            set wanted to "/dev/" & item 1 of argv
            tell application "Terminal"
                repeat with w in windows
                    repeat with t in tabs of w
                        if tty of t is wanted then
                            set miniaturized of w to false
                            set selected of t to true
                            set index of w to 1
                            activate
                            return
                        end if
                    end repeat
                end repeat
            end tell
            error "no such tab"
        end run
        """
}

// State icons on the pills, for people who cannot tell the colors apart. Follows the macOS setting
// "Differentiate without color" until it is picked in the panel.
enum StateIcons {
    private static let key = "stateIcons"
    static var on: Bool {
        get { UserDefaults.standard.object(forKey: key) as? Bool ?? NSWorkspace.shared.accessibilityDisplayShouldDifferentiateWithoutColor }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}

// The Sessions layer: one pill per session, waiting ones first. Scrolls sideways when they do not fit.
final class SessionsView: NSScrollView {
    static let maxWidth: CGFloat = 560
    private let pills = NSStackView()
    private var shown: [Session]?
    private var icons = false

    init() {
        super.init(frame: .zero)
        drawsBackground = false
        hasHorizontalScroller = false
        pills.orientation = .horizontal
        pills.spacing = 6
        pills.translatesAutoresizingMaskIntoConstraints = false
        documentView = pills
        let fit = widthAnchor.constraint(equalTo: pills.widthAnchor)
        fit.priority = .defaultLow // below the pills' own size: a full row scrolls, it does not squeeze the names away
        NSLayoutConstraint.activate([
            fit,
            widthAnchor.constraint(lessThanOrEqualToConstant: Self.maxWidth),
            heightAnchor.constraint(equalToConstant: 30),
            pills.heightAnchor.constraint(equalToConstant: 30),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }

    func update(_ sessions: [Session]) {
        guard sessions != shown || icons != StateIcons.on else { return }
        shown = sessions
        icons = StateIcons.on
        pills.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if sessions.isEmpty {
            let none = NSTextField(labelWithString: tr("No open sessions"))
            none.font = .systemFont(ofSize: 15)
            none.textColor = .systemGray
            pills.addArrangedSubview(none)
        }
        for s in sessions { pills.addArrangedSubview(Self.pill(s, stateIcon: icons)) }
    }

    private static func pill(_ s: Session, stateIcon: Bool) -> NSView {
        let icon = NSImageView()
        icon.image = s.icon
        icon.contentTintColor = .white
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.widthAnchor.constraint(equalToConstant: 20).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 20).isActive = true
        let title = NSTextField(labelWithString: s.title)
        title.font = .systemFont(ofSize: 14, weight: .medium)
        title.textColor = .white
        title.lineBreakMode = .byTruncatingMiddle
        title.widthAnchor.constraint(lessThanOrEqualToConstant: 120).isActive = true
        let row = NSStackView(views: [icon, title])
        row.spacing = 6
        if stateIcon {
            let state = NSImageView()
            state.image = NSImage(systemSymbolName: s.state.symbol, accessibilityDescription: nil)
            state.symbolConfiguration = .init(pointSize: 15, weight: .semibold)
            state.contentTintColor = .white
            row.addArrangedSubview(state)
        }
        let pill = TapView(content: row, run: s.open, runLong: nil)
        pill.wantsLayer = true
        pill.layer?.cornerRadius = 6
        pill.layer?.backgroundColor = s.state.fill.cgColor
        pill.setAccessibilityElement(true)
        pill.setAccessibilityRole(.button)
        pill.setAccessibilityLabel(s.spoken)
        return pill
    }
}
