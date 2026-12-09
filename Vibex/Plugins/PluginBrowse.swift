import Foundation

/// A narrowing of the plugin list; several together must all hold.
nonisolated enum PluginFilter: String, CaseIterable, Sendable {
    /// Reviewed by Anthropic or a partner before listing.
    case reviewed
    /// Reviewed by Anthropic.
    case anthropic
    case mcpServers
    case skills
    case commands
    /// Claude Code can install it (some listings are for Cowork or claude.ai only).
    case claudeCode
}

nonisolated enum PluginSort: String, CaseIterable, Sendable {
    /// The directory's own order.
    case popular
    /// By unique installs, where the catalog knows them.
    case installs
    case updated
    case name
}

nonisolated struct PluginQuery: Equatable, Sendable {
    var text = ""
    var filters: Set<PluginFilter> = [.claudeCode]
    var category: String?
    var sort = PluginSort.popular
}

/// What search and the filters need from each listing, worked out once per load rather than per keystroke.
nonisolated struct PluginSearchIndex: Sendable {
    struct Entry: Sendable {
        var text: String
        var hasMCPServers: Bool
        var hasSkills: Bool
        var hasCommands: Bool
    }

    var entries: [Entry]

    init(_ listings: [PluginListing]) {
        entries = listings.map {
            Entry(text: $0.searchText, hasMCPServers: $0.hasMCPServers, hasSkills: $0.hasSkills, hasCommands: $0.hasCommands)
        }
    }
}

/// Search, filters and sort over a few thousand listings, fast enough to run on every keystroke.
nonisolated enum PluginBrowse {
    /// Listings that match, in order: when searching, names that start with the text come first, then
    /// names that contain it, then the rest; each group in the chosen sort.
    static func results(_ listings: [PluginListing], index: PluginSearchIndex? = nil, query: PluginQuery) -> [PluginListing] {
        let index = index ?? PluginSearchIndex(listings)
        let words = query.text.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        var matched: [(listing: PluginListing, relevance: Int)] = []
        matched.reserveCapacity(listings.count)
        for (position, listing) in listings.enumerated() {
            let entry = index.entries[position]
            guard passes(listing, entry, query) else { continue }
            if words.isEmpty {
                matched.append((listing, 0))
                continue
            }
            guard words.allSatisfy({ contains(entry.text, $0) }) else { continue }
            matched.append((listing, relevance(of: listing, words: words)))
        }
        matched.sort { lhs, rhs in
            if lhs.relevance != rhs.relevance { return lhs.relevance < rhs.relevance }
            return ordered(lhs.listing, rhs.listing, by: query.sort)
        }
        return matched.map(\.listing)
    }

    static func passes(_ listing: PluginListing, _ entry: PluginSearchIndex.Entry, _ query: PluginQuery) -> Bool {
        if let category = query.category, listing.category != category { return false }
        for filter in query.filters {
            switch filter {
            case .reviewed: if listing.review == .none { return false }
            case .anthropic: if listing.review != .anthropic { return false }
            case .mcpServers: if !entry.hasMCPServers { return false }
            case .skills: if !entry.hasSkills { return false }
            case .commands: if !entry.hasCommands { return false }
            case .claudeCode: if !listing.worksInClaudeCode { return false }
            }
        }
        return true
    }

    /// A byte search: `String.contains` is about twenty times slower over a few thousand summaries.
    /// Both sides are lowercased already.
    static func contains(_ haystack: String, _ needle: String) -> Bool {
        let found = haystack.utf8.withContiguousStorageIfAvailable { text in
            needle.utf8.withContiguousStorageIfAvailable { word in
                word.isEmpty || memmem(text.baseAddress, text.count, word.baseAddress, word.count) != nil
            }
        }
        return (found ?? nil) ?? haystack.contains(needle)
    }

    /// 0: the title or name starts with the first word; 1: either contains it; 2: only the rest does.
    private static func relevance(of listing: PluginListing, words: [String]) -> Int {
        guard let first = words.first else { return 0 }
        let title = listing.title.lowercased()
        let name = listing.name.lowercased()
        if title.hasPrefix(first) || name.hasPrefix(first) { return 0 }
        if title.contains(first) || name.contains(first) { return 1 }
        return 2
    }

    static func ordered(_ lhs: PluginListing, _ rhs: PluginListing, by sort: PluginSort) -> Bool {
        switch sort {
        case .popular:
            return lhs.rank < rhs.rank
        case .installs:
            // Unknown counts go last, in the directory's order.
            switch (lhs.installs, rhs.installs) {
            case let (left?, right?) where left != right: return left > right
            case (.some, nil): return true
            case (nil, .some): return false
            default: return lhs.rank < rhs.rank
            }
        case .updated:
            switch (lhs.updated, rhs.updated) {
            case let (left?, right?) where left != right: return left > right
            case (.some, nil): return true
            case (nil, .some): return false
            default: return lhs.rank < rhs.rank
            }
        case .name:
            let order = lhs.title.localizedStandardCompare(rhs.title)
            return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
        }
    }
}

// MARK: - The claude CLI

/// `claude plugin …` with `--json`: one result line, `{"outcome": "ok" | "failed", "message": …}`.
nonisolated enum PluginsCLI {
    struct Outcome: Decodable, Equatable, Sendable {
        var outcome: String
        var message: String?
        var failureCode: String?
    }

    static func installArguments(_ id: String, scope: InstalledPlugin.Scope) -> [String] {
        ["plugin", "install", id, "--scope", scope.rawValue, "--json"]
    }

    static func uninstallArguments(_ record: InstalledPlugin) -> [String] {
        ["plugin", "uninstall", record.pluginID, "--scope", record.scope.rawValue, "--json"]
    }

    static func enableArguments(_ record: InstalledPlugin, enabled: Bool) -> [String] {
        ["plugin", enabled ? "enable" : "disable", record.pluginID, "--scope", record.scope.rawValue, "--json"]
    }

    /// Lists every plugin on offer; downloading the directory and catalog again on the way is a side
    /// effect, which makes it the gentlest way to refresh them. Installs nothing.
    static let refreshArguments = ["plugin", "list", "--available", "--json"]

    /// The last line of stdout that is a result object.
    static func outcome(in output: String) -> Outcome? {
        for line in output.split(whereSeparator: \.isNewline).reversed() where line.hasPrefix("{") {
            if let outcome = try? JSONDecoder().decode(Outcome.self, from: Data(line.utf8)) { return outcome }
        }
        return nil
    }

    /// Runs `claude` in `folder` (project and local scope write there) and throws Claude Code's own
    /// message when it fails.
    @concurrent static func run(_ arguments: [String], in folder: URL, environment: [String: String] = [:], timeout: Duration) async throws -> String {
        guard let binary = ClaudeBinary.path() else { throw MCPServersStore.Failure.claudeMissing }
        let result = try await ChildProcess.run(
            executable: binary,
            arguments: arguments,
            directory: folder,
            environment: ClaudeCodeRegistrar.environment(forBinary: binary).merging(environment) { _, new in new },
            timeout: timeout
        )
        if let outcome = outcome(in: result.output) {
            guard outcome.outcome == "ok" else { throw MCPServersStore.Failure.failed(message(for: outcome)) }
            return result.output
        }
        guard result.status == 0 else {
            let text = (result.error.isEmpty ? result.output : result.error).trimmingCharacters(in: .whitespacesAndNewlines)
            throw MCPServersStore.Failure.failed(text.isEmpty ? "claude exited with \(result.status)" : text)
        }
        return result.output
    }

    /// Claude Code's message, with what to do when the plugin wants its install command confirmed.
    static func message(for outcome: Outcome) -> String {
        let text = outcome.message?.nilIfBlank ?? String(localized: "Claude Code couldn't do it.")
        if outcome.failureCode?.contains("command") == true || text.localizedCaseInsensitiveContains("--accept-command") {
            return String(localized: "This plugin runs a command to install itself, which needs your OK. Install it from Claude Code with /plugin.")
        }
        return text
    }
}
