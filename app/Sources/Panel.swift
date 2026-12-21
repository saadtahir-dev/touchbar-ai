// The menu bar panel: limits for Claude, Codex and Cursor, opened from a static "AI" icon.
// On a Mac without a Touch Bar it is the whole app; with one it also switches the Touch Bar layer.

import SwiftUI

@MainActor
@Observable
final class PanelModel {
    struct Layer: Identifiable { let id: String?; let name: String }

    var cache: QuotaCache?
    var sessions: [Session] = []
    var now = Date()
    var claudeOpen = false
    var layers: [Layer] = []
    var active: String?
    var cursorInstalled = Cursor.installed
    var cursorConnected = Cursor.connected
    var sessionsConnected = SessionHooks.connected
    let sessionsAvailable = SessionHooks.available
    var language = Language.picked
    var stateIcons = StateIcons.on
    var refreshing = false
    let touchBar: Bool

    @ObservationIgnored var pickLayer: (String?) -> Void = { _ in }
    @ObservationIgnored var pickLanguage: (String?) -> Void = { _ in }
    @ObservationIgnored var connectCursor: () -> Void = {}
    @ObservationIgnored var connectSessions: () -> Void = {}
    @ObservationIgnored var pickStateIcons: (Bool) -> Void = { _ in }
    @ObservationIgnored var openSession: (Session) -> Void = { _ in }
    @ObservationIgnored private var refreshTimeout: Task<Void, Never>?
    @ObservationIgnored private var refreshStarted = Date.distantFuture

    init(touchBar: Bool) { self.touchBar = touchBar }

    func reload() {
        cache = QuotaLogic.load()
        sessions = Session.load()
        now = Date()
        cursorInstalled = Cursor.installed
        cursorConnected = Cursor.connected
        sessionsConnected = SessionHooks.connected
        language = Language.picked
        stateIcons = StateIcons.on
        Task {
            let open = await Task.detached { ClaudeProcess.isOpen() }.value
            self.claudeOpen = open
        }
    }

    // Spins until the cache holds data fetched after the tap: other writes (the status line, Cursor) do not count. Stops after a minute anyway.
    func refresh() {
        refreshing = true
        refreshStarted = Date()
        refreshTimeout?.cancel()
        refreshTimeout = Task { try? await Task.sleep(for: .seconds(60)); if !Task.isCancelled { refreshing = false } }
        Actions.run(ActionConfig(action: "refreshQuota", app: nil, url: nil, profile: nil))
        reload()
    }

    func cacheChanged() {
        let fresh = QuotaLogic.load()?.providers?.values.contains { (QuotaLogic.date($0.fetchedAt) ?? .distantPast) >= refreshStarted } ?? false
        guard fresh else { return }
        refreshing = false
        refreshTimeout?.cancel()
    }
}

// Claude Code in Terminal runs as "claude", the Claude Mac app as "Claude": the collector checks every minute while either is open.
enum ClaudeProcess {
    nonisolated static func isOpen() -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        p.arguments = ["-x", "claude|Claude"]
        p.standardOutput = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }
}

// MARK: - Menu bar icon
enum MenuBarIcon {
    // "A" plus an I-shaped meter, drawn on a 16 pt grid. A template image, so macOS tints it like its own icons.
    static let image: NSImage = {
        let img = NSImage(size: NSSize(width: 16, height: 16), flipped: true) { _ in
            NSColor.black.setStroke()
            let a = NSBezierPath()
            a.move(to: NSPoint(x: 1.4, y: 13.6)); a.line(to: NSPoint(x: 5.4, y: 2.6))
            a.line(to: NSPoint(x: 6.2, y: 2.6)); a.line(to: NSPoint(x: 10.2, y: 13.6))
            a.move(to: NSPoint(x: 3.1, y: 9.6)); a.line(to: NSPoint(x: 8.5, y: 9.6))
            a.lineWidth = 1.6; a.lineCapStyle = .round; a.lineJoinStyle = .round
            a.stroke()
            func meter(_ from: CGFloat, alpha: CGFloat) {
                let m = NSBezierPath()
                m.move(to: NSPoint(x: 14, y: from)); m.line(to: NSPoint(x: 14, y: 13.4))
                m.lineWidth = 2.4; m.lineCapStyle = .round
                NSColor.black.withAlphaComponent(alpha).setStroke()
                m.stroke()
            }
            meter(2.8, alpha: 0.3)
            meter(7.04, alpha: 1)
            return true
        }
        img.isTemplate = true
        img.accessibilityDescription = tr("AI limits")
        return img
    }()
}

// MARK: - Panel view
struct LimitsPanel: View {
    let model: PanelModel

    private static let order = ["claude", "codex", "cursor"]
    private static let names = ["claude": "Claude", "codex": "Codex", "cursor": "Cursor"]

    private var shown: [(id: String, provider: QuotaProvider)] {
        Self.order.compactMap { id in
            guard let p = model.cache?.providers?[id] else { return nil }
            if id == "cursor" && !model.cursorConnected { return nil }
            // A tool that is not installed has nothing to show.
            if (p.windows ?? []).isEmpty, p.error?.hasSuffix("_not_found") == true { return nil }
            return (id, p)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            ForEach(shown, id: \.id) { item in
                ProviderCard(name: Self.names[item.id] ?? item.id, provider: item.provider, now: model.now)
            }
            if model.cursorInstalled && !model.cursorConnected {
                ConnectCard(title: "Cursor", text: tr("Show your Cursor plan usage too"), button: tr("Connect Cursor…").replacingOccurrences(of: "…", with: ""), action: model.connectCursor)
            }
            if model.sessionsAvailable && !model.sessionsConnected {
                ConnectCard(title: tr("Sessions"), text: tr("See which AI sessions wait for you"), button: tr("Connect"), action: model.connectSessions)
            }
            if !model.sessions.isEmpty { sessionSection.padding(.top, 10) }
            if model.touchBar && !model.layers.isEmpty { layerSection.padding(.top, 10) }
            Divider()
            Text(tr(model.claudeOpen ? "Claude open · checking every minute" : "Claude closed · checking every 5 min"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 340)
        .id(model.language) // new language: redraw every string
    }

    private var header: some View {
        HStack(spacing: 8) {
            RoundButton(symbol: "power", label: tr("Quit")) { NSApp.terminate(nil) }
            settingsMenu
            Spacer()
            if model.refreshing {
                Text(tr("Updating…"))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            } else if let updated = lastUpdate {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(String(format: tr("Updated %@ ago"), Self.age(context.date.timeIntervalSince(updated))))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            RoundButton(symbol: "arrow.clockwise", label: tr("Refresh now"), spinning: model.refreshing) { model.refresh() }
                .disabled(model.refreshing)
        }
    }

    private var settingsMenu: some View {
        Menu {
            Menu(tr("Language")) {
                ForEach([nil] + Language.all, id: \.self) { code in
                    Toggle(code.map(Language.name) ?? tr("System default"), isOn: Binding(
                        get: { model.language == code },
                        set: { _ in model.pickLanguage(code) }
                    ))
                }
            }
            if model.sessionsAvailable {
                Button(tr(model.sessionsConnected ? "Disconnect sessions" : "Connect sessions") + (model.sessionsConnected ? "" : "…")) { model.connectSessions() }
            }
            if model.touchBar && model.sessionsConnected {
                Toggle(tr("Show state icons"), isOn: Binding(get: { model.stateIcons }, set: { model.pickStateIcons($0) }))
            }
            if model.cursorInstalled {
                Button(tr(model.cursorConnected ? "Disconnect Cursor" : "Connect Cursor…")) { model.connectCursor() }
            }
        } label: {
            Image(systemName: "gearshape")
        }
        .menuStyle(.button)
        .buttonStyle(RoundButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(tr("Settings"))
    }

    private var sessionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("Sessions")).font(.system(size: 15, weight: .semibold))
            VStack(spacing: 2) {
                ForEach(model.sessions) { SessionRow(session: $0, open: model.openSession) }
            }
        }
    }

    private var layerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("Touch Bar layer")).font(.system(size: 15, weight: .semibold))
            SegmentRow {
                ForEach(model.layers) { layer in
                    let on = layer.id == model.active
                    Button { model.pickLayer(layer.id) } label: {
                        Text(layer.name)
                            .font(.system(size: 12, weight: .semibold)).hidden() // the bold width for all, so nothing moves when another one is picked
                            .overlay { Text(layer.name).font(.system(size: 12, weight: on ? .semibold : .regular)) }
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, 6)
                            .frame(maxWidth: .infinity, minHeight: 28)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .background(on ? AnyShapeStyle(.fill.secondary) : AnyShapeStyle(.clear), in: Capsule())
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(3)
            .background(.fill.quaternary, in: Capsule())
        }
    }

    private var lastUpdate: Date? {
        shown.compactMap { QuotaLogic.date($0.provider.fetchedAt) }.max()
    }

    static func age(_ t: TimeInterval) -> String {
        t < 60 ? "\(max(0, Int(t)))s" : QuotaLogic.duration(t)
    }
}

struct ConnectCard: View {
    let title: String
    let text: String
    let button: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .semibold))
                Text(text).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            Button(button, action: action)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).strokeBorder(.separator, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
    }
}

// Buttons as wide as their words, with the free space shared equally. In equal widths a long word would touch the edges.
struct SegmentRow: Layout {
    private let spacing: CGFloat = 2

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        return CGSize(width: proposal.width ?? sizes.map(\.width).reduce(0, +), height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }
        let sum = ideal.reduce(0, +), room = bounds.width - spacing * CGFloat(subviews.count - 1)
        var x = bounds.minX
        for (view, own) in zip(subviews, ideal) {
            let width = sum > room ? own * room / sum : own + (room - sum) / CGFloat(subviews.count)
            view.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + spacing
        }
    }
}

struct SessionRow: View {
    let session: Session
    let open: (Session) -> Void

    var body: some View {
        Button { open(session) } label: {
            HStack(spacing: 8) {
                if let icon = session.icon { Image(nsImage: icon).resizable().scaledToFit().frame(width: 20, height: 20) }
                Text(session.title).font(.system(size: 12, weight: .medium)).lineLimit(1).truncationMode(.middle)
                Spacer()
                Circle().fill(Color(nsColor: session.state.color)).frame(width: 7, height: 7)
                Text(session.state.label)
                    .font(.system(size: 12, weight: session.state == .waiting ? .semibold : .regular))
                    .foregroundStyle(session.state == .waiting ? .primary : .secondary)
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 32)
            .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(session.spoken)
        .help(session.cwd)
    }
}

struct ProviderCard: View {
    let name: String
    let provider: QuotaProvider
    let now: Date

    var body: some View {
        let stale = QuotaLogic.isStale(provider, now: now)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(name).font(.system(size: 15, weight: .semibold))
                Spacer()
                if let plan = provider.plan { Text(String(format: tr("%@ plan"), plan)).font(.system(size: 12.5)).foregroundStyle(.secondary) }
            }
            let windows = provider.windows ?? []
            if windows.isEmpty {
                Text(tr("No data yet")).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            ForEach(windows, id: \.id) { w in
                WindowRow(window: w, stale: stale, now: now)
            }
        }
        .padding(14)
        .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct WindowRow: View {
    let window: QuotaWindow
    let stale: Bool
    let now: Date

    var body: some View {
        let left = window.remainingPercent
        VStack(spacing: 4) {
            HStack {
                Text(Self.title(window)).font(.system(size: 12)).foregroundStyle(.secondary)
                Spacer()
                Text(String(format: tr("%d%% left"), Int(left.rounded())))
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                + Text(reset.map { " · " + $0 } ?? "")
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.fill.tertiary)
                    Capsule()
                        .fill(Color(nsColor: stale ? .systemGray : QuotaLogic.color(remaining: left)))
                        .frame(width: g.size.width * max(0, min(1, left / 100)))
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement(children: .combine)
    }

    private var reset: String? {
        guard let at = QuotaLogic.date(window.resetsAt) else { return nil }
        guard at > now else { return tr("resetting") }
        let style: Date.FormatStyle
        if at.timeIntervalSince(now) < 20 * 3600 {
            style = .dateTime.hour().minute()
        } else if at.timeIntervalSince(now) < 6 * 86400 {
            style = .dateTime.weekday(.abbreviated).hour().minute()
        } else {
            style = .dateTime.month(.abbreviated).day()
        }
        return String(format: tr("resets %@"), at.formatted(style.locale(Language.locale)))
    }

    static func title(_ w: QuotaWindow) -> String {
        switch w.minutes {
        case 300?: return tr("5-hour")
        case 10080?: return tr("Weekly")
        case nil where w.label.isEmpty: return tr("Monthly")
        default: return QuotaLogic.label(w)
        }
    }
}

struct RoundButton: View {
    let symbol: String
    let label: String
    var spinning = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).symbolEffect(.rotate, options: .repeat(.continuous).speed(2), isActive: spinning)
        }
            .buttonStyle(RoundButtonStyle())
            .accessibilityLabel(label)
            .help(label)
    }
}

struct RoundButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .medium))
            .frame(width: 32, height: 32)
            .background(configuration.isPressed ? AnyShapeStyle(.fill.secondary) : AnyShapeStyle(.fill.tertiary), in: Circle())
            .contentShape(Circle())
    }
}
