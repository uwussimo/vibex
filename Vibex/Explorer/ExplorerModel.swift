import Foundation
import Observation

/// A file or folder in the project tree.
nonisolated struct FileNode: Identifiable, Hashable, Sendable {
    var url: URL
    var name: String
    var isDirectory: Bool
    var id: URL { url }
}

/// The Explorer sidebar: the project's files as a tree, opened folder by folder and kept current with
/// FSEvents, so files Claude creates or deletes show up without a refresh.
@Observable
final class ExplorerModel {
    let root: URL
    private(set) var expanded: Set<URL> = []
    /// Loaded folders' children, folders first.
    private(set) var children: [URL: [FileNode]] = [:]
    /// Paths git ignores, relative to the root ("node_modules/", "build/"), shown dimmed.
    private(set) var ignored: Set<String> = []
    /// The file open in the editor, highlighted in the tree.
    var selection: URL?
    /// Every tracked or unignored file, relative to the root, for quick open in the palette.
    private(set) var fileIndex: [String] = []
    /// What git says changed, mapped onto the tree.
    private(set) var decorations = GitDecorations()
    /// Shows only changed files and the folders above them.
    var showsChangesOnly = false
    /// Folders closed while showing only changes; every other one stays open.
    private(set) var collapsedChanges: Set<URL> = []
    /// Set while Source Control watches this same checkout and hands over its status, so one
    /// `git status` per change serves both sidebars. Otherwise the Explorer asks git itself.
    private(set) var receivesStatus = false
    private var watcher: FileWatcher?
    private var pendingStatus: StatusSnapshot?
    private var decorating: Task<Void, Never>?
    private var ownRepository: GitRepository?
    private var statusTask: Task<Void, Never>?
    private var statusQueued = false
    private var reloadTask: Task<Void, Never>?
    private var reloadQueued = false
    private var ignoredTask: Task<Void, Never>?
    private var ignoredQueued = false

    private struct StatusSnapshot {
        var status: GitStatus
        var repositoryRoot: URL?
    }

    /// Never worth showing.
    nonisolated static let hidden: Set<String> = [".git", ".DS_Store"]

    init(root: URL) {
        self.root = root.standardizedFileURL
    }

    func start() {
        guard watcher == nil else { return }
        if children.isEmpty {
            load(root)
            refreshIgnored()
            refreshOwnStatus()
        } else {
            // Back after a pause: catch up with what changed while nobody watched.
            reloadLoaded()
        }
        watcher = FileWatcher(path: root.path, latency: 0.4) { [weak self] in self?.reloadLoaded() }
    }

    func stop() {
        watcher?.stop()
        watcher = nil
    }

    /// The rows the sidebar shows: every node under an expanded folder, depth first; or, while
    /// showing only changes, the changed files under their folders.
    var rows: [(node: FileNode, depth: Int)] {
        if showsChangesOnly { return changedRows }
        var result: [(FileNode, Int)] = []
        func walk(_ folder: URL, _ depth: Int) {
            for node in children[folder] ?? [] {
                result.append((node, depth))
                if node.isDirectory, expanded.contains(node.url) { walk(node.url, depth + 1) }
            }
        }
        walk(root, 0)
        return result
    }

    func toggle(_ node: FileNode) {
        guard node.isDirectory else { return }
        if showsChangesOnly {
            if collapsedChanges.contains(node.url) { collapsedChanges.remove(node.url) } else { collapsedChanges.insert(node.url) }
            return
        }
        if expanded.contains(node.url) {
            expanded.remove(node.url)
        } else {
            expanded.insert(node.url)
            if children[node.url] == nil { load(node.url) }
        }
    }

    func collapseAll() {
        if showsChangesOnly {
            collapsedChanges = Set(decorations.folders.keys.map { root.appendingPathComponent($0).standardizedFileURL })
        } else {
            expanded = []
        }
    }

    /// Whether a folder row shows as open.
    func isExpanded(_ node: FileNode) -> Bool {
        showsChangesOnly ? !collapsedChanges.contains(node.url) : expanded.contains(node.url)
    }

    /// Opens every folder down to `url` and selects it, e.g. for a file opened from elsewhere.
    func reveal(_ url: URL) {
        let url = url.standardizedFileURL
        guard url.path.hasPrefix(root.path + "/") else { return }
        var folder = url.deletingLastPathComponent()
        var chain: [URL] = []
        while folder.path.count > root.path.count {
            chain.append(folder)
            folder = folder.deletingLastPathComponent()
        }
        for folder in chain.reversed() {
            expanded.insert(folder)
            collapsedChanges.remove(folder)
            if children[folder] == nil { load(folder) }
        }
        selection = url
    }

    // MARK: - Git decorations

    func decoration(for node: FileNode) -> FileDecoration? {
        decorations.file(relativePath(node.url))
    }

    /// The strongest change inside a folder, for the dot that finds changes in collapsed folders.
    func folderDecoration(for node: FileNode) -> FileDecoration? {
        node.isDirectory ? decorations.folder(relativePath(node.url)) : nil
    }

    /// Changed files and their folders, in tree order. Deleted files show here too, so their diff
    /// is a click away even though they're gone from disk.
    private var changedRows: [(node: FileNode, depth: Int)] {
        var result: [(FileNode, Int)] = []
        var opened: [Substring] = []
        var hiddenBelow: Int?
        for path in decorations.ordered {
            let parts = path.split(separator: "/")
            var shared = 0
            while shared < min(opened.count, parts.count - 1), opened[shared] == parts[shared] { shared += 1 }
            opened.removeSubrange(shared...)
            if let depth = hiddenBelow, depth >= shared { hiddenBelow = nil }
            for depth in shared..<parts.count {
                let isLeaf = depth == parts.count - 1
                let relative = parts[...depth].joined(separator: "/")
                let node = FileNode(
                    url: root.appendingPathComponent(relative).standardizedFileURL,
                    name: String(parts[depth]),
                    isDirectory: !isLeaf || decorations.directories.contains(relative)
                )
                if hiddenBelow == nil { result.append((node, depth)) }
                if !isLeaf {
                    opened.append(parts[depth])
                    if hiddenBelow == nil, collapsedChanges.contains(node.url) { hiddenBelow = depth }
                }
            }
        }
        return result
    }

    /// The changed file after (or before) the selection in tree order, wrapping at the ends; from no
    /// selection, the first (or last). Nil when nothing changed.
    func adjacentChange(_ offset: Int) -> URL? {
        let paths = decorations.ordered.filter { !decorations.directories.contains($0) }
        guard !paths.isEmpty else { return nil }
        let step = offset > 0 ? 1 : -1
        let index: Int
        if let current = selection.map(relativePath) {
            if let exact = paths.firstIndex(of: current) {
                index = (exact + step + paths.count) % paths.count
            } else {
                // The selection isn't a change: go to the nearest change after (or before) it.
                let after = paths.firstIndex { GitDecorations.treeOrder(current, $0) } ?? paths.count
                index = step > 0 ? after % paths.count : (after - 1 + paths.count) % paths.count
            }
        } else {
            index = step > 0 ? 0 : paths.count - 1
        }
        return root.appendingPathComponent(paths[index]).standardizedFileURL
    }

    /// Source Control's status for this checkout, or nil when it shows another one (an agent's
    /// worktree) and the Explorer has to ask git itself.
    func receive(_ status: GitStatus?, repositoryRoot: URL?) {
        if let status {
            receivesStatus = true
            decorate(StatusSnapshot(status: status, repositoryRoot: repositoryRoot))
        } else {
            receivesStatus = false
            refreshOwnStatus()
        }
    }

    /// Maps statuses one at a time off the main actor; one that lands meanwhile replaces any waiting.
    private func decorate(_ snapshot: StatusSnapshot) {
        pendingStatus = snapshot
        guard decorating == nil else { return }
        let root = root
        decorating = Task {
            while let next = pendingStatus {
                pendingStatus = nil
                let made = await GitDecorations.make(status: next.status, repositoryRoot: next.repositoryRoot, root: root)
                if made != decorations { decorations = made }
            }
            decorating = nil
        }
    }

    /// One `git status` for the whole tree, never one per file, and one at a time: changes that land
    /// meanwhile get one more pass. Runs only while nobody shares their status.
    private func refreshOwnStatus() {
        guard !receivesStatus else { return }
        guard statusTask == nil else {
            statusQueued = true
            return
        }
        let root = root
        statusTask = Task {
            if ownRepository == nil { ownRepository = await GitRepository.find(containing: root) }
            let status = (try? await ownRepository?.status()) ?? GitStatus()
            if !receivesStatus { decorate(StatusSnapshot(status: status, repositoryRoot: ownRepository?.root)) }
            statusTask = nil
            if statusQueued {
                statusQueued = false
                refreshOwnStatus()
            }
        }
    }

    func isIgnored(_ node: FileNode) -> Bool {
        let path = relativePath(node.url) + (node.isDirectory ? "/" : "")
        return ignored.contains(path) || ignored.contains { $0.hasSuffix("/") && path.hasPrefix($0) }
    }

    func relativePath(_ url: URL) -> String {
        let path = url.standardizedFileURL.path
        return path.hasPrefix(root.path + "/") ? String(path.dropFirst(root.path.count + 1)) : path
    }

    private func load(_ folder: URL) {
        children[folder] = Self.list(folder)
    }

    /// Re-lists the folders already open; ones that vanished drop out of the tree. FSEvents fire
    /// this every fraction of a second during a build, so the listing runs off the main actor, one
    /// pass at a time, with changes that land meanwhile folded into one more pass.
    func reloadLoaded() {
        guard reloadTask == nil else {
            reloadQueued = true
            return
        }
        let folders = Array(children.keys)
        reloadTask = Task {
            apply(await Self.relist(folders))
            reloadTask = nil
            refreshIgnored()
            refreshOwnStatus()
            if reloadQueued {
                reloadQueued = false
                reloadLoaded()
            }
        }
    }

    /// Waits for a reload in flight; for tests.
    func settle() async {
        while let task = reloadTask { await task.value }
    }

    private func apply(_ listings: [(folder: URL, nodes: [FileNode]?)]) {
        for (folder, nodes) in listings {
            // Collapsed-and-dropped meanwhile: leave it gone.
            guard children[folder] != nil else { continue }
            if let nodes {
                if nodes != children[folder] { children[folder] = nodes }
            } else {
                children[folder] = nil
                expanded.remove(folder)
            }
        }
    }

    /// Each folder's listing, or nil for a folder that no longer exists.
    @concurrent static func relist(_ folders: [URL]) async -> [(folder: URL, nodes: [FileNode]?)] {
        folders.map { folder in
            (folder, FileManager.default.fileExists(atPath: folder.path) ? list(folder) : nil)
        }
    }

    nonisolated static func list(_ folder: URL) -> [FileNode] {
        let keys: [URLResourceKey] = [.isDirectoryKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys, options: [])) ?? []
        return urls.compactMap { url -> FileNode? in
            let name = url.lastPathComponent
            guard !hidden.contains(name) else { return nil }
            // Bundles like .xcodeproj and .app are folders you can open, like in VS Code.
            let isDirectory = (try? url.resourceValues(forKeys: Set(keys)).isDirectory) ?? false
            return FileNode(url: url.standardizedFileURL, name: name, isDirectory: isDirectory)
        }
        .sorted { a, b in
            if a.isDirectory != b.isDirectory { return a.isDirectory }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }

    func refreshFileIndex() {
        let root = root
        Task {
            fileIndex = await Self.projectFiles(root)
        }
    }

    @concurrent static func projectFiles(_ root: URL) async -> [String] {
        guard let data = try? Shell.run("/usr/bin/git", ["-C", root.path, "ls-files", "--cached", "--others", "--exclude-standard"]),
              let text = String(data: data, encoding: .utf8) else { return [] }
        return Array(text.split(separator: "\n").prefix(20_000).map(String.init))
    }

    /// One `git ls-files` at a time: a build's stream of file events used to start one per batch.
    private func refreshIgnored() {
        guard ignoredTask == nil else {
            ignoredQueued = true
            return
        }
        let root = root
        ignoredTask = Task {
            let paths = await Self.ignoredPaths(root)
            if paths != ignored { ignored = paths }
            ignoredTask = nil
            if ignoredQueued {
                ignoredQueued = false
                refreshIgnored()
            }
        }
    }

    /// `git ls-files` lists what .gitignore hides, collapsing ignored folders to one entry.
    @concurrent private static func ignoredPaths(_ root: URL) async -> Set<String> {
        guard let data = try? Shell.run("/usr/bin/git", ["-C", root.path, "ls-files", "--others", "--ignored", "--exclude-standard", "--directory"]),
              let text = String(data: data, encoding: .utf8) else { return [] }
        return Set(text.split(separator: "\n").map(String.init))
    }
}
