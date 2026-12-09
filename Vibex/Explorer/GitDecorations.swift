import Foundation

/// How the Explorer marks a changed file, like VS Code's git decorations. Cases are ordered by
/// precedence: a path changed two ways (staged and unstaged) shows the stronger one.
nonisolated enum FileDecoration: Int, Comparable, Sendable, CaseIterable {
    case modified, renamed, untracked, added, deleted, conflicted

    init(_ kind: GitChange.Kind) {
        switch kind {
        case .modified, .typeChanged: self = .modified
        case .added, .copied: self = .added
        case .deleted: self = .deleted
        case .renamed: self = .renamed
        case .untracked: self = .untracked
        case .conflicted: self = .conflicted
        }
    }

    static func < (a: FileDecoration, b: FileDecoration) -> Bool { a.rawValue < b.rawValue }

    /// The badge at the row's trailing edge, the same letters VS Code uses.
    var letter: String {
        switch self {
        case .modified: "M"
        case .renamed: "R"
        case .untracked: "U"
        case .added: "A"
        case .deleted: "D"
        case .conflicted: "C"
        }
    }

    var label: String {
        switch self {
        case .modified: String(localized: "Modified")
        case .renamed: String(localized: "Renamed")
        case .untracked: String(localized: "Untracked")
        case .added: String(localized: "Added")
        case .deleted: String(localized: "Deleted")
        case .conflicted: String(localized: "Conflict")
        }
    }
}

/// One `git status` mapped onto the Explorer's tree: each changed path, relative to the Explorer's
/// root, and every folder above one, so a change is findable inside a collapsed folder.
nonisolated struct GitDecorations: Equatable, Sendable {
    /// Changed paths, with the strongest change for each.
    private(set) var files: [String: FileDecoration] = [:]
    /// Folders containing changes, with the strongest change anywhere inside.
    private(set) var folders: [String: FileDecoration] = [:]
    /// Changed paths that are folders themselves: nested repositories and submodules.
    private(set) var directories: Set<String> = []
    /// `files`' keys in the order the tree shows them.
    private(set) var ordered: [String] = []

    var isEmpty: Bool { files.isEmpty }
    var count: Int { files.count }

    init() {}

    /// `repositoryRoot` is where `git status` paths start; the Explorer's `root` may be it or a folder
    /// inside it. Changes outside `root` are dropped. `isDirectory` answers for changed paths, relative
    /// to `root`, that exist on disk.
    init(status: GitStatus, repositoryRoot: URL?, root: URL, isDirectory: (String) -> Bool = { _ in false }) {
        guard let repositoryRoot, let prefix = Self.prefix(of: root, in: repositoryRoot) else { return }
        for change in status.conflicted + status.staged + status.unstaged {
            var path = change.path
            // Git marks an untracked nested repository with a trailing slash.
            let markedDirectory = path.hasSuffix("/")
            if markedDirectory { path.removeLast() }
            guard path.hasPrefix(prefix), path.count > prefix.count else { continue }
            path.removeFirst(prefix.count)
            let decoration = FileDecoration(change.kind)
            if let existing = files[path], existing >= decoration { continue }
            files[path] = decoration
            if markedDirectory || (decoration != .deleted && isDirectory(path)) { directories.insert(path) }
            var folder = Substring(path)
            while let slash = folder.lastIndex(of: "/") {
                folder = folder[..<slash]
                let key = String(folder)
                // Every folder above this one already carries at least as much.
                if let existing = folders[key], existing >= decoration { break }
                folders[key] = decoration
            }
        }
        ordered = files.keys.sorted(by: Self.treeOrder)
    }

    /// Builds the decorations off the main actor, checking which changed paths are folders on disk.
    @concurrent static func make(status: GitStatus, repositoryRoot: URL?, root: URL) async -> GitDecorations {
        GitDecorations(status: status, repositoryRoot: repositoryRoot, root: root) { path in
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: root.appendingPathComponent(path).path, isDirectory: &isDirectory) && isDirectory.boolValue
        }
    }

    func file(_ path: String) -> FileDecoration? { files[path] }
    func folder(_ path: String) -> FileDecoration? { folders[path] }

    /// The path from the repository's top to `root`, with a trailing slash, or "" when they match;
    /// nil when `root` isn't inside the repository. Symlinks are resolved, since git reports real paths
    /// (/private/var for /var).
    static func prefix(of root: URL, in repositoryRoot: URL) -> String? {
        let repository = repositoryRoot.resolvingSymlinksInPath().standardizedFileURL.path
        let folder = root.resolvingSymlinksInPath().standardizedFileURL.path
        if folder == repository { return "" }
        let base = repository.hasSuffix("/") ? repository : repository + "/"
        guard folder.hasPrefix(base) else { return nil }
        return String(folder.dropFirst(base.count)) + "/"
    }

    /// The tree's order for two relative paths: at the first level they differ, folders come before
    /// files, then names compare the way Finder sorts them.
    static func treeOrder(_ a: String, _ b: String) -> Bool {
        let left = a.split(separator: "/"), right = b.split(separator: "/")
        for index in 0..<min(left.count, right.count) where left[index] != right[index] {
            let leftIsFolder = index < left.count - 1, rightIsFolder = index < right.count - 1
            if leftIsFolder != rightIsFolder { return leftIsFolder }
            return String(left[index]).localizedStandardCompare(String(right[index])) == .orderedAscending
        }
        return left.count < right.count
    }
}
