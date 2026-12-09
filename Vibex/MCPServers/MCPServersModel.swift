import Foundation
import Observation
import os

/// The MCP sidebar and marketplace: what's installed, whether it connects, featured servers, and
/// registry search. Reads Claude Code's files off the main actor and changes them only through
/// `claude mcp`, then reads them again, so what it shows is what Claude Code has.
@Observable
final class MCPServersModel {
    /// A server being added, removed or put back, by `InstalledMCPServer.id` or spec name.
    enum Activity: Equatable { case installing, removing }

    /// A short-lived message above the list.
    enum Notice: Equatable {
        /// Removed, with what it takes to put it back.
        case removed(InstalledMCPServer)
    }

    struct PendingInstall: Equatable {
        var spec: MCPServerSpec
        var scope: InstalledMCPServer.Scope
    }

    // Config
    private(set) var installed: [InstalledMCPServer] = []
    /// False until the config has been read once, so the sidebar can tell "loading" from "none".
    private(set) var hasLoaded = false
    /// `~/.claude.json` couldn't be read; the last good list stays on screen.
    private(set) var configProblem: String?
    /// Names in more than one scope, by row id: the scope that wins instead.
    private(set) var shadowedBy: [String: InstalledMCPServer.Scope] = [:]

    // Health, from `claude mcp list`
    private(set) var health: [String: MCPHealth] = [:]
    /// Servers Claude Code gets from plugins and claude.ai rather than its config files.
    private(set) var external: [InstalledMCPServer] = []
    private(set) var isCheckingHealth = false
    private(set) var healthCheckedAt: Date?
    private(set) var healthProblem: String?

    // Actions
    private(set) var activity: [String: Activity] = [:]
    private(set) var notice: Notice?
    /// The last install or remove that failed.
    var actionProblem: String?
    /// The server waiting on API keys or tokens before it can be installed.
    var pendingInstall: PendingInstall?

    // Search
    var query = "" {
        didSet { if query != oldValue { scheduleSearch() } }
    }
    private(set) var results: [MCPServerSpec] = []
    private(set) var isSearching = false
    private(set) var searchProblem: String?

    let featured = MCPFeatured.servers
    let folder: URL
    /// Which half of the marketplace tab shows: MCP servers, or Claude's plugin directory.
    var section = MarketplaceSection.servers
    /// Plugins can bundle MCP servers, so they share the tab.
    let plugins: PluginsModel
    var projectName: String { folder.lastPathComponent }
    /// Types a command into a new terminal tab in this project; set by the window.
    @ObservationIgnored var runInTerminal: ((String) -> Void)?

    @ObservationIgnored private var searchTask: Task<Void, Never>?
    @ObservationIgnored private var reloadTask: Task<Void, Never>?
    @ObservationIgnored private var healthTask: Task<Void, Never>?
    @ObservationIgnored private var noticeTask: Task<Void, Never>?
    /// A health check was asked for while one ran; its answer may predate the change.
    @ObservationIgnored private var healthIsStale = false
    /// `claude mcp list` starts every server, so opening the panel doesn't re-run it more often than this.
    static let healthInterval: TimeInterval = 60

    init(folder: URL) {
        self.folder = folder
        plugins = PluginsModel(folder: folder)
    }

    // MARK: Reading

    /// Re-reads the config (cheap) and checks connections if the last check is old.
    func refresh() {
        reload()
        checkHealth(force: false)
    }

    /// The refresh button and every change: re-read and check connections now.
    func refreshNow() {
        reload()
        checkHealth(force: true)
    }

    private func reload() {
        reloadTask?.cancel()
        let folder = folder
        reloadTask = Task {
            let result = await Self.read(folder)
            guard !Task.isCancelled else { return }
            apply(result)
        }
    }

    /// Waits for a fresh read, for actions that need to see their own result.
    private func reloadAndWait() async {
        reloadTask?.cancel()
        apply(await Self.read(folder))
    }

    private func apply(_ result: Result<[InstalledMCPServer], MCPServersStore.Failure>) {
        hasLoaded = true
        switch result {
        case let .success(list):
            configProblem = nil
            if list != installed { installed = list }
            shadowedBy = MCPServersStore.shadowed(in: list)
            external = Self.external(from: lastReports, installed: list)
        case let .failure(failure):
            configProblem = failure.localizedDescription
        }
    }

    @concurrent private static func read(_ folder: URL) async -> Result<[InstalledMCPServer], MCPServersStore.Failure> {
        do {
            return .success(try MCPServersStore.installed(project: folder))
        } catch let failure as MCPServersStore.Failure {
            return .failure(failure)
        } catch {
            return .failure(.failed(error.localizedDescription))
        }
    }

    @ObservationIgnored private var lastReports: [MCPHealthReport] = []

    private func checkHealth(force: Bool) {
        if isCheckingHealth {
            if force { healthIsStale = true }
            return
        }
        if !force, let healthCheckedAt, Date().timeIntervalSince(healthCheckedAt) < Self.healthInterval { return }
        isCheckingHealth = true
        healthIsStale = false
        let folder = folder
        healthTask = Task {
            do {
                let reports = try await MCPServersStore.health(in: folder)
                lastReports = reports
                health = Dictionary(reports.map { ($0.name, $0.health) }, uniquingKeysWith: { first, _ in first })
                external = Self.external(from: reports, installed: installed)
                healthProblem = nil
                healthCheckedAt = Date()
            } catch is CancellationError {
            } catch {
                healthProblem = error.localizedDescription
                healthCheckedAt = Date()
            }
            isCheckingHealth = false
            if healthIsStale { checkHealth(force: true) }
        }
    }

    /// Servers `claude mcp list` reports that aren't in the config files Vibex reads.
    static func external(from reports: [MCPHealthReport], installed: [InstalledMCPServer]) -> [InstalledMCPServer] {
        let configured = Set(installed.map(\.name))
        return reports.filter { !configured.contains($0.name) }.map { report in
            let origin = report.name.hasPrefix("plugin:") ? String(localized: "Plugin")
                : report.name.hasPrefix("claude.ai ") ? "claude.ai"
                : "Claude Code"
            return InstalledMCPServer(name: report.name, scope: .user, detail: report.target, origin: origin)
        }
    }

    func health(of server: InstalledMCPServer) -> MCPHealth? {
        shadowedBy[server.id] == nil ? health[server.name] : nil
    }

    /// Something to do in Claude Code before some server works.
    var attentionCount: Int {
        (installed + external).filter { health(of: $0)?.needsAttention == true }.count
    }

    // MARK: Marketplace state

    /// The scopes a catalog entry is installed in, by name (Claude Code's key in every scope).
    func installedScopes(of spec: MCPServerSpec) -> Set<InstalledMCPServer.Scope> {
        Set(installed.filter { $0.name == spec.name && $0.inheritedFrom == nil }.map(\.scope))
    }

    func isInstalling(_ spec: MCPServerSpec) -> Bool { activity[spec.name] == .installing }

    func installedServer(for spec: MCPServerSpec) -> InstalledMCPServer? {
        installed.filter { $0.name == spec.name }.max { $0.scope.precedence < $1.scope.precedence }
    }

    /// The trimmed query, or nil when it's too short to search.
    var searchText: String? {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.count >= 2 ? text : nil
    }

    /// Featured servers that match the query, shown above the registry's results.
    var featuredMatches: [MCPServerSpec] {
        guard let text = searchText else { return featured }
        return featured.filter { $0.matches(text) }
    }

    /// The registry's results, without the ones already shown as featured.
    var registryResults: [MCPServerSpec] {
        let featuredNames = Set(featuredMatches.map(\.name))
        return results.filter { !featuredNames.contains($0.name) }
    }

    // MARK: Changing

    /// Installs straight away, or asks for the fields it needs first.
    func install(_ spec: MCPServerSpec, scope: InstalledMCPServer.Scope) {
        if spec.inputs.contains(where: \.isRequired) {
            pendingInstall = PendingInstall(spec: spec, scope: scope)
        } else {
            install(spec, scope: scope, values: [:])
        }
    }

    func install(_ spec: MCPServerSpec, scope: InstalledMCPServer.Scope, values: [String: String]) {
        guard activity[spec.name] == nil else { return }
        pendingInstall = nil
        activity[spec.name] = .installing
        actionProblem = nil
        let folder = folder
        Task {
            do {
                try await MCPServersStore.claude(spec.addArguments(scope: scope.rawValue, values: values), in: folder)
                Log.mcp.info("installed MCP server \(spec.name, privacy: .public) (\(scope.rawValue, privacy: .public))")
            } catch {
                actionProblem = String(localized: "Couldn't install \(spec.title): \(error.localizedDescription)")
            }
            await reloadAndWait()
            activity[spec.name] = nil
            checkHealth(force: true)
        }
    }

    func remove(_ server: InstalledMCPServer) {
        guard server.canRemove, activity[server.id] == nil else { return }
        activity[server.id] = .removing
        actionProblem = nil
        let folder = folder
        Task {
            do {
                try await MCPServersStore.claude(["mcp", "remove", server.name, "--scope", server.scope.rawValue], in: folder)
                Log.mcp.info("removed MCP server \(server.name, privacy: .public) (\(server.scope.rawValue, privacy: .public))")
                if server.json != nil { show(.removed(server)) }
            } catch {
                actionProblem = String(localized: "Couldn't remove \(server.displayName): \(error.localizedDescription)")
            }
            await reloadAndWait()
            activity[server.id] = nil
            checkHealth(force: true)
        }
    }

    /// Puts a removed server back exactly as it was, keys and all.
    func undoRemove() {
        guard case let .removed(server)? = notice, let json = server.json else { return }
        dismissNotice()
        activity[server.id] = .installing
        actionProblem = nil
        let folder = folder
        Task {
            do {
                try await MCPServersStore.claude(["mcp", "add-json", server.name, json, "--scope", server.scope.rawValue], in: folder)
            } catch {
                actionProblem = String(localized: "Couldn't put \(server.displayName) back: \(error.localizedDescription)")
            }
            await reloadAndWait()
            activity[server.id] = nil
            checkHealth(force: true)
        }
    }

    func dismissNotice() {
        noticeTask?.cancel()
        notice = nil
    }

    private func show(_ notice: Notice) {
        self.notice = notice
        noticeTask?.cancel()
        noticeTask = Task {
            try? await Task.sleep(for: .seconds(12))
            guard !Task.isCancelled else { return }
            self.notice = nil
        }
    }

    /// Signs in to a remote server in a terminal tab: `claude mcp login` opens the browser and waits
    /// for the redirect. Checks again afterwards, when the user comes back.
    func signIn(_ server: InstalledMCPServer) {
        runInTerminal?("claude mcp login " + TerminalPaneViewController.shellQuoted(server.name))
        healthCheckedAt = nil
    }

    /// Claude Code asks to approve a project's `.mcp.json` servers when it starts in the folder.
    func openClaudeToApprove() {
        runInTerminal?("claude")
        healthCheckedAt = nil
    }

    var canRunInTerminal: Bool { runInTerminal != nil }

    // MARK: Search

    private func scheduleSearch() {
        searchTask?.cancel()
        guard let text = searchText else {
            results = []
            isSearching = false
            searchProblem = nil
            return
        }
        isSearching = true
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            do {
                let found = try await MCPRegistry.search(text)
                guard !Task.isCancelled else { return }
                results = found
                searchProblem = nil
            } catch {
                guard !Task.isCancelled else { return }
                results = []
                searchProblem = error.localizedDescription
            }
            isSearching = false
        }
    }

    func retrySearch() { scheduleSearch() }
}

enum MarketplaceSection: Hashable {
    case servers, plugins
}

extension MCPServerSpec {
    nonisolated func matches(_ text: String) -> Bool {
        [name, title, summary].contains { $0.localizedStandardContains(text) }
    }
}
