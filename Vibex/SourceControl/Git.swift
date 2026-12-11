import Foundation

/// One changed path as `git status` reports it.
nonisolated struct GitChange: Hashable, Sendable, Identifiable {
    enum Kind: Sendable {
        case modified, added, deleted, renamed, copied, typeChanged, untracked, conflicted

        var letter: String {
            switch self {
            case .modified: "M"
            case .added: "A"
            case .deleted: "D"
            case .renamed: "R"
            case .copied: "C"
            case .typeChanged: "T"
            case .untracked: "U"
            case .conflicted: "!"
            }
        }

        var label: String {
            switch self {
            case .modified: String(localized: "Modified")
            case .added: String(localized: "Added")
            case .deleted: String(localized: "Deleted")
            case .renamed: "Renamed"
            case .copied: String(localized: "Copied")
            case .typeChanged: String(localized: "Type changed")
            case .untracked: String(localized: "Untracked")
            case .conflicted: String(localized: "Conflict")
            }
        }
    }

    enum Area: Sendable { case staged, unstaged, conflicted }

    let path: String
    /// The old path of a rename or copy.
    let originalPath: String?
    let kind: Kind
    let area: Area

    var id: String { "\(area)|\(path)" }
    var fileName: String { (path as NSString).lastPathComponent }
    var directory: String {
        let directory = (path as NSString).deletingLastPathComponent
        return directory.isEmpty ? "" : directory
    }
}

/// What `git status --porcelain=v1 --branch -z` says about a repository.
nonisolated struct GitStatus: Equatable, Sendable {
    var branch: String?
    var upstream: String?
    var ahead = 0
    var behind = 0
    var staged: [GitChange] = []
    var unstaged: [GitChange] = []
    var conflicted: [GitChange] = []
    /// The branch has no commits yet.
    var isUnborn = false
    /// HEAD's short hash while detached (read from the git directory, not from status).
    var detachedHead: String?
    /// A rebase, merge, cherry-pick or revert waiting to be continued or aborted.
    var operation: GitOperation?

    var changeCount: Int { Set((staged + unstaged + conflicted).map(\.path)).count }
    var isClean: Bool { staged.isEmpty && unstaged.isEmpty && conflicted.isEmpty }

    /// Parses NUL-separated porcelain v1 output. Renames carry their original path as the next field.
    static func parse(_ output: String) -> GitStatus {
        var status = GitStatus()
        var fields = output.split(separator: "\0", omittingEmptySubsequences: true).map(String.init)[...]
        while let field = fields.popFirst() {
            if field.hasPrefix("## ") {
                status.parseBranch(String(field.dropFirst(3)))
                continue
            }
            guard field.count > 3 else { continue }
            let x = field[field.startIndex]
            let y = field[field.index(after: field.startIndex)]
            let path = String(field.dropFirst(3))
            let original = (x == "R" || x == "C" || y == "R" || y == "C") ? fields.popFirst() : nil

            if x == "?" && y == "?" {
                status.unstaged.append(GitChange(path: path, originalPath: nil, kind: .untracked, area: .unstaged))
                continue
            }
            if x == "!" { continue }
            if isConflict(x, y) {
                status.conflicted.append(GitChange(path: path, originalPath: nil, kind: .conflicted, area: .conflicted))
                continue
            }
            if x != " ", let kind = kind(for: x) {
                status.staged.append(GitChange(path: path, originalPath: original, kind: kind, area: .staged))
            }
            if y != " ", let kind = kind(for: y) {
                status.unstaged.append(GitChange(path: path, originalPath: original, kind: kind, area: .unstaged))
            }
        }
        return status
    }

    /// `main...origin/main [ahead 1, behind 2]`, `HEAD (no branch)` or `No commits yet on main`.
    private mutating func parseBranch(_ line: String) {
        var head = line
        if let bracket = head.range(of: " [") {
            let counts = head[bracket.upperBound...].dropLast()
            for part in counts.split(separator: ",") {
                let words = part.trimmingCharacters(in: .whitespaces).split(separator: " ")
                guard words.count == 2, let number = Int(words[1]) else { continue }
                if words[0] == "ahead" { ahead = number }
                if words[0] == "behind" { behind = number }
            }
            head = String(head[..<bracket.lowerBound])
        }
        for prefix in ["No commits yet on ", "Initial commit on "] where head.hasPrefix(prefix) {
            head = String(head.dropFirst(prefix.count))
            isUnborn = true
        }
        if let dots = head.range(of: "...") {
            branch = String(head[..<dots.lowerBound])
            upstream = String(head[dots.upperBound...])
        } else {
            branch = head == "HEAD (no branch)" ? nil : head
        }
    }

    private static func isConflict(_ x: Character, _ y: Character) -> Bool {
        x == "U" || y == "U" || (x == "A" && y == "A") || (x == "D" && y == "D")
    }

    private static func kind(for code: Character) -> GitChange.Kind? {
        switch code {
        case "M": .modified
        case "A": .added
        case "D": .deleted
        case "R": .renamed
        case "C": .copied
        case "T": .typeChanged
        default: nil
        }
    }
}

nonisolated enum GitError: Error, LocalizedError {
    case notInstalled
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .notInstalled: String(localized: "Git is not installed. Install Xcode or its Command Line Tools.")
        case let .failed(message): message
        }
    }
}

/// Something git started and left half done, read from the files it keeps in the git directory.
nonisolated struct GitOperation: Equatable, Sendable {
    enum Kind: Sendable { case rebase, merge, cherryPick, revert, applyMailbox }

    var kind: Kind
    /// The branch being rebased, or the branch being merged in, when git recorded it.
    var branch: String?
    /// The short hash a rebase replays onto.
    var onto: String?

    /// The words for `git <verb> --continue` and `--abort`.
    var verb: String {
        switch kind {
        case .rebase: "rebase"
        case .merge: "merge"
        case .cherryPick: "cherry-pick"
        case .revert: "revert"
        case .applyMailbox: "am"
        }
    }

    var title: String {
        switch kind {
        case .rebase:
            if let branch, let onto { return String(localized: "Rebasing \(branch) onto \(onto)") }
            if let branch { return String(localized: "Rebasing \(branch)") }
            return String(localized: "Rebase in progress")
        case .merge:
            if let branch { return String(localized: "Merging \(branch)") }
            return String(localized: "Merge in progress")
        case .cherryPick: return String(localized: "Cherry-pick in progress")
        case .revert: return String(localized: "Revert in progress")
        case .applyMailbox: return String(localized: "Applying patches")
        }
    }

    /// What the git directory says is in progress. Only file checks, so it's free on every refresh.
    static func read(gitDirectory: URL) -> GitOperation? {
        let fileManager = FileManager.default
        func exists(_ name: String) -> Bool { fileManager.fileExists(atPath: gitDirectory.appendingPathComponent(name).path) }
        func text(_ name: String) -> String? {
            (try? String(contentsOf: gitDirectory.appendingPathComponent(name), encoding: .utf8))?
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        func branch(_ headName: String?) -> String? {
            guard let headName, !headName.isEmpty, headName != "detached HEAD" else { return nil }
            return headName.hasPrefix("refs/heads/") ? String(headName.dropFirst("refs/heads/".count)) : headName
        }
        for folder in ["rebase-merge", "rebase-apply"] where exists(folder) {
            if folder == "rebase-apply", exists("rebase-apply/applying") { return GitOperation(kind: .applyMailbox) }
            return GitOperation(
                kind: .rebase,
                branch: branch(text("\(folder)/head-name")),
                onto: text("\(folder)/onto").map { String($0.prefix(7)) }
            )
        }
        if exists("MERGE_HEAD") { return GitOperation(kind: .merge, branch: text("MERGE_MSG").flatMap { mergedBranch(fromMessage: $0) }) }
        if exists("CHERRY_PICK_HEAD") { return GitOperation(kind: .cherryPick) }
        if exists("REVERT_HEAD") { return GitOperation(kind: .revert) }
        return nil
    }

    /// "Merge branch 'feature' into main" → feature; "Merge remote-tracking branch 'origin/x'" → origin/x.
    static func mergedBranch(fromMessage message: String) -> String? {
        guard let first = message.split(separator: "\n").first, first.hasPrefix("Merge "),
              let open = first.firstIndex(of: "'") else { return nil }
        let rest = first[first.index(after: open)...]
        guard let close = rest.firstIndex(of: "'") else { return nil }
        return String(rest[..<close])
    }
}

/// One branch from `git for-each-ref`.
nonisolated struct GitBranch: Equatable, Sendable, Identifiable {
    /// `main`, or `origin/main` for a remote branch.
    var name: String
    var isRemote: Bool
    var isCurrent: Bool
    var date: Date?
    var upstream: String?

    var id: String { (isRemote ? "remote/" : "local/") + name }

    /// The local name a remote branch would get: `origin/feature/x` → `feature/x`.
    var localName: String {
        guard isRemote, let slash = name.firstIndex(of: "/") else { return name }
        return String(name[name.index(after: slash)...])
    }

    static let format = "%(refname)%00%(refname:short)%00%(committerdate:unix)%00%(upstream:short)%00%(HEAD)"

    /// Lines of `for-each-ref --format=<format>`, newest first as git sorted them. Skips `origin/HEAD`.
    static func parse(_ output: String) -> [GitBranch] {
        output.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: "\0", omittingEmptySubsequences: false).map(String.init)
            guard fields.count >= 5 else { return nil }
            let isRemote = fields[0].hasPrefix("refs/remotes/")
            guard fields[0].hasPrefix("refs/heads/") || isRemote, !(isRemote && fields[0].hasSuffix("/HEAD")) else { return nil }
            return GitBranch(
                name: fields[1],
                isRemote: isRemote,
                isCurrent: fields[4] == "*",
                date: TimeInterval(fields[2]).map(Date.init(timeIntervalSince1970:)),
                upstream: fields[3].isEmpty ? nil : fields[3]
            )
        }
    }

    /// What someone typed, made into a name git accepts: spaces become dashes, the rest is git's call.
    static func sanitize(_ typed: String) -> String {
        typed.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: "-")
    }
}

/// One checkout from `git worktree list --porcelain`.
nonisolated struct GitWorktree: Equatable, Sendable {
    var path: URL
    var head: String
    /// Short branch name, nil when detached.
    var branch: String?

    static func parse(_ output: String) -> [GitWorktree] {
        output.components(separatedBy: "\n\n").compactMap { block in
            var path: String?, head = "", branch: String?
            for line in block.split(separator: "\n") {
                if line.hasPrefix("worktree ") { path = String(line.dropFirst(9)) }
                if line.hasPrefix("HEAD ") { head = String(line.dropFirst(5)) }
                if line.hasPrefix("branch ") { branch = String(line.dropFirst(7)).replacingOccurrences(of: "refs/heads/", with: "") }
            }
            return path.map { GitWorktree(path: URL(fileURLWithPath: $0), head: head, branch: branch) }
        }
    }
}

/// `git diff --shortstat` plus what that leaves out.
nonisolated struct GitChangeStats: Equatable, Sendable {
    var files = 0
    var insertions = 0
    var deletions = 0
    var commits = 0
    var uncommitted = false

    var isEmpty: Bool { files == 0 && commits == 0 }

    /// " 3 files changed, 120 insertions(+), 14 deletions(-)"
    static func parse(shortstat: String) -> GitChangeStats {
        var stats = GitChangeStats()
        for part in shortstat.split(separator: ",") {
            let words = part.split(separator: " ")
            guard let number = words.first.flatMap({ Int($0) }) else { continue }
            if part.contains("file") { stats.files = number }
            if part.contains("insertion") { stats.insertions = number }
            if part.contains("deletion") { stats.deletions = number }
        }
        return stats
    }
}

/// What a discard threw away, so it can be put back.
nonisolated struct DiscardBackup: Sendable {
    enum Entry: Sendable {
        /// A tracked file's contents before the discard, saved as a blob.
        case saved(path: String, blob: String, permissions: Int?)
        /// A tracked file that was already deleted; the discard brought it back.
        case missing(path: String)
        /// An untracked file, now in the Trash.
        case trashed(path: String, location: URL)
    }

    var entries: [Entry] = []
}

/// A git failure in words people can act on, with the one action that usually fixes it.
nonisolated struct GitProblem: Equatable, Sendable {
    enum Fix: Sendable { case pull, publish }

    var message: String
    /// git's own output, when `message` rephrases it.
    var detail: String?
    var fix: Fix?

    static func explain(_ error: Error) -> GitProblem {
        let raw = error.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = raw.lowercased()
        func problem(_ message: String, _ fix: Fix? = nil) -> GitProblem {
            GitProblem(message: message, detail: raw, fix: fix)
        }
        if text.contains("has no upstream branch") {
            return problem(String(localized: "This branch isn't on the remote yet."), .publish)
        }
        if text.contains("[rejected]") || text.contains("fetch first") || text.contains("non-fast-forward") {
            return problem(String(localized: "The remote has commits you don't have yet. Pull, then push again."), .pull)
        }
        if text.contains("not possible to fast-forward") || text.contains("divergent branches") || text.contains("diverging branches") {
            return problem(String(localized: "Your branch and the remote have both moved on. Merge or rebase in the terminal."))
        }
        if text.contains("would be overwritten by checkout") || text.contains("would be overwritten by switch") {
            return problem(String(localized: "Switching would overwrite files you've changed. Commit or stash them first."))
        }
        if text.contains("already exists") && text.contains("branch") {
            return problem(String(localized: "A branch with that name already exists."))
        }
        if text.contains("is not a valid branch name") {
            return problem(String(localized: "Git doesn't allow that branch name."))
        }
        if text.contains("you must edit all merge conflicts") || text.contains("unmerged paths") || text.contains("fix conflicts") || text.contains("resolve all conflicts") {
            return problem(String(localized: "Some files still have conflicts. Resolve them and stage them, then continue."))
        }
        if text.contains("would be overwritten by merge") {
            return problem(String(localized: "Pulling would overwrite files you've changed. Commit or discard them first."))
        }
        if text.contains("could not read username") || text.contains("authentication failed")
            || text.contains("permission denied (publickey)") || text.contains("terminal prompts disabled") {
            return problem(String(localized: "Git couldn't sign in to the remote. Run git push once in the terminal to save your credentials."))
        }
        if text.contains("please tell me who you are") || text.contains("unable to auto-detect email") {
            return problem(String(localized: "Git doesn't know your name yet. Set user.name and user.email with git config --global."))
        }
        if text.contains("could not resolve host") || text.contains("could not connect") || text.contains("network is unreachable") {
            return problem(String(localized: "Can't reach the remote. Check your connection and try again."))
        }
        if text.contains("index.lock") {
            return problem(String(localized: "Another git command is running in this repository. Try again when it finishes."))
        }
        // Anything else: git's first real line, without its "fatal:" or "error:" prefix.
        let lines = raw.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        var message = lines.first { !$0.isEmpty && !$0.hasPrefix("hint:") } ?? raw
        for prefix in ["fatal: ", "error: "] where message.hasPrefix(prefix) {
            message = String(message.dropFirst(prefix.count))
        }
        message = message.prefix(1).uppercased() + message.dropFirst()
        return GitProblem(message: message, detail: message == raw ? nil : raw, fix: nil)
    }
}

/// The `git` command line for one working tree. Every call runs off the main actor.
nonisolated struct GitRepository: Sendable {
    let root: URL

    static let executable = "/usr/bin/git"
    /// Diffs larger than this are cut off; nobody reads a 40 MB diff in a sidebar.
    static let diffLimit = 2_000_000

    /// The top of the working tree containing `folder`, or nil when it is not in a repository.
    @concurrent static func find(containing folder: URL) async -> GitRepository? {
        guard let output = try? run(["rev-parse", "--show-toplevel"], in: folder).output else { return nil }
        let path = output.trimmingCharacters(in: .whitespacesAndNewlines)
        return path.isEmpty ? nil : GitRepository(root: URL(fileURLWithPath: path))
    }

    @concurrent static func initialize(at folder: URL) async throws {
        try run(["init"], in: folder).check()
    }

    @concurrent func status() async throws -> GitStatus {
        let result = try run(["status", "--porcelain=v1", "--branch", "-z", "--untracked-files=all"])
        try result.check()
        var status = GitStatus.parse(result.output)
        // The rest comes from files in the git directory: still one git process per refresh.
        if let gitDirectory = Self.gitDirectory(of: root) {
            status.operation = GitOperation.read(gitDirectory: gitDirectory)
            if status.branch == nil { status.detachedHead = Self.detachedHead(in: gitDirectory) }
        }
        return status
    }

    /// `.git`, or where a worktree's or submodule's `.git` file points.
    static func gitDirectory(of root: URL) -> URL? {
        let dotGit = root.appendingPathComponent(".git")
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: dotGit.path, isDirectory: &isDirectory) else { return nil }
        if isDirectory.boolValue { return dotGit }
        guard let text = try? String(contentsOf: dotGit, encoding: .utf8), text.hasPrefix("gitdir: ") else { return nil }
        let path = text.dropFirst("gitdir: ".count).trimmingCharacters(in: .whitespacesAndNewlines)
        return path.hasPrefix("/") ? URL(fileURLWithPath: path) : root.appendingPathComponent(path).standardizedFileURL
    }

    /// The short hash in `HEAD` when it names a commit rather than a branch.
    static func detachedHead(in gitDirectory: URL) -> String? {
        guard let head = try? String(contentsOf: gitDirectory.appendingPathComponent("HEAD"), encoding: .utf8) else { return nil }
        let value = head.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.hasPrefix("ref:"), value.count >= 7, value.allSatisfy(\.isHexDigit) else { return nil }
        return String(value.prefix(7))
    }

    // MARK: - Branches

    /// Local branches, then remote ones, each newest commit first.
    @concurrent func branches() async throws -> [GitBranch] {
        let output = try run(["for-each-ref", "--sort=-committerdate", "--format=\(GitBranch.format)", "refs/heads", "refs/remotes"]).checkedOutput()
        let all = GitBranch.parse(output)
        return all.filter { !$0.isRemote } + all.filter(\.isRemote)
    }

    /// Switches without `--force`: when local changes would be overwritten git refuses, and says which files.
    @concurrent func switchBranch(to branch: GitBranch) async throws {
        if branch.isRemote {
            let locals = (try? run(["for-each-ref", "--format=%(refname:short)", "refs/heads"]).checkedOutput()) ?? ""
            if locals.split(separator: "\n").contains(Substring(branch.localName)) {
                try run(["switch", "--no-guess", branch.localName]).check()
            } else {
                try run(["switch", "--track", branch.name]).check()
            }
        } else {
            try run(["switch", "--no-guess", branch.name]).check()
        }
    }

    /// A new branch from HEAD, switched to; uncommitted changes come along.
    @concurrent func createBranch(_ name: String) async throws {
        try run(["switch", "-c", name]).check()
    }

    @concurrent func continueOperation(_ operation: GitOperation) async throws {
        try run([operation.verb, "--continue"]).check()
    }

    @concurrent func abortOperation(_ operation: GitOperation) async throws {
        try run([operation.verb, "--abort"]).check()
    }

    // MARK: - Commit message context

    /// What Commit would commit, for writing its message: the staged diff, or with nothing staged
    /// every change including new files (Commit stages them all first).
    @concurrent func commitContext(stagedOnly: Bool, untracked: [String]) async throws -> CommitContext {
        let hasHead = (try? run(["rev-parse", "--verify", "--quiet", "HEAD"]).check()) != nil
        var base = ["diff", "--no-color", "--no-ext-diff", "-M"]
        if stagedOnly { base.append("--cached") } else if hasHead { base.append("HEAD") }
        let diff = try run(base, limit: Self.diffLimit)
        try diff.check()
        let stat = (try? run(base + ["--stat=120"]).checkedOutput()) ?? ""
        let subjects = hasHead ? ((try? run(["log", "-n", "15", "--format=%s"]).checkedOutput()) ?? "") : ""
        var newFiles: [CommitContext.NewFile] = []
        if !stagedOnly {
            for path in untracked.prefix(CommitMessagePrompt.maxNewFiles) {
                newFiles.append(CommitContext.NewFile.read(path: path, in: root))
            }
        }
        return CommitContext(
            diff: diff.output,
            stat: stat,
            subjects: subjects.split(separator: "\n").map(String.init),
            newFiles: newFiles,
            omittedNewFiles: stagedOnly ? 0 : max(0, untracked.count - CommitMessagePrompt.maxNewFiles)
        )
    }

    @concurrent func diff(for change: GitChange) async throws -> FileDiff {
        let result: Result
        switch change.kind {
        case .untracked:
            // Exit status 1 just means "there are differences".
            result = try run(["diff", "--no-index", "--no-color", "--no-ext-diff", "--", "/dev/null", change.path], limit: Self.diffLimit)
        default:
            var arguments = ["diff", "--no-color", "--no-ext-diff", "-M"]
            if change.area == .staged { arguments.append("--cached") }
            arguments.append("--")
            if let original = change.originalPath { arguments.append(original) }
            arguments.append(change.path)
            result = try run(arguments, limit: Self.diffLimit)
        }
        guard result.status == 0 || result.status == 1 else { throw GitError.failed(result.errors) }
        var diff = DiffParser.parse(result.output)
        diff.isTruncated = result.truncated
        return diff
    }

    @concurrent func stage(_ paths: [String]) async throws {
        try run(["add", "--all", "--"] + paths).check()
    }

    @concurrent func unstage(_ paths: [String]) async throws {
        // `restore --staged` fails before the first commit; `rm --cached` covers that case.
        let result = try run(["restore", "--staged", "--"] + paths)
        if result.status != 0 { try run(["rm", "--cached", "-r", "--quiet", "--"] + paths).check() }
    }

    /// Throws away working-tree changes, keeping enough to undo it: tracked files' current contents
    /// go into git's object store first, and untracked files move to the Trash instead of being deleted.
    @concurrent func discard(_ changes: [GitChange]) async throws -> DiscardBackup {
        let fileManager = FileManager.default
        var backup = DiscardBackup()
        let tracked = changes.filter { $0.kind != .untracked }.map(\.path)
        for path in tracked {
            let url = root.appendingPathComponent(path)
            if fileManager.fileExists(atPath: url.path) {
                let blob = try run(["hash-object", "-w", "--no-filters", "--", path]).checkedOutput()
                let permissions = (try? fileManager.attributesOfItem(atPath: url.path))?[.posixPermissions] as? Int
                backup.entries.append(.saved(path: path, blob: blob, permissions: permissions))
            } else {
                backup.entries.append(.missing(path: path))
            }
        }
        if !tracked.isEmpty { try run(["restore", "--worktree", "--"] + tracked).check() }
        for change in changes where change.kind == .untracked {
            var trashed: NSURL?
            try fileManager.trashItem(at: root.appendingPathComponent(change.path), resultingItemURL: &trashed)
            if let trashed { backup.entries.append(.trashed(path: change.path, location: trashed as URL)) }
        }
        return backup
    }

    /// Puts back what `discard` threw away. A file recreated since then is left alone.
    @concurrent func restore(_ backup: DiscardBackup) async throws {
        let fileManager = FileManager.default
        for entry in backup.entries {
            switch entry {
            case let .saved(path, blob, permissions):
                let url = root.appendingPathComponent(path)
                let contents = try run(["cat-file", "blob", blob])
                try contents.check()
                try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try contents.data.write(to: url, options: .atomic)
                if let permissions { try? fileManager.setAttributes([.posixPermissions: permissions], ofItemAtPath: url.path) }
            case let .missing(path):
                try? fileManager.removeItem(at: root.appendingPathComponent(path))
            case let .trashed(path, location):
                let url = root.appendingPathComponent(path)
                guard !fileManager.fileExists(atPath: url.path) else { continue }
                try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fileManager.moveItem(at: location, to: url)
            }
        }
    }

    /// Commits what is staged and returns the new commit's short hash.
    @concurrent func commit(message: String) async throws -> String {
        try run(["commit", "--quiet", "-m", message]).check()
        return (try? run(["rev-parse", "--short", "HEAD"]).checkedOutput()) ?? ""
    }

    @concurrent func push() async throws {
        try run(["push", "--quiet"]).check()
    }

    /// Pushes a branch that has no upstream yet and tracks it (origin when there is one). Returns the remote.
    @concurrent func publish() async throws -> String {
        let remotes = await remotes()
        guard let remote = remotes.contains("origin") ? "origin" : remotes.first else {
            throw GitError.failed(String(localized: "This repository has no remote to push to."))
        }
        try run(["push", "--quiet", "--set-upstream", remote, "HEAD"]).check()
        return remote
    }

    @concurrent func remotes() async -> [String] {
        guard let output = try? run(["remote"]).checkedOutput() else { return [] }
        return output.split(separator: "\n").map(String.init)
    }

    @concurrent func pull() async throws {
        try run(["pull", "--ff-only", "--quiet"]).check()
    }

    // MARK: - Worktrees (parallel agents)

    @concurrent func worktrees() async throws -> [GitWorktree] {
        GitWorktree.parse(try run(["worktree", "list", "--porcelain"]).checkedOutput())
    }

    /// A new checkout of `base` in `path`, on a new branch.
    @concurrent func addWorktree(path: URL, branch: String, base: String = "HEAD") async throws {
        try run(["worktree", "add", "-b", branch, path.path, base]).check()
    }

    @concurrent func removeWorktree(path: URL) async throws {
        try run(["worktree", "remove", "--force", path.path]).check()
    }

    /// Deletes a branch only if it is merged; returns whether it was deleted.
    @concurrent func deleteBranchIfMerged(_ branch: String) async -> Bool {
        (try? run(["branch", "-d", branch]).check()) != nil
    }

    @concurrent func merge(_ branch: String) async throws {
        try run(["merge", "--no-ff", "--no-edit", branch]).check()
    }

    @concurrent func currentBranch() async -> String? {
        try? run(["symbolic-ref", "--short", "HEAD"]).checkedOutput()
    }

    /// Commits everything in this checkout (agents finish with uncommitted work).
    @concurrent func commitAll(message: String) async throws {
        try run(["add", "--all"]).check()
        try run(["commit", "--quiet", "-m", message]).check()
    }

    /// What this checkout changed since it left `base`: committed and uncommitted, untracked files counted.
    @concurrent func changes(since base: String) async -> GitChangeStats {
        var stats = GitChangeStats()
        if let mergeBase = try? run(["merge-base", base, "HEAD"]).checkedOutput(),
           let line = try? run(["diff", "--shortstat", mergeBase]).checkedOutput() {
            stats = GitChangeStats.parse(shortstat: line)
            stats.commits = Int((try? run(["rev-list", "--count", "\(mergeBase)..HEAD"]).checkedOutput()) ?? "") ?? 0
        }
        // New files aren't in git's diff yet; count their lines as insertions (small text files only).
        let untracked = ((try? run(["ls-files", "--others", "--exclude-standard"]).checkedOutput()) ?? "").split(separator: "\n")
        stats.files += untracked.count
        for path in untracked.prefix(200) {
            let url = root.appendingPathComponent(String(path))
            guard let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, size < 1_000_000,
                  let data = try? Data(contentsOf: url), !data.contains(0) else { continue }
            stats.insertions += data.reduce(0) { $0 + ($1 == 0x0A ? 1 : 0) }
        }
        stats.uncommitted = !((try? run(["status", "--porcelain"]).checkedOutput()) ?? "").isEmpty
        return stats
    }

    // MARK: - Running git

    struct Result: Sendable {
        var data: Data
        var errors: String
        var status: Int32
        var truncated: Bool

        func check() throws {
            guard status == 0 else {
                let message = errors.trimmingCharacters(in: .whitespacesAndNewlines)
                throw GitError.failed(message.isEmpty ? "git exited with \(status)" : message)
            }
        }

        var output: String { String(decoding: data, as: UTF8.self) }

        /// The output without its trailing newline, after checking the command succeeded.
        func checkedOutput() throws -> String {
            try check()
            return output.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    @discardableResult
    private func run(_ arguments: [String], limit: Int? = nil) throws -> Result {
        try Self.run(arguments, in: root, limit: limit)
    }

    @discardableResult
    private static func run(_ arguments: [String], in directory: URL, limit: Int? = nil) throws -> Result {
        guard FileManager.default.isExecutableFile(atPath: executable) else { throw GitError.notInstalled }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = ["-c", "core.quotepath=off", "-c", "color.ui=false"] + arguments
        process.currentDirectoryURL = directory
        var environment = ProcessInfo.processInfo.environment
        environment["GIT_TERMINAL_PROMPT"] = "0"   // never hang waiting for a password
        environment["GIT_OPTIONAL_LOCKS"] = "0"    // status must not fight the user's own git commands
        environment["LC_ALL"] = "C"
        environment["GIT_EDITOR"] = "true"         // `--continue` keeps git's message instead of opening an editor
        environment["PATH"] = Toolchain.path(appending: environment["PATH"])
        process.environment = environment
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        process.standardInput = FileHandle.nullDevice
        let exit = try process.start()

        // Read stderr concurrently so a chatty command can't fill its pipe and deadlock.
        let errorData = ErrorBuffer()
        let errorReader = Thread { errorData.set(errors.fileHandleForReading.readDataToEndOfFile()) }
        // Waited on below: run at the caller's priority so the wait isn't a priority inversion.
        errorReader.qualityOfService = Thread.current.qualityOfService
        errorReader.start()

        var data = Data()
        var truncated = false
        let handle = output.fileHandleForReading
        while true {
            let chunk = handle.availableData
            if chunk.isEmpty { break }
            data.append(chunk)
            if let limit, data.count > limit {
                truncated = true
                process.terminate()
                break
            }
        }
        exit.wait()
        errorData.wait()
        return Result(
            data: data,
            errors: String(decoding: errorData.data, as: UTF8.self),
            status: truncated ? 0 : process.terminationStatus,
            truncated: truncated
        )
    }

    private final class ErrorBuffer: @unchecked Sendable {
        private let done = DispatchSemaphore(value: 0)
        private(set) var data = Data()

        func set(_ data: Data) {
            self.data = data
            done.signal()
        }

        func wait() { done.wait() }
    }
}
