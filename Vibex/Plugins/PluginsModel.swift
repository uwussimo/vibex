import Foundation
import Observation
import os

/// The plugin browser: Claude's plugin directory and the user's marketplaces, read from Claude Code's
/// own caches, with what's installed here. Changes go through `claude plugin`, then the files are read
/// again, so what it shows is what Claude Code has.
@Observable
final class PluginsModel {
    enum Activity: Equatable {
        case installing, uninstalling, enabling, disabling
    }

    /// Nil until the caches have been read once.
    private(set) var catalog: PluginCatalog?
    /// Every listing, with installed-only plugins added.
    private(set) var listings: [PluginListing] = []
    /// Installs that apply to this project, by the listing they belong to.
    private(set) var installs: [String: [InstalledPlugin]] = [:]
    private(set) var isLoading = false

    var query = PluginQuery() {
        didSet { if query != oldValue { recompute() } }
    }
    /// Installed plugins that match, shown first.
    private(set) var installedResults: [PluginListing] = []
    /// The rest that match.
    private(set) var results: [PluginListing] = []
    var selectedID: String?

    private(set) var activity: [String: Activity] = [:]
    /// The last action that failed.
    var problem: String?
    /// The listing just installed, whose detail says when it loads.
    private(set) var justInstalled: String?
    private(set) var isRefreshing = false

    let folder: URL
    var projectName: String { folder.lastPathComponent }

    @ObservationIgnored private var searchIndex = PluginSearchIndex([])
    @ObservationIgnored private var byID: [String: Int] = [:]
    @ObservationIgnored private var installedRecords: [InstalledPlugin] = []
    @ObservationIgnored private var catalogStamp: [Date?] = []
    @ObservationIgnored private var installsStamp: [Date?] = []
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private let pluginsFolder: URL
    @ObservationIgnored private let claudeFolder: URL

    init(folder: URL, claudeFolder: URL = PluginInstalls.claudeFolder) {
        self.folder = folder
        self.claudeFolder = claudeFolder
        pluginsFolder = claudeFolder.appendingPathComponent("plugins", isDirectory: true)
    }

    // MARK: Reading

    /// Reads the caches and installs again if any of their files changed since the last read.
    func refresh() {
        loadTask?.cancel()
        loadTask = Task { await load(force: false) }
    }

    private func load(force: Bool) async {
        let catalogFiles = Self.catalogFiles(in: pluginsFolder)
        let installFiles = Self.installFiles(claudeFolder: claudeFolder, project: folder)
        let newCatalogStamp = await Self.stamps(catalogFiles)
        let newInstallsStamp = await Self.stamps(installFiles)
        let needsCatalog = force || catalog == nil || newCatalogStamp != catalogStamp
        guard needsCatalog || newInstallsStamp != installsStamp else { return }
        if catalog == nil { isLoading = true }
        let (pluginsFolder, claudeFolder, folder) = (pluginsFolder, claudeFolder, folder)
        let current = needsCatalog ? nil : catalog
        let read = await Self.read(pluginsFolder: pluginsFolder, claudeFolder: claudeFolder, project: folder, catalog: current)
        guard !Task.isCancelled else { return }
        catalogStamp = newCatalogStamp
        installsStamp = newInstallsStamp
        if read.catalog != catalog { catalog = read.catalog }
        installedRecords = read.installed
        listings = read.listings
        searchIndex = read.index
        byID = PluginMerge.lookup(read.listings)
        installs = PluginMerge.installsByListing(read.listings, installed: read.installed)
        isLoading = false
        recompute()
    }

    private struct Read: Sendable {
        var catalog: PluginCatalog
        var installed: [InstalledPlugin]
        var listings: [PluginListing]
        var index: PluginSearchIndex
    }

    @concurrent private static func read(pluginsFolder: URL, claudeFolder: URL, project: URL, catalog: PluginCatalog?) async -> Read {
        let catalog = catalog ?? PluginDirectory.read(pluginsFolder: pluginsFolder)
        let installed = PluginInstalls.read(claudeFolder: claudeFolder, project: project)
        let listings = PluginMerge.listings(catalog.listings, installed: installed)
        return Read(catalog: catalog, installed: installed, listings: listings, index: PluginSearchIndex(listings))
    }

    private static func catalogFiles(in plugins: URL) -> [URL] {
        ["plugin-directory-cache-v2.json", "plugin-catalog-cache.json", "known_marketplaces.json"].map { plugins.appendingPathComponent($0) }
    }

    private static func installFiles(claudeFolder: URL, project: URL) -> [URL] {
        [
            claudeFolder.appendingPathComponent("plugins/installed_plugins.json"),
            claudeFolder.appendingPathComponent("settings.json"),
            project.appendingPathComponent(".claude/settings.json"),
            project.appendingPathComponent(".claude/settings.local.json"),
        ]
    }

    @concurrent private static func stamps(_ files: [URL]) async -> [Date?] {
        files.map { (try? FileManager.default.attributesOfItem(atPath: $0.path))?[.modificationDate] as? Date }
    }

    private func recompute() {
        let all = PluginBrowse.results(listings, index: searchIndex, query: query)
        let installedNow = all.filter { installs[$0.id] != nil }
        let rest = all.filter { installs[$0.id] == nil }
        if installedNow != installedResults { installedResults = installedNow }
        if rest != results { results = rest }
    }

    // MARK: Looking things up

    func listing(_ id: String?) -> PluginListing? {
        guard let id, let position = byID[id] else { return nil }
        return listings[position]
    }

    var selected: PluginListing? { listing(selectedID) }

    func records(for listing: PluginListing) -> [InstalledPlugin] { installs[listing.id] ?? [] }

    func isInstalled(_ listing: PluginListing) -> Bool { installs[listing.id] != nil }

    /// Loaded in this project by at least one install.
    func isEnabled(_ listing: PluginListing) -> Bool { records(for: listing).contains(where: \.isEnabled) }

    var totalCount: Int { installedResults.count + results.count }

    /// Plugins that ship MCP servers and match `text`, for the MCP marketplace.
    func pluginsWithMCPServers(matching text: String, limit: Int = 4) -> [PluginListing] {
        var query = PluginQuery(text: text, filters: [.mcpServers, .claudeCode])
        query.sort = .popular
        return Array(PluginBrowse.results(listings, index: searchIndex, query: query).prefix(limit))
    }

    /// The order the list shows, for moving the selection with the arrow keys.
    var visibleIDs: [String] { (installedResults + results).map(\.id) }

    func moveSelection(by offset: Int) {
        let ids = visibleIDs
        guard !ids.isEmpty else { return }
        guard let current = selectedID, let index = ids.firstIndex(of: current) else {
            selectedID = offset > 0 ? ids.first : ids.last
            return
        }
        selectedID = ids[min(max(index + offset, 0), ids.count - 1)]
    }

    func toggle(_ filter: PluginFilter) {
        if query.filters.contains(filter) {
            query.filters.remove(filter)
        } else {
            query.filters.insert(filter)
            // "By Anthropic" already means reviewed.
            if filter == .anthropic { query.filters.remove(.reviewed) }
            if filter == .reviewed { query.filters.remove(.anthropic) }
        }
    }

    // MARK: Changing

    func install(_ listing: PluginListing, scope: InstalledPlugin.Scope) {
        guard activity[listing.id] == nil, listing.worksInClaudeCode else { return }
        perform(.installing, on: listing, arguments: PluginsCLI.installArguments(listing.id, scope: scope), timeout: .seconds(300)) { [weak self] in
            Log.mcp.info("installed plugin \(listing.id, privacy: .public) (\(scope.rawValue, privacy: .public))")
            self?.justInstalled = listing.id
        } failure: { message in
            String(localized: "Couldn't install \(listing.title): \(message)")
        }
    }

    func uninstall(_ record: InstalledPlugin, of listing: PluginListing) {
        guard activity[listing.id] == nil else { return }
        let folder = record.projectPath.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? folder
        perform(.uninstalling, on: listing, arguments: PluginsCLI.uninstallArguments(record), in: folder, timeout: .seconds(120)) { [weak self] in
            Log.mcp.info("uninstalled plugin \(record.pluginID, privacy: .public) (\(record.scope.rawValue, privacy: .public))")
            if self?.justInstalled == listing.id { self?.justInstalled = nil }
        } failure: { message in
            String(localized: "Couldn't uninstall \(listing.title): \(message)")
        }
    }

    func setEnabled(_ enabled: Bool, _ record: InstalledPlugin, of listing: PluginListing) {
        guard activity[listing.id] == nil else { return }
        let folder = record.projectPath.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? folder
        perform(enabled ? .enabling : .disabling, on: listing, arguments: PluginsCLI.enableArguments(record, enabled: enabled), in: folder, timeout: .seconds(60)) {
            Log.mcp.info("\(enabled ? "enabled" : "disabled", privacy: .public) plugin \(record.pluginID, privacy: .public)")
        } failure: { message in
            enabled ? String(localized: "Couldn't turn on \(listing.title): \(message)") : String(localized: "Couldn't turn off \(listing.title): \(message)")
        }
    }

    private func perform(_ kind: Activity, on listing: PluginListing, arguments: [String], in folder: URL? = nil, timeout: Duration,
                         success: @escaping () -> Void, failure: @escaping (String) -> String) {
        activity[listing.id] = kind
        problem = nil
        let folder = folder ?? self.folder
        Task {
            do {
                _ = try await PluginsCLI.run(arguments, in: folder, timeout: timeout)
                success()
            } catch {
                problem = failure(error.localizedDescription)
            }
            await load(force: false)
            activity[listing.id] = nil
        }
    }

    func dismissInstalledNotice() { justInstalled = nil }

    /// Asks Claude Code to download the directory and catalog again, then reads them.
    func refreshDirectory() {
        guard !isRefreshing else { return }
        isRefreshing = true
        problem = nil
        let folder = folder
        Task {
            do {
                _ = try await PluginsCLI.run(PluginsCLI.refreshArguments, in: folder, timeout: .seconds(120))
            } catch {
                problem = String(localized: "Couldn't refresh the plugin directory: \(error.localizedDescription)")
            }
            await load(force: true)
            isRefreshing = false
        }
    }
}
