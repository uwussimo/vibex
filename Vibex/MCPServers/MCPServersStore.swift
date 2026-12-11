import Foundation

/// An MCP server Claude Code is set up to use.
nonisolated struct InstalledMCPServer: Identifiable, Equatable, Sendable {
    /// Claude Code's scopes: every project (user), this project shared through `.mcp.json` (project),
    /// or this project on this Mac only (local). When a name is in more than one, local wins, then
    /// project, then user.
    enum Scope: String, Sendable, CaseIterable {
        case user, project, local

        /// Higher wins when the same name is in two scopes.
        var precedence: Int {
            switch self {
            case .local: 2
            case .project: 1
            case .user: 0
            }
        }
    }

    var name: String
    var scope: Scope
    /// The command or URL, for the row's second line.
    var detail: String
    /// Where Claude Code gets a server that isn't in its config files ("Plugin", "claude.ai"); Vibex can't remove those.
    var origin: String?
    /// The entry exactly as the config file has it, as JSON, so a removal can be undone with `claude mcp add-json`.
    var json: String?
    /// For a project server from a parent folder's `.mcp.json`: that file. `claude mcp remove` only edits
    /// the project folder's own, so Vibex leaves these alone.
    var inheritedFrom: URL?

    var id: String { "\(origin ?? scope.rawValue)|\(name)" }

    /// "plugin:figma:figma" → "figma"
    var displayName: String {
        if name.hasPrefix("plugin:") { return name.split(separator: ":").last.map(String.init) ?? name }
        if name.hasPrefix("claude.ai ") { return String(name.dropFirst("claude.ai ".count)) }
        return name
    }

    /// Vibex's own server, which Vibex manages.
    var isVibex: Bool { name == "vibex" && origin == nil }
    var canRemove: Bool { !isVibex && origin == nil && inheritedFrom == nil }
    var isRemote: Bool { detail.hasPrefix("http://") || detail.hasPrefix("https://") }
}

/// Whether Claude Code can use a server, from `claude mcp list`.
nonisolated enum MCPHealth: Hashable, Sendable {
    case connected
    /// A remote server that signs in with OAuth: `claude mcp login` or `/mcp` does it.
    case needsSignIn
    /// A `.mcp.json` server Claude Code hasn't been allowed to start in this project yet.
    case waitingForApproval
    /// A `.mcp.json` server the user turned down.
    case rejected
    /// Turned off for this project in `/mcp`.
    case disabled
    /// The folder isn't trusted yet, so Claude Code didn't start it.
    case notChecked
    /// Started but didn't connect; the reason when Claude Code gave one.
    case failed(String?)

    /// Something the user can fix, as opposed to a server that's fine or deliberately off.
    var needsAttention: Bool {
        switch self {
        case .needsSignIn, .waitingForApproval, .failed: true
        case .connected, .rejected, .disabled, .notChecked: false
        }
    }
}

/// One line of `claude mcp list`.
nonisolated struct MCPHealthReport: Equatable, Sendable {
    var name: String
    var target: String
    var health: MCPHealth

    /// Each server line is "name: target - status", where the status starts with a mark:
    /// "clickup: https://mcp.clickup.com/mcp (HTTP) - ✔ Connected",
    /// "loc: echo hi - ✘ Failed to connect — CONNECTION_CLOSED: Connection closed",
    /// "x: npx y - - Not checked (folder not trusted; run `claude` here)".
    static func parse(_ output: String) -> [MCPHealthReport] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            let line = String(line)
            guard let colon = line.range(of: ": "), let split = statusSeparator(in: line, after: colon.upperBound) else { return nil }
            let name = String(line[..<colon.lowerBound]).trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { return nil }
            var target = String(line[colon.upperBound..<split.lowerBound])
            for suffix in [" (HTTP)", " (SSE)", " (WebSocket)"] where target.hasSuffix(suffix) { target.removeLast(suffix.count) }
            let status = String(line[split.upperBound...]).trimmingCharacters(in: .whitespaces)
            return MCPHealthReport(name: name, target: target.trimmingCharacters(in: .whitespaces), health: health(from: status))
        }
    }

    /// The " - " before the status. A command or an error can contain " - " too, so prefer the first
    /// one that's followed by a status Claude Code prints; else the last.
    private static func statusSeparator(in line: String, after start: String.Index) -> Range<String.Index>? {
        var candidates: [Range<String.Index>] = []
        var searchStart = start
        while let range = line.range(of: " - ", range: searchStart..<line.endIndex) {
            candidates.append(range)
            searchStart = range.upperBound
        }
        let known = ["✔", "✓", "✘", "✗", "!", "⏸", "⊘", "- not checked", "not checked", "connected", "failed", "needs", "pending", "disabled", "rejected"]
        return candidates.first { range in
            let rest = line[range.upperBound...].lowercased()
            return known.contains { rest.hasPrefix($0) }
        } ?? candidates.last
    }

    static func health(from status: String) -> MCPHealth {
        let lower = status.lowercased()
        if lower.contains("pending approval") { return .waitingForApproval }
        if lower.contains("needs auth") || lower.contains("authentication") { return .needsSignIn }
        if lower.contains("not checked") { return .notChecked }
        if lower.contains("rejected") { return .rejected }
        if lower.contains("disabled") { return .disabled }
        if lower.contains("failed") || lower.hasPrefix("✘") || lower.hasPrefix("✗") {
            // "✘ Failed to connect — CONNECTION_CLOSED: Connection closed" → "CONNECTION_CLOSED: Connection closed"
            let reason = status.range(of: " — ").map { String(status[$0.upperBound...]).trimmingCharacters(in: .whitespaces) }
            return .failed(reason?.isEmpty == false ? reason : nil)
        }
        if lower.contains("connected") { return .connected }
        return .failed(status.isEmpty ? nil : status)
    }
}

/// Reads Claude Code's MCP config the way Claude Code does, and changes it only through the `claude`
/// CLI, so installs land exactly where Claude Code expects them.
nonisolated enum MCPServersStore {
    enum Failure: Error, LocalizedError, Equatable {
        case claudeMissing
        case unreadableConfig(String)
        case timedOut
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .claudeMissing: String(localized: "Claude Code isn't installed. Install it from Settings › Get Started.")
            case let .unreadableConfig(path): String(localized: "Couldn't read \(path). Claude Code may be writing it; try again in a moment.")
            case .timedOut: String(localized: "Claude Code took too long to answer.")
            case let .failed(message): message
            }
        }
    }

    static var claudeJSON: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude.json") }

    // MARK: Reading

    /// Every server Claude Code has in its config files for `project`: user scope, local scope (keyed
    /// by the project's canonical git root, as Claude Code keys it), and every `.mcp.json` from the
    /// folder up to `/`, the closest winning. Throws when `~/.claude.json` exists but can't be parsed,
    /// so a half-written file doesn't read as "nothing installed".
    static func installed(project: URL, claudeJSON: URL = claudeJSON) throws -> [InstalledMCPServer] {
        var servers: [InstalledMCPServer] = []
        var config: [String: Any] = [:]
        if let data = try? Data(contentsOf: claudeJSON) {
            guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw Failure.unreadableConfig((claudeJSON.path as NSString).abbreviatingWithTildeInPath)
            }
            config = object
        }
        servers += list(config["mcpServers"], scope: .user)
        let projects = config["projects"] as? [String: Any] ?? [:]
        let folder = realPath(project.path)
        let key = projectKey(forRealPath: folder)
        // Older Claude Code versions keyed by the folder itself; the git root's entry wins.
        var local = list((projects[key] as? [String: Any])?["mcpServers"], scope: .local)
        if key != folder {
            let names = Set(local.map(\.name))
            local += list((projects[folder] as? [String: Any])?["mcpServers"], scope: .local).filter { !names.contains($0.name) }
        }
        servers += local.sorted { $0.name < $1.name }
        servers += sharedServers(from: folder)
        return servers
    }

    /// `.mcp.json` servers from the folder and its parents; a closer file's entry wins. Paths stay
    /// strings: `URL.standardized` would turn `/private/var` back into `/var`.
    private static func sharedServers(from folder: String) -> [InstalledMCPServer] {
        var found: [InstalledMCPServer] = []
        var seen = Set<String>()
        for directory in selfAndParents(of: folder) {
            let file = URL(fileURLWithPath: (directory as NSString).appendingPathComponent(".mcp.json"))
            guard let data = try? Data(contentsOf: file),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
            for var server in list(object["mcpServers"], scope: .project) where seen.insert(server.name).inserted {
                server.inheritedFrom = directory == folder ? nil : file
                found.append(server)
            }
        }
        return found
    }

    /// "/a/b" → ["/a/b", "/a", "/"]
    private static func selfAndParents(of path: String) -> [String] {
        var paths = [path]
        var current = path
        while current != "/", !current.isEmpty {
            current = (current as NSString).deletingLastPathComponent
            paths.append(current)
        }
        return paths
    }

    private static func list(_ value: Any?, scope: InstalledMCPServer.Scope) -> [InstalledMCPServer] {
        guard let servers = value as? [String: Any] else { return [] }
        return servers.map { name, raw in
            let entry = raw as? [String: Any] ?? [:]
            let json = (try? JSONSerialization.data(withJSONObject: entry, options: [.sortedKeys])).map { String(decoding: $0, as: UTF8.self) }
            return InstalledMCPServer(name: name, scope: scope, detail: detail(of: entry), origin: nil, json: json)
        }
        .sorted { $0.name < $1.name }
    }

    static func detail(of entry: [String: Any]) -> String {
        if let url = entry["url"] as? String { return url }
        let command = entry["command"] as? String ?? ""
        let arguments = (entry["args"] as? [Any] ?? []).map { "\($0)" }.joined(separator: " ")
        return [command, arguments].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// The key Claude Code files a project's local servers under in `~/.claude.json`: the canonical
    /// git root (a worktree's main checkout), else the folder itself, with symlinks resolved.
    static func projectKey(for folder: URL) -> String {
        projectKey(forRealPath: realPath(folder.path))
    }

    private static func projectKey(forRealPath folder: String) -> String {
        canonicalGitRoot(from: folder) ?? folder
    }

    static func canonicalGitRoot(from path: String) -> String? {
        let manager = FileManager.default
        for directory in selfAndParents(of: path) {
            let dotGit = (directory as NSString).appendingPathComponent(".git")
            var isDirectory: ObjCBool = false
            guard manager.fileExists(atPath: dotGit, isDirectory: &isDirectory) else { continue }
            if isDirectory.boolValue { return directory }
            // A worktree's .git is a file: "gitdir: <main>/.git/worktrees/<name>", whose
            // `commondir` leads back to the main repository's .git.
            guard let text = try? String(contentsOfFile: dotGit, encoding: .utf8),
                  let line = text.split(whereSeparator: \.isNewline).first(where: { $0.hasPrefix("gitdir:") }) else { return directory }
            let gitDir = resolve(String(line.dropFirst("gitdir:".count)).trimmingCharacters(in: .whitespaces), against: directory)
            if let common = try? String(contentsOfFile: (gitDir as NSString).appendingPathComponent("commondir"), encoding: .utf8) {
                let commonDir = resolve(common.trimmingCharacters(in: .whitespacesAndNewlines), against: gitDir)
                if (commonDir as NSString).lastPathComponent == ".git" { return (commonDir as NSString).deletingLastPathComponent }
            }
            return directory
        }
        return nil
    }

    /// A path from a git file, absolute or relative to `base`, with `..` and symlinks resolved.
    private static func resolve(_ path: String, against base: String) -> String {
        realPath(path.hasPrefix("/") ? path : (base as NSString).appendingPathComponent(path))
    }

    /// `realpath(3)`: unlike `URL.resolvingSymlinksInPath`, it keeps `/private` (Claude Code's keys do).
    static func realPath(_ path: String) -> String {
        guard let resolved = realpath(path, nil) else { return path }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    /// Names that more than one scope defines: Claude Code uses the highest-precedence one, so the
    /// others are listed but not in effect here.
    static func shadowed(in servers: [InstalledMCPServer]) -> [String: InstalledMCPServer.Scope] {
        var winners: [String: InstalledMCPServer.Scope] = [:]
        for server in servers where server.origin == nil {
            if let current = winners[server.name], current.precedence >= server.scope.precedence { continue }
            winners[server.name] = server.scope
        }
        var result: [String: InstalledMCPServer.Scope] = [:]
        for server in servers where server.origin == nil {
            if let winner = winners[server.name], winner != server.scope { result[server.id] = winner }
        }
        return result
    }

    // MARK: The claude CLI

    /// `claude mcp list` in the project folder: every server Claude Code would load there, including
    /// plugins' and claude.ai's, with whether it connects. Takes a few seconds; it starts each one.
    @concurrent static func health(in folder: URL) async throws -> [MCPHealthReport] {
        MCPHealthReport.parse(try await claudeOutput(["mcp", "list"], in: folder, timeout: .seconds(90)))
    }

    /// Runs `claude <arguments>` in the project folder (project scope writes `.mcp.json` there).
    /// `environment` adds to Claude Code's; tests point `CLAUDE_CONFIG_DIR` at a scratch folder.
    @concurrent static func claude(_ arguments: [String], in folder: URL, environment: [String: String] = [:]) async throws {
        _ = try await claudeOutput(arguments, in: folder, environment: environment, timeout: .seconds(60))
    }

    @concurrent static func claudeOutput(_ arguments: [String], in folder: URL, environment: [String: String] = [:], timeout: Duration) async throws -> String {
        guard let binary = ClaudeBinary.path() else { throw Failure.claudeMissing }
        let result = try await ChildProcess.run(
            executable: binary,
            arguments: arguments,
            directory: folder,
            environment: ClaudeCodeRegistrar.environment(forBinary: binary).merging(environment) { _, new in new },
            timeout: timeout
        )
        guard result.status == 0 else {
            let message = (result.error.isEmpty ? result.output : result.error).trimmingCharacters(in: .whitespacesAndNewlines)
            throw Failure.failed(message.isEmpty ? "claude exited with \(result.status)" : message)
        }
        return result.output
    }
}

/// Where `claude` is. Looking it up runs a login shell, so it's done once and remembered.
nonisolated enum ClaudeBinary {
    private static let cache = LockedValue<String?>(nil)

    /// Blocking: may run a login shell. Call from `@concurrent` code, or use `locate()`.
    static func path() -> String? {
        if let known = cache.value, FileManager.default.isExecutableFile(atPath: known) { return known }
        let found = ClaudeCodeRegistrar.findClaude()
        cache.value = found
        return found
    }

    /// `path()` off the main actor: a login shell with nvm or oh-my-zsh takes a second or more.
    @concurrent static func locate() async -> String? { path() }

    /// What an earlier lookup found, without looking. For main-actor code that can't wait.
    static var known: String? { cache.value }
}

/// A value behind a lock (`Synchronization.Mutex` needs macOS 15).
nonisolated final class LockedValue<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: Value

    init(_ value: Value) { stored = value }

    var value: Value {
        get { lock.withLock { stored } }
        set { lock.withLock { stored = newValue } }
    }

    /// Sets the value and returns the old one, atomically.
    func exchange(_ value: Value) -> Value {
        lock.withLock {
            let old = stored
            stored = value
            return old
        }
    }
}

/// Runs a command without blocking a thread on it: output goes to files (a full pipe can't stall the
/// child), the exit arrives through `terminationHandler`, and cancelling the task or running past
/// the timeout terminates it.
nonisolated enum ChildProcess {
    struct Result: Sendable {
        var status: Int32
        var output: String
        var error: String
    }

    /// `input`, when given, is the child's standard input (from a file, so a large one can't block).
    static func run(executable: String, arguments: [String], directory: URL, environment: [String: String], timeout: Duration, input: Data? = nil) async throws -> Result {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-mcp-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        let outputURL = scratch.appendingPathComponent("out")
        let errorURL = scratch.appendingPathComponent("err")
        FileManager.default.createFile(atPath: outputURL.path, contents: nil)
        FileManager.default.createFile(atPath: errorURL.path, contents: nil)
        let outputHandle = try FileHandle(forWritingTo: outputURL)
        let errorHandle = try FileHandle(forWritingTo: errorURL)
        defer {
            try? outputHandle.close()
            try? errorHandle.close()
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.currentDirectoryURL = directory
        process.environment = environment
        process.standardOutput = outputHandle
        process.standardError = errorHandle
        if let input {
            let inputURL = scratch.appendingPathComponent("in")
            try input.write(to: inputURL)
            process.standardInput = try FileHandle(forReadingFrom: inputURL)
        } else {
            process.standardInput = FileHandle.nullDevice
        }
        let handle = ProcessHandle(process)

        let watchdog = Task {
            try await Task.sleep(for: timeout)
            handle.stop(timedOut: true)
        }
        defer { watchdog.cancel() }

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
                handle.launch { result in continuation.resume(with: result) }
            }
        } onCancel: {
            handle.stop(timedOut: false)
        }
        try Task.checkCancellation()
        if handle.didTimeOut { throw MCPServersStore.Failure.timedOut }
        let output = (try? Data(contentsOf: outputURL)) ?? Data()
        let error = (try? Data(contentsOf: errorURL)) ?? Data()
        return Result(status: process.terminationStatus, output: String(decoding: output, as: UTF8.self), error: String(decoding: error, as: UTF8.self))
    }
}

/// `Process` isn't `Sendable`; this confines it behind a lock so launching, the exit callback,
/// cancellation and the timeout can't race. `terminate()` before launch would raise, so a stop that
/// comes first just prevents the launch.
nonisolated private final class ProcessHandle: @unchecked Sendable {
    private enum State { case idle, running, stopped }
    private let lock = NSLock()
    private let process: Process
    private var state = State.idle
    private var timedOut = false

    init(_ process: Process) { self.process = process }

    var didTimeOut: Bool { lock.withLock { timedOut } }

    func launch(_ completion: @escaping @Sendable (Result<Void, any Error>) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        guard state == .idle else {
            completion(.failure(CancellationError()))
            return
        }
        process.terminationHandler = { _ in completion(.success(())) }
        do {
            try process.run()
            state = .running
        } catch {
            process.terminationHandler = nil
            state = .stopped
            completion(.failure(error))
        }
    }

    func stop(timedOut: Bool) {
        lock.lock()
        defer { lock.unlock() }
        switch state {
        case .idle:
            state = .stopped
        case .running:
            if timedOut { self.timedOut = true }
            if process.isRunning { process.terminate() }
        case .stopped:
            break
        }
    }
}
