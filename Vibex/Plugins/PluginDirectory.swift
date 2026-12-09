import Foundation

/// Who reviewed a plugin before Claude's directory listed it.
nonisolated enum PluginReview: Int, Sendable, Comparable {
    case none, partner, anthropic

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// What a plugin adds to Claude Code, by name.
nonisolated struct PluginContents: Equatable, Sendable {
    var skills: [String] = []
    var commands: [String] = []
    var agents: [String] = []
    var hooks: [String] = []
    var mcpServers: [String] = []
    var lspServers: [String] = []

    var isEmpty: Bool { total == 0 }
    var total: Int { skills.count + commands.count + agents.count + hooks.count + mcpServers.count + lspServers.count }
}

/// What a plugin costs in context, in tokens: always, and each time one of its skills or agents runs.
nonisolated struct PluginTokens: Equatable, Sendable {
    var alwaysOn: Int
    var onInvoke: Int
}

/// One plugin Vibex can show: a listing in Claude's plugin directory, or a plugin in a marketplace the
/// user added, with what's known about it from Claude Code's caches.
nonisolated struct PluginListing: Identifiable, Equatable, Sendable {
    /// What `claude plugin install` takes: "name@marketplace".
    var id: String
    /// The installable name, before the "@".
    var name: String
    var title: String
    var summary: String
    var publisher: String?
    var version: String?
    var updated: Date?
    var marketplace: String
    /// The same plugin's id in a local marketplace (claude-plugins-official lists many directory plugins
    /// too), so an install from either shows on this one listing.
    var aliases: [String] = []
    /// Where the code lives, as a page to open.
    var repository: URL?
    var homepage: URL?
    var category: String?
    var review: PluginReview = .none
    /// "claude_code", "cowork", "claude_ai"; empty means every surface.
    var surfaces: [String] = []
    /// Claude Code can install it: listed for Claude Code, pinned to a reviewed commit, from a URL it accepts.
    var worksInClaudeCode = true
    var contents: PluginContents?
    var tokens: PluginTokens?
    var installs: Int?
    /// The directory's own order (its "popular" ranking); local marketplace extras come after it.
    var rank: Int
    /// "github.com/owner/repo#path": how Claude Code ties a directory listing to its source.
    var repositoryKey: String?

    var marketplaceLabel: String {
        marketplace == PluginDirectory.marketplace ? String(localized: "Claude's directory") : marketplace
    }

    /// Lowercased name, title, summary and publisher, for search.
    var searchText: String {
        [title, name, summary, publisher ?? "", category ?? ""].joined(separator: "\n").lowercased()
    }

    /// Whether it ships MCP servers: known from its contents, else guessed from its description.
    var hasMCPServers: Bool {
        if let contents { return !contents.mcpServers.isEmpty }
        return Self.mentions(["mcp", "model context protocol"], in: "\(title) \(name) \(summary)")
    }

    var hasSkills: Bool {
        if let contents { return !contents.skills.isEmpty }
        return Self.mentions(["skill"], in: "\(title) \(name) \(summary)")
    }

    var hasCommands: Bool {
        if let contents { return !contents.commands.isEmpty }
        return Self.mentions(["command", "slash"], in: "\(title) \(name) \(summary)")
    }

    /// A word that starts with one of `words`: "MCP" and "MCPs" but not "mcpherson".
    private static func mentions(_ words: [String], in text: String) -> Bool {
        let lower = text.lowercased()
        return words.contains { word in
            var start = lower.startIndex
            while let range = lower.range(of: word, range: start..<lower.endIndex) {
                let before = range.lowerBound == lower.startIndex ? nil : lower[lower.index(before: range.lowerBound)]
                if before.map({ !$0.isLetter && !$0.isNumber }) ?? true {
                    if word != "mcp" { return true }
                    let after = range.upperBound == lower.endIndex ? nil : lower[range.upperBound]
                    if after.map({ !$0.isLetter || $0 == "s" }) ?? true { return true }
                }
                start = range.upperBound
            }
            return false
        }
    }

    /// Who made it, for the row's meta line.
    var byline: String? { publisher ?? repositoryOwner }

    /// "obra" from github.com/obra/superpowers.
    var repositoryOwner: String? {
        guard let key = repositoryKey else { return nil }
        let parts = key.split(separator: "#", maxSplits: 1).first?.split(separator: "/") ?? []
        return parts.count >= 2 ? String(parts[1]) : nil
    }

    var installCommand: String { "claude plugin install \(id)" }
}

/// Everything Vibex could read about the plugins on offer.
nonisolated struct PluginCatalog: Equatable, Sendable {
    enum DirectoryState: Equatable, Sendable {
        case loaded
        /// Claude Code hasn't downloaded the directory on this Mac yet.
        case missing
        /// The file is there but Vibex couldn't read it (written by a newer Claude Code, or half-written).
        case unreadable
    }

    var listings: [PluginListing] = []
    var directory: DirectoryState = .missing
    var fetchedAt: Date?
    /// Marketplaces the user added, by name.
    var marketplaces: [String] = []

    /// Categories that some listing has, sorted.
    var categories: [String] {
        Array(Set(listings.compactMap(\.category))).sorted()
    }
}

/// Reads what Claude Code keeps in `~/.claude/plugins`: the plugin directory it downloads
/// (`plugin-directory-cache-v2.json`), the marketplaces the user added, and the catalog cache with
/// each official plugin's components, token cost and install count. Never writes there.
nonisolated enum PluginDirectory {
    /// The marketplace name Claude Code installs directory listings under.
    static let marketplace = "anthropic-plugin-directory"

    static var pluginsFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/plugins", isDirectory: true)
    }

    static func read(pluginsFolder: URL = pluginsFolder) -> PluginCatalog {
        var catalog = PluginCatalog()
        let details = readCatalogCache(pluginsFolder.appendingPathComponent("plugin-catalog-cache.json"))
        let marketplaces = readMarketplaces(pluginsFolder)
        catalog.marketplaces = marketplaces.map(\.name)

        var listings: [PluginListing] = []
        let directoryFile = pluginsFolder.appendingPathComponent("plugin-directory-cache-v2.json")
        if let data = try? Data(contentsOf: directoryFile) {
            if let parsed = parseDirectory(data) {
                catalog.directory = .loaded
                catalog.fetchedAt = parsed.fetchedAt
                listings = parsed.listings
            } else {
                catalog.directory = .unreadable
            }
        }
        catalog.listings = merge(directory: listings, marketplaces: marketplaces, details: details)
        return catalog
    }

    // MARK: The directory

    struct ParsedDirectory: Sendable {
        var fetchedAt: Date?
        var listings: [PluginListing]
    }

    /// The directory cache: `listings` in the directory's order, and `entryNames`, the installable name
    /// Claude Code gave each listing id (it settles clashes, so "Humanizer" may be "humanizer-blader").
    static func parseDirectory(_ data: Data) -> ParsedDirectory? {
        guard let raw = try? JSONDecoder().decode(RawDirectory.self, from: data), raw.schemaVersion == 2 else { return nil }
        let names = raw.entryNames ?? [:]
        var seen = Set<String>()
        var listings: [PluginListing] = []
        for (index, item) in (raw.listings ?? []).enumerated() {
            guard let row = item.value, let name = names[row.id] ?? fallbackName(row.name), seen.insert(name).inserted else { continue }
            let repository = row.source?.repository
            let key = repository.flatMap { repositoryKey(url: $0.url, path: $0.path) }
            let review: PluginReview = row.checks?.review?.state == "done"
                ? (row.checks?.review?.by?.type == "anthropic" ? .anthropic : .partner)
                : .none
            let surfaces = row.surfaces ?? []
            listings.append(PluginListing(
                id: "\(name)@\(marketplace)",
                name: name,
                title: row.name?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfBlank ?? name,
                summary: row.summary?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                publisher: row.publisher?.name?.nilIfBlank,
                version: row.release?.version?.nilIfBlank,
                updated: parseDate(row.updated_time),
                marketplace: marketplace,
                repository: repository.flatMap { browsableURL(url: $0.url, path: $0.path) },
                homepage: (row.links?["homepage"] ?? row.links?["documentation"]).flatMap(URL.init(string:)),
                review: review,
                surfaces: surfaces,
                worksInClaudeCode: installable(surfaces: surfaces, url: repository?.url, commit: repository?.reviewed_commit),
                rank: index,
                repositoryKey: key
            ))
        }
        return ParsedDirectory(fetchedAt: parseDate(raw.fetchedAt), listings: listings)
    }

    /// Claude Code's own test for a listing it can install: meant for Claude Code (or every surface),
    /// pinned to a full commit, from an https URL.
    static func installable(surfaces: [String], url: String?, commit: String?) -> Bool {
        guard surfaces.isEmpty || surfaces.contains("claude_code") else { return false }
        guard let commit, commit.count == 40, commit.allSatisfy({ $0.isHexDigit && !$0.isUppercase }) else { return false }
        return url?.hasPrefix("https://") == true
    }

    /// A name for a listing the cache gave none: lowercase, dashes for anything else.
    static func fallbackName(_ title: String?) -> String? {
        guard let title else { return nil }
        var name = ""
        for character in title.lowercased() {
            if character.isASCII, character.isLetter || character.isNumber || "._-".contains(character) {
                name.append(character)
            } else if name.last != "-" {
                name.append("-")
            }
        }
        name = name.trimmingCharacters(in: CharacterSet(charactersIn: "-._"))
        return name.isEmpty ? nil : String(name.prefix(64))
    }

    // MARK: Marketplaces

    struct Marketplace: Sendable {
        var name: String
        /// "github.com/anthropics/claude-plugins-official", for sources relative to the marketplace.
        var repositoryKey: String?
        var plugins: [RawMarketplacePlugin]
    }

    /// Marketplaces from `known_marketplaces.json`, else every folder in `marketplaces/`.
    static func readMarketplaces(_ pluginsFolder: URL) -> [Marketplace] {
        var locations: [(name: String, folder: URL, repository: String?)] = []
        if let data = try? Data(contentsOf: pluginsFolder.appendingPathComponent("known_marketplaces.json")),
           let known = try? JSONDecoder().decode([String: RawKnownMarketplace].self, from: data) {
            for (name, entry) in known.sorted(by: { $0.key < $1.key }) {
                let folder = entry.installLocation.map { URL(fileURLWithPath: $0) }
                    ?? pluginsFolder.appendingPathComponent("marketplaces/\(name)")
                let repository = entry.source?.repo.map { "github.com/\($0.lowercased())" }
                    ?? entry.source?.url.flatMap { repositoryKey(url: $0, path: nil) }.map { String($0.dropLast()) }
                locations.append((name, folder, repository))
            }
        } else if let folders = try? FileManager.default.contentsOfDirectory(at: pluginsFolder.appendingPathComponent("marketplaces"), includingPropertiesForKeys: nil) {
            for folder in folders.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) where !folder.lastPathComponent.hasPrefix(".") {
                locations.append((folder.lastPathComponent, folder, nil))
            }
        }
        return locations.compactMap { location in
            let file = location.folder.appendingPathComponent(".claude-plugin/marketplace.json")
            guard let data = try? Data(contentsOf: file),
                  let raw = try? JSONDecoder().decode(RawMarketplace.self, from: data) else { return nil }
            return Marketplace(name: location.name, repositoryKey: location.repository, plugins: (raw.plugins ?? []).compactMap(\.value))
        }
    }

    /// "github.com/owner/repo#path" for a marketplace entry's source.
    static func repositoryKey(of source: RawPluginSource?, in marketplace: Marketplace) -> String? {
        switch source {
        case let .relative(path)?:
            return marketplace.repositoryKey.map { "\($0)#\(trimmedPath(path))" }
        case let .object(object)?:
            if let repo = object.repo { return "github.com/\(repo.lowercased())#\(trimmedPath(object.path ?? ""))" }
            return object.url.flatMap { repositoryKey(url: $0, path: object.path) }
        case nil:
            return nil
        }
    }

    // MARK: The catalog cache

    struct Details: Sendable {
        var contents: PluginContents
        var tokens: PluginTokens?
        var installs: Int?
        var updated: Date?
        var version: String?
    }

    /// Components, token cost and installs, by "name@marketplace".
    static func readCatalogCache(_ file: URL) -> [String: Details] {
        guard let data = try? Data(contentsOf: file) else { return [:] }
        return parseCatalogCache(data)
    }

    static func parseCatalogCache(_ data: Data) -> [String: Details] {
        guard let raw = try? JSONDecoder().decode(RawCatalogCache.self, from: data) else { return [:] }
        var details: [String: Details] = [:]
        for (id, item) in raw.catalog?.plugins ?? [:] {
            guard let entry = item.value else { continue }
            let components = entry.components
            let contents = PluginContents(
                skills: components?.skills?.map(\.name) ?? [],
                commands: components?.commands?.map(\.name) ?? [],
                agents: components?.agents?.map(\.name) ?? [],
                hooks: components?.hooks?.map(\.name) ?? [],
                mcpServers: components?.mcpServers?.map(\.name) ?? [],
                lspServers: components?.lspServers?.map(\.name) ?? []
            )
            // Costs are per model; the largest is the honest one to show.
            let tokens = entry.tokens?.values.max { $0.always_on ?? 0 < $1.always_on ?? 0 }
                .map { PluginTokens(alwaysOn: $0.always_on ?? 0, onInvoke: $0.on_invoke ?? 0) }
            details[id] = Details(contents: contents, tokens: tokens, installs: entry.unique_installs,
                                  updated: parseDate(entry.last_updated), version: entry.version)
        }
        return details
    }

    // MARK: Merging

    /// Directory listings first, in the directory's order, each enriched by the marketplace entry with the
    /// same source; then marketplace plugins the directory doesn't list.
    static func merge(directory: [PluginListing], marketplaces: [Marketplace], details: [String: Details]) -> [PluginListing] {
        var listings = directory
        var byKey: [String: Int] = [:]
        for (index, listing) in listings.enumerated() {
            if let key = listing.repositoryKey, byKey[key] == nil { byKey[key] = index }
        }
        var takenIDs = Set(listings.map(\.id))
        var nextRank = listings.count
        for marketplace in marketplaces {
            for plugin in marketplace.plugins {
                let id = "\(plugin.name)@\(marketplace.name)"
                let key = repositoryKey(of: plugin.source, in: marketplace)
                let detail = details[id]
                if let key, let index = byKey[key] {
                    var listing = listings[index]
                    listing.aliases.append(id)
                    listing.category = listing.category ?? plugin.category?.nilIfBlank
                    listing.homepage = listing.homepage ?? plugin.homepage.flatMap(URL.init(string:))
                    listing.publisher = listing.publisher ?? plugin.author?.name?.nilIfBlank
                    if let detail { apply(detail, to: &listing) }
                    listings[index] = listing
                    continue
                }
                guard takenIDs.insert(id).inserted else { continue }
                var listing = PluginListing(
                    id: id,
                    name: plugin.name,
                    title: plugin.name,
                    summary: plugin.description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                    publisher: plugin.author?.name?.nilIfBlank,
                    version: plugin.version?.nilIfBlank,
                    marketplace: marketplace.name,
                    repository: repositoryURL(of: plugin, key: key),
                    homepage: plugin.homepage.flatMap(URL.init(string:)),
                    category: plugin.category?.nilIfBlank,
                    rank: nextRank,
                    repositoryKey: key
                )
                if let detail { apply(detail, to: &listing) }
                listings.append(listing)
                nextRank += 1
            }
        }
        return listings
    }

    private static func apply(_ detail: Details, to listing: inout PluginListing) {
        listing.contents = detail.contents
        listing.tokens = detail.tokens
        listing.installs = detail.installs
        listing.updated = listing.updated ?? detail.updated
        listing.version = listing.version ?? detail.version
    }

    private static func repositoryURL(of plugin: RawMarketplacePlugin, key: String?) -> URL? {
        if let repository = plugin.repository, let url = URL(string: repository), url.scheme == "https" { return url }
        guard let key else { return nil }
        let parts = key.split(separator: "#", maxSplits: 1).map(String.init)
        return browsableURL(url: "https://\(parts[0])", path: parts.count > 1 ? parts[1] : nil)
    }

    // MARK: Helpers

    /// "https://github.com/Owner/Repo.git" + "plugins/x/" → "github.com/owner/repo#plugins/x", the way
    /// Claude Code keys a listing's source.
    static func repositoryKey(url: String, path: String?) -> String? {
        var host = url.trimmingCharacters(in: .whitespaces)
        for scheme in ["https://", "http://"] where host.hasPrefix(scheme) { host.removeFirst(scheme.count) }
        while host.hasSuffix("/") { host.removeLast() }
        if host.lowercased().hasSuffix(".git") { host.removeLast(4) }
        guard !host.isEmpty, host.contains("/") else { return nil }
        return "\(host.lowercased())#\(trimmedPath(path ?? ""))"
    }

    /// "./plugins/x/" → "plugins/x"
    static func trimmedPath(_ path: String) -> String {
        var path = Substring(path)
        while path.hasPrefix("./") { path = path.dropFirst(2) }
        return path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    /// A page for the source: GitHub's tree view for a folder of a repository.
    static func browsableURL(url: String, path: String?) -> URL? {
        var base = url
        if base.hasSuffix(".git") { base.removeLast(4) }
        while base.hasSuffix("/") { base.removeLast() }
        guard base.hasPrefix("https://") else { return nil }
        let folder = trimmedPath(path ?? "")
        if folder.isEmpty { return URL(string: base) }
        if base.hasPrefix("https://github.com/") { return URL(string: "\(base)/tree/HEAD/\(folder)") }
        return URL(string: base)
    }

    /// ISO 8601 with or without fractional seconds (the directory writes six digits, which Foundation's
    /// parser refuses), with "Z" or an offset.
    static func parseDate(_ text: String?) -> Date? {
        guard var text, !text.isEmpty else { return nil }
        if let dot = text.firstIndex(of: "."), let end = text[dot...].dropFirst().firstIndex(where: { !$0.isNumber }) {
            text.removeSubrange(dot..<end)
        }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }
}

// MARK: - The files' shapes

/// Decodes what it can and leaves nil for an entry it can't, so one odd row doesn't hide the rest.
nonisolated struct Lenient<Value: Decodable & Sendable>: Decodable, Sendable {
    var value: Value?

    init(from decoder: any Decoder) throws {
        value = try? Value(from: decoder)
    }
}

// The snake_case names are the files' own.
// swiftlint:disable identifier_name
nonisolated struct RawDirectory: Decodable, Sendable {
    var schemaVersion: Int?
    var fetchedAt: String?
    var listings: [Lenient<RawListing>]?
    var entryNames: [String: String]?
}

nonisolated struct RawListing: Decodable, Sendable {
    struct Release: Decodable, Sendable { var version: String? }
    struct Repository: Decodable, Sendable {
        var url: String
        var path: String?
        var reviewed_commit: String?
    }
    struct Source: Decodable, Sendable { var repository: Repository? }
    struct Reviewer: Decodable, Sendable { var type: String? }
    struct Review: Decodable, Sendable {
        var state: String?
        var by: Reviewer?
    }
    struct Checks: Decodable, Sendable { var review: Review? }
    struct Publisher: Decodable, Sendable { var name: String? }

    var id: String
    var name: String?
    var updated_time: String?
    var summary: String?
    var release: Release?
    var links: [String: String]?
    var surfaces: [String]?
    var source: Source?
    var checks: Checks?
    var publisher: Publisher?
}

nonisolated struct RawKnownMarketplace: Decodable, Sendable {
    struct Source: Decodable, Sendable {
        var repo: String?
        var url: String?
    }
    var source: Source?
    var installLocation: String?
}

nonisolated struct RawMarketplace: Decodable, Sendable {
    var plugins: [Lenient<RawMarketplacePlugin>]?
}

nonisolated struct RawMarketplacePlugin: Decodable, Sendable {
    struct Author: Decodable, Sendable { var name: String? }

    var name: String
    var description: String?
    var version: String?
    var author: Author?
    var category: String?
    var homepage: String?
    var repository: String?
    var source: RawPluginSource?
}

/// A marketplace entry's source: a path inside the marketplace's repository, or where to fetch it.
nonisolated enum RawPluginSource: Decodable, Sendable {
    struct Object: Decodable, Sendable {
        var source: String?
        var url: String?
        var repo: String?
        var path: String?
    }

    case relative(String)
    case object(Object)

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let path = try? container.decode(String.self) {
            self = .relative(path)
        } else {
            self = .object(try container.decode(Object.self))
        }
    }
}

nonisolated struct RawCatalogCache: Decodable, Sendable {
    struct Catalog: Decodable, Sendable { var plugins: [String: Lenient<Entry>]? }
    struct Cost: Decodable, Sendable {
        var always_on: Int?
        var on_invoke: Int?
    }
    struct Components: Decodable, Sendable {
        var skills: [NamedItem]?
        var commands: [NamedItem]?
        var agents: [NamedItem]?
        var hooks: [NamedItem]?
        var mcpServers: [NamedItem]?
        var lspServers: [NamedItem]?
    }
    struct Entry: Decodable, Sendable {
        var components: Components?
        var tokens: [String: Cost]?
        var unique_installs: Int?
        var last_updated: String?
        var version: String?
    }

    var catalog: Catalog?
}

// swiftlint:enable identifier_name

/// A component listed as "name" or as {"name": ...}.
nonisolated struct NamedItem: Decodable, Sendable {
    var name: String

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let name = try? container.decode(String.self) {
            self.name = name
        } else {
            struct Object: Decodable { var name: String }
            name = try container.decode(Object.self).name
        }
    }
}

extension String {
    nonisolated var nilIfBlank: String? {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
    }
}
