import Foundation

/// A plugin Claude Code has installed, in one scope.
nonisolated struct InstalledPlugin: Identifiable, Equatable, Sendable {
    /// Claude Code's scopes for plugins: every project (user), this project shared through
    /// `.claude/settings.json` (project), or this project on this Mac only (local).
    enum Scope: String, Sendable, CaseIterable {
        case user, project, local
    }

    /// "name@marketplace"
    var pluginID: String
    var scope: Scope
    var projectPath: String?
    var version: String?
    var installPath: String?
    var installedAt: Date?
    /// For a directory install: the listing's "github.com/owner/repo#path".
    var repositoryKey: String?
    /// Whether Claude Code loads it in this project, from the settings files' `enabledPlugins`.
    var isEnabled: Bool

    var id: String { "\(pluginID)|\(scope.rawValue)|\(projectPath ?? "")" }
    var name: String { String(pluginID.split(separator: "@", maxSplits: 1).first ?? Substring(pluginID)) }
    var marketplace: String { pluginID.split(separator: "@", maxSplits: 1).dropFirst().first.map(String.init) ?? "" }
}

/// Reads `installed_plugins.json` and the settings files that turn plugins on and off.
nonisolated enum PluginInstalls {
    static var claudeFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude", isDirectory: true)
    }

    /// The installs that apply to `project`: every user-scope one, and project or local ones made in
    /// this folder (or its repository's root). An install in another project doesn't load here.
    static func read(claudeFolder: URL = claudeFolder, project: URL) -> [InstalledPlugin] {
        let file = claudeFolder.appendingPathComponent("plugins/installed_plugins.json")
        guard let data = try? Data(contentsOf: file),
              let raw = try? JSONDecoder().decode(RawInstalled.self, from: data) else { return [] }
        let here = projectPaths(for: project)
        let enabled = enabledPlugins(claudeFolder: claudeFolder, project: project)
        var records: [InstalledPlugin] = []
        for (pluginID, entries) in raw.plugins ?? [:] {
            for item in entries {
                guard let entry = item.value, let scope = InstalledPlugin.Scope(rawValue: entry.scope ?? "user") else { continue }
                if scope != .user {
                    guard let path = entry.projectPath, here.contains(MCPServersStore.realPath(path)) else { continue }
                }
                records.append(InstalledPlugin(
                    pluginID: pluginID,
                    scope: scope,
                    projectPath: entry.projectPath,
                    version: entry.version,
                    installPath: entry.installPath,
                    installedAt: PluginDirectory.parseDate(entry.installedAt),
                    repositoryKey: entry.directoryRepositoryKey,
                    isEnabled: enabled[pluginID] ?? false
                ))
            }
        }
        return records.sorted { ($0.name, $0.scope.rawValue) < ($1.name, $1.scope.rawValue) }
    }

    /// The folder and its repository's root, symlinks resolved, as Claude Code records project installs.
    static func projectPaths(for project: URL) -> Set<String> {
        let folder = MCPServersStore.realPath(project.path)
        var paths: Set = [folder]
        if let root = MCPServersStore.canonicalGitRoot(from: folder) { paths.insert(root) }
        return paths
    }

    /// `enabledPlugins` merged the way Claude Code merges settings: user, then the project's shared
    /// file, then its local one, the later winning.
    static func enabledPlugins(claudeFolder: URL, project: URL) -> [String: Bool] {
        let files = [
            claudeFolder.appendingPathComponent("settings.json"),
            project.appendingPathComponent(".claude/settings.json"),
            project.appendingPathComponent(".claude/settings.local.json"),
        ]
        var merged: [String: Bool] = [:]
        for file in files {
            guard let data = try? Data(contentsOf: file),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let plugins = object["enabledPlugins"] as? [String: Any] else { continue }
            for (id, value) in plugins {
                if let flag = value as? Bool { merged[id] = flag }
            }
        }
        return merged
    }

    // MARK: What an installed plugin contains

    /// Reads an installed plugin's folder: skills, commands, agents, hooks, and the MCP and LSP servers
    /// in `.mcp.json`, `.lsp.json` or its `plugin.json`.
    static func contents(at installPath: String) -> PluginContents? {
        let root = URL(fileURLWithPath: installPath, isDirectory: true)
        let manager = FileManager.default
        guard manager.fileExists(atPath: root.path) else { return nil }
        var contents = PluginContents()
        contents.skills = subfolders(root.appendingPathComponent("skills")).filter {
            manager.fileExists(atPath: root.appendingPathComponent("skills/\($0)/SKILL.md").path)
        }
        contents.commands = markdownNames(root.appendingPathComponent("commands"))
        contents.agents = markdownNames(root.appendingPathComponent("agents"))
        let manifest = jsonObject(root.appendingPathComponent(".claude-plugin/plugin.json"))
        if let hooks = (jsonObject(root.appendingPathComponent("hooks/hooks.json"))?["hooks"] as? [String: Any]) ?? (manifest?["hooks"] as? [String: Any]) {
            contents.hooks = hooks.keys.sorted()
        }
        contents.mcpServers = servers(manifest?["mcpServers"], root: root, defaultFile: ".mcp.json", key: "mcpServers")
        contents.lspServers = servers(manifest?["lspServers"], root: root, defaultFile: ".lsp.json", key: "lspServers")
        return contents
    }

    /// The plugin's own description, for an installed plugin no catalog lists.
    static func manifestDescription(at installPath: String) -> String? {
        jsonObject(URL(fileURLWithPath: installPath).appendingPathComponent(".claude-plugin/plugin.json"))?["description"] as? String
    }

    /// Server names from a manifest value (a map of servers, or a path to a file of them), else the default file.
    private static func servers(_ value: Any?, root: URL, defaultFile: String, key: String) -> [String] {
        if let map = value as? [String: Any] { return names(inServers: map, key: key) }
        if let path = value as? String, let object = jsonObject(root.appendingPathComponent(PluginDirectory.trimmedPath(path))) {
            return names(inServers: object, key: key)
        }
        return jsonObject(root.appendingPathComponent(defaultFile)).map { names(inServers: $0, key: key) } ?? []
    }

    /// A servers file is either {"mcpServers": {...}} or the map itself.
    private static func names(inServers object: [String: Any], key: String) -> [String] {
        ((object[key] as? [String: Any]) ?? object).keys.sorted()
    }

    private static func jsonObject(_ file: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    private static func subfolders(_ folder: URL) -> [String] {
        let items = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        return items.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .map(\.lastPathComponent).filter { !$0.hasPrefix(".") }.sorted()
    }

    /// Markdown files, nested folders included: "commands/git/commit.md" is "git:commit".
    private static func markdownNames(_ folder: URL) -> [String] {
        // Relative paths, so a symlinked folder (/var → /private/var) can't throw the prefix off.
        let paths = (try? FileManager.default.subpathsOfDirectory(atPath: folder.path)) ?? []
        return paths
            .filter { $0.hasSuffix(".md") && !$0.split(separator: "/").contains { $0.hasPrefix(".") } }
            .map { String($0.dropLast(3)).replacingOccurrences(of: "/", with: ":") }
            .sorted()
    }
}

nonisolated struct RawInstalled: Decodable, Sendable {
    struct Entry: Decodable, Sendable {
        var scope: String?
        var projectPath: String?
        var installPath: String?
        var version: String?
        var installedAt: String?
        var directoryRepositoryKey: String?
    }

    var plugins: [String: [Lenient<Entry>]]?
}

// MARK: - Merging installs into the catalog

nonisolated enum PluginMerge {
    /// The catalog's listings with what's installed folded in: an installed plugin's own folder says what
    /// it contains, and an install the catalog doesn't list (another marketplace, or a listing the
    /// directory dropped) gets a listing of its own so it can be managed.
    static func listings(_ catalog: [PluginListing], installed: [InstalledPlugin]) -> [PluginListing] {
        var listings = catalog
        let index = lookup(listings)
        var extra: [String: PluginListing] = [:]
        for record in installed {
            if let position = match(record, index: index, listings: listings) {
                if listings[position].contents == nil, let path = record.installPath, let contents = PluginInstalls.contents(at: path) {
                    listings[position].contents = contents
                }
                continue
            }
            guard extra[record.pluginID] == nil else { continue }
            let summary = record.installPath.flatMap(PluginInstalls.manifestDescription(at:)) ?? ""
            extra[record.pluginID] = PluginListing(
                id: record.pluginID,
                name: record.name,
                title: record.name,
                summary: summary,
                version: record.version,
                marketplace: record.marketplace,
                contents: record.installPath.flatMap(PluginInstalls.contents(at:)),
                rank: Int.max - 1,
                repositoryKey: record.repositoryKey
            )
        }
        return listings + extra.values.sorted { $0.id < $1.id }
    }

    /// Listing positions by every id they install under.
    static func lookup(_ listings: [PluginListing]) -> [String: Int] {
        var index: [String: Int] = [:]
        for (position, listing) in listings.enumerated() {
            for id in [listing.id] + listing.aliases where index[id] == nil { index[id] = position }
        }
        return index
    }

    /// The listing an install belongs to: by id, or for a directory install whose listing was renamed,
    /// by its source.
    static func match(_ record: InstalledPlugin, index: [String: Int], listings: [PluginListing]) -> Int? {
        if let position = index[record.pluginID] { return position }
        guard record.marketplace == PluginDirectory.marketplace, let key = record.repositoryKey else { return nil }
        return listings.firstIndex { $0.repositoryKey == key && $0.marketplace == PluginDirectory.marketplace }
    }

    /// Install records by the listing id they belong to.
    static func installsByListing(_ listings: [PluginListing], installed: [InstalledPlugin]) -> [String: [InstalledPlugin]] {
        let index = lookup(listings)
        var result: [String: [InstalledPlugin]] = [:]
        for record in installed {
            let id = match(record, index: index, listings: listings).map { listings[$0].id } ?? record.pluginID
            result[id, default: []].append(record)
        }
        return result
    }
}
