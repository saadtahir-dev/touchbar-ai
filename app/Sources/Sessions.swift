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
    let waiting: [String]? // the calls that wait for a permission, see callKey in sessions-core.mjs

    // The time of the last event is not part of what is shown.
    static func == (a: Session, b: Session) -> Bool { a.id == b.id && a.state == b.state && a.cwd == b.cwd && a.tty == b.tty && a.waiting == b.waiting }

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

// The Sessions layer: one pill per session, waiting ones first. A tap on a session that asks for a permission opens the question.
final class SessionsView: NSStackView {
    static let maxWidth: CGFloat = 530 // between the close box and the AI button; macOS drops a wider item completely
    private let asks: AskServer
    private let pills = NSStackView()
    private let scroll: NSScrollView
    private var sessions: [Session] = []
    private var shown: (sessions: [Session], asks: [Ask], open: Ask?, confirming: Bool, icons: Bool)?
    private(set) var open: Ask?
    private var confirming = false // the second step of Always…
    private var question: NSView?

    init(asks: AskServer) {
        self.asks = asks
        scroll = Self.scroller(pills)
        super.init(frame: .zero)
        pills.orientation = .horizontal
        pills.spacing = 6
        orientation = .horizontal
        addArrangedSubview(scroll)
        widthAnchor.constraint(lessThanOrEqualToConstant: Self.maxWidth).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }

    // As wide as its content when there is room, scrolls sideways when there is not.
    private static func scroller(_ content: NSView) -> NSScrollView {
        let s = NSScrollView()
        s.drawsBackground = false
        s.hasHorizontalScroller = false
        content.translatesAutoresizingMaskIntoConstraints = false
        s.documentView = content
        let fit = s.widthAnchor.constraint(equalTo: content.widthAnchor)
        fit.priority = .defaultLow // below the content's own size: a full row scrolls, it does not squeeze the names away
        NSLayoutConstraint.activate([
            fit,
            s.widthAnchor.constraint(lessThanOrEqualToConstant: maxWidth),
            s.heightAnchor.constraint(equalToConstant: 30),
            content.heightAnchor.constraint(equalToConstant: 30),
        ])
        return s
    }

    func update(_ sessions: [Session]) {
        self.sessions = sessions
        let pending = asks.asks
        if let o = open, !pending.contains(o) { open = nil; confirming = false; asks.show(nil) }
        let icons = StateIcons.on
        if let s = shown, s.sessions == sessions, s.asks == pending, s.open == open, s.confirming == confirming, s.icons == icons { return }
        shown = (sessions, pending, open, confirming, icons)
        question?.removeFromSuperview()
        question = nil
        scroll.isHidden = open != nil
        if let open {
            let row = questionRow(open)
            question = row
            addArrangedSubview(row)
            return
        }
        pills.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if sessions.isEmpty {
            let none = NSTextField(labelWithString: tr("No open sessions"))
            none.font = .systemFont(ofSize: 15)
            none.textColor = .systemGray
            pills.addArrangedSubview(none)
        }
        for s in sessions {
            let ask = pending.first { $0.session == s.id }
            pills.addArrangedSubview(pill(s, stateIcon: icons, run: { [weak self] in
                if let ask { self?.show(ask) } else { s.open() }
            }, runLong: ask == nil ? nil : s.open))
        }
    }

    func show(_ ask: Ask?) {
        open = ask
        confirming = false
        asks.show(ask)
        update(sessions)
    }

    private func pill(_ s: Session, stateIcon: Bool, run: @escaping () -> Void, runLong: (() -> Void)?) -> NSView {
        let icon = Self.logo(s)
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
        let pill = TapView(content: row, run: run, runLong: runLong)
        pill.wantsLayer = true
        pill.layer?.cornerRadius = 6
        pill.layer?.backgroundColor = s.state.fill.cgColor
        pill.setAccessibilityElement(true)
        pill.setAccessibilityRole(.button)
        pill.setAccessibilityLabel(s.spoken)
        return pill
    }

    private static func logo(_ s: Session) -> NSImageView {
        let icon = NSImageView()
        icon.image = s.icon
        icon.contentTintColor = .white
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.widthAnchor.constraint(equalToConstant: 20).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 20).isActive = true
        return icon
    }

    // ‹  logo  command                Deny  Allow  Always…
    // ‹  logo  what it would allow             Always allow
    private func questionRow(_ ask: Ask) -> NSView {
        let always = ask.safe ? ask.always?.label : nil
        let words = confirming ? always ?? "" : ask.text
        let label = NSTextField(labelWithString: words)
        label.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        label.textColor = .white
        let text = Self.scroller(NSStackView(views: [label]))
        text.setAccessibilityLabel(words)
        let session = sessions.first { $0.id == ask.session }
        let back = BarButton("", nil) { [weak self] in
            guard let self else { return }
            if self.confirming { self.confirm(false) } else { self.show(nil) }
        }
        back.image = NSImage(systemSymbolName: "chevron.left", accessibilityDescription: nil)
        back.setAccessibilityLabel(tr("Sessions"))
        back.widthAnchor.constraint(equalToConstant: 40).isActive = true
        var views: [NSView] = [back]
        if let session { views.append(Self.logo(session)) }
        views.append(text)
        if confirming {
            views.append(BarButton(tr("Always allow"), .systemIndigo) { [asks] in asks.answer(ask, .always) })
        } else {
            views.append(BarButton(tr("Deny"), Session.State.waiting.fill) { [asks] in asks.answer(ask, .deny) })
            if ask.safe { views.append(BarButton(tr("Allow"), Session.State.ready.fill) { [asks] in asks.answer(ask, .allow) }) }
            if always != nil {
                views.append(BarButton(tr("Always…"), .systemIndigo) { [weak self] in self?.confirm(true) })
            } else {
                views.append(BarButton(tr("Open Terminal"), nil) { [weak self, asks] in asks.handBack(ask); self?.show(nil); session?.open() })
            }
        }
        let row = NSStackView(views: views)
        row.orientation = .horizontal
        row.spacing = 6
        row.widthAnchor.constraint(lessThanOrEqualToConstant: Self.maxWidth).isActive = true
        return row
    }

    private func confirm(_ on: Bool) {
        confirming = on
        update(sessions)
    }
}

final class BarButton: NSButton {
    private let run: () -> Void

    init(_ title: String, _ fill: NSColor?, run: @escaping () -> Void) {
        self.run = run
        super.init(frame: .zero)
        self.title = title
        bezelStyle = .rounded
        bezelColor = fill
        target = self
        action = #selector(tapped)
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }
    required init?(coder: NSCoder) { fatalError() }

    @objc private func tapped() { run() }
}
