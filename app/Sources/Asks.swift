// Permission questions of Claude Code and Codex. scripts/session-hook.mjs connects to our socket, sends one question as a line
// of JSON and waits for one word: allow, always or deny. Hanging up leaves the question to the terminal.

import AppKit

struct Ask: Decodable, Equatable {
    struct Always: Decodable, Equatable {
        let kind: String // edits | rule
        let text: String?

        var label: String? { kind == "edits" ? tr("All file edits in this session") : text }
    }
    enum Choice: String { case allow, always, deny }

    let session: String
    let tool: String
    let call: String
    let text: String
    let safe: Bool // the whole command is in `text`; without that there is no Allow
    let always: Always?
}

final class AskServer {
    private final class Client {
        let fd: Int32
        let source: DispatchSourceRead
        var data = Data()
        var ask: Ask?
        init(fd: Int32) { self.fd = fd; source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main) }
    }

    // Codex shows no question of its own while it waits for us, so it gets it back soon unless somebody is looking at it here.
    static let codexPatience: TimeInterval = 10

    var changed: () -> Void = {}
    var layerIsOpen: () -> Bool = { false }
    private var clients: [Client] = []
    private var listener: DispatchSourceRead?
    private var opened: Ask?

    var asks: [Ask] { clients.compactMap(\.ask) }

    func start() {
        let path = Paths.sessions.appendingPathComponent("app.sock").path
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: Paths.sessions.path)
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        guard path.utf8.count < MemoryLayout.size(ofValue: address.sun_path) else { log("asks: the socket path is too long"); return }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: path.utf8) }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return }
        unlink(path)
        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        let bound = withUnsafePointer(to: &address) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, size) } }
        guard bound == 0, chmod(path, 0o600) == 0, listen(fd, 16) == 0 else { log("asks: no socket, errno \(errno)"); close(fd); return }
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
        source.setEventHandler { [weak self] in self?.accept(on: fd) }
        source.setCancelHandler { close(fd) }
        source.resume()
        listener = source
    }

    private func accept(on listener: Int32) {
        let fd = Darwin.accept(listener, nil, nil)
        guard fd >= 0 else { return }
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        let client = Client(fd: fd)
        client.source.setEventHandler { [weak self, weak client] in if let client { self?.read(client) } }
        client.source.setCancelHandler { close(fd) }
        clients.append(client)
        client.source.resume()
    }

    private func read(_ c: Client) {
        var buffer = [UInt8](repeating: 0, count: 4096)
        let n = Darwin.read(c.fd, &buffer, buffer.count)
        guard n > 0, c.ask == nil, c.data.count < 16384 else { drop(c); return } // the hook has ended, or this is not our hook
        c.data.append(contentsOf: buffer[..<n])
        guard c.data.last == UInt8(ascii: "\n") else { return }
        guard let ask = try? JSONDecoder().decode(Ask.self, from: c.data), ask.tool != "codex" || layerIsOpen() else { drop(c); return }
        c.ask = ask
        if ask.tool == "codex" {
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.codexPatience) { [weak self, weak c] in
                if let self, let c, c.ask != self.opened { self.drop(c) }
            }
        }
        changed()
    }

    private func drop(_ c: Client) {
        guard let i = clients.firstIndex(where: { $0 === c }) else { return }
        clients.remove(at: i)
        c.source.cancel()
        if c.ask != nil { changed() }
    }

    func answer(_ ask: Ask, _ choice: Ask.Choice) {
        guard let c = clients.first(where: { $0.ask == ask }) else { return }
        let line = Array("\(choice.rawValue)\n".utf8)
        _ = write(c.fd, line, line.count)
        drop(c)
    }

    func handBack(_ ask: Ask) { clients.filter { $0.ask == ask }.forEach(drop) }

    // The question on the Touch Bar now. Leaving it without an answer gives a Codex question back to the terminal.
    func show(_ ask: Ask?) {
        let before = opened
        opened = ask
        if let before, before != ask, before.tool == "codex" { handBack(before) }
    }

    // Answered in the terminal, or the session is gone.
    func keep(_ sessions: [Session]) {
        let waiting = Set(sessions.flatMap { s in (s.waiting ?? []).map { s.id + $0 } })
        clients.filter { c in c.ask.map { !waiting.contains($0.session + $0.call) } ?? false }.forEach(drop)
    }

    func layerClosed() {
        show(nil)
        clients.filter { $0.ask?.tool == "codex" }.forEach(drop)
    }
}
