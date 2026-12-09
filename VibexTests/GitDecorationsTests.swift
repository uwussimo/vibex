import Foundation
import Testing
@testable import Vibex

@Suite struct GitDecorationsTests {
    private let repository = URL(fileURLWithPath: "/tmp/repo")

    private func status(_ porcelain: String) -> GitStatus {
        GitStatus.parse(porcelain.replacingOccurrences(of: "|", with: "\0"))
    }

    @Test(arguments: [
        (" M a.swift", FileDecoration.modified, "M"),
        ("M  a.swift", .modified, "M"),
        (" T a.swift", .modified, "M"),
        ("A  a.swift", .added, "A"),
        ("C  a.swift|b.swift", .added, "A"),
        ("?? a.swift", .untracked, "U"),
        (" D a.swift", .deleted, "D"),
        ("R  a.swift|old.swift", .renamed, "R"),
        ("UU a.swift", .conflicted, "C"),
        ("AA a.swift", .conflicted, "C"),
    ])
    func `each git status maps to a decoration and letter`(line: String, decoration: FileDecoration, letter: String) {
        let decorations = GitDecorations(status: status(line), repositoryRoot: repository, root: repository)
        #expect(decorations.file("a.swift") == decoration)
        #expect(decoration.letter == letter)
        #expect(decorations.count == 1)
    }

    @Test func `a path changed twice shows the stronger change`() {
        // Staged as added, then edited: still new to git.
        #expect(GitDecorations(status: status("AM a.swift"), repositoryRoot: repository, root: repository).file("a.swift") == .added)
        // Staged edit, then deleted from disk.
        #expect(GitDecorations(status: status("MD a.swift"), repositoryRoot: repository, root: repository).file("a.swift") == .deleted)
        // Renamed, then edited.
        #expect(GitDecorations(status: status("RM a.swift|old.swift"), repositoryRoot: repository, root: repository).file("a.swift") == .renamed)
    }

    @Test func `folders above a change carry its strongest change`() {
        let decorations = GitDecorations(
            status: status(" M Sources/App/Home.swift|?? Sources/App/New.swift|UU Sources/Core/Merge.swift|?? docs/a.md"),
            repositoryRoot: repository, root: repository
        )
        #expect(decorations.folder("Sources/App") == .untracked)
        #expect(decorations.folder("Sources/Core") == .conflicted)
        #expect(decorations.folder("Sources") == .conflicted)
        #expect(decorations.folder("docs") == .untracked)
        #expect(decorations.folder("Sources/App/Home.swift") == nil)
        #expect(decorations.folder("Tests") == nil)
        #expect(decorations.file("Sources") == nil)
    }

    @Test func `paths are relative to an Explorer opened inside the repository`() {
        let decorations = GitDecorations(
            status: status(" M app/web/index.ts|?? app/web/src/new.ts| M server/main.go"),
            repositoryRoot: repository, root: repository.appendingPathComponent("app/web")
        )
        #expect(decorations.file("index.ts") == .modified)
        #expect(decorations.file("src/new.ts") == .untracked)
        #expect(decorations.folder("src") == .untracked)
        #expect(decorations.count == 2)
    }

    @Test func `nested repositories and non-repositories decorate sanely`() {
        // Git reports an untracked nested repository as one folder with a trailing slash.
        let nested = GitDecorations(status: status("?? vendor/lib/| M .gitmodules"), repositoryRoot: repository, root: repository)
        #expect(nested.file("vendor/lib") == .untracked)
        #expect(nested.directories.contains("vendor/lib"))
        #expect(nested.folder("vendor") == .untracked)
        // No repository, or a folder outside it: nothing to show.
        #expect(GitDecorations(status: status(" M a.swift"), repositoryRoot: nil, root: repository).isEmpty)
        #expect(GitDecorations(status: status(" M a.swift"), repositoryRoot: repository, root: URL(fileURLWithPath: "/elsewhere")).isEmpty)
    }

    @Test func `changes are ordered like the tree, folders first`() {
        let decorations = GitDecorations(
            status: status(" M z.swift|?? a.swift| M Sources/b.swift| M Sources/App/c.swift| M file10.txt| M file9.txt"),
            repositoryRoot: repository, root: repository
        )
        #expect(decorations.ordered == ["Sources/App/c.swift", "Sources/b.swift", "a.swift", "file9.txt", "file10.txt", "z.swift"])
    }
}

@MainActor @Suite struct ExplorerChangesTests {
    /// A repository with one commit, then an edit, a new file and a deletion.
    private func project() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("changes-\(UUID().uuidString)").standardizedFileURL
        for file in ["Sources/App.swift", "Sources/Old.swift", "README.md"] {
            let url = root.appendingPathComponent(file)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("x".utf8).write(to: url)
        }
        let git = { (arguments: [String]) in _ = try Shell.run("/usr/bin/git", ["-C", root.path] + arguments) }
        try git(["init", "-q"])
        try git(["add", "."])
        try git(["-c", "user.name=T", "-c", "user.email=t@t", "commit", "-qm", "init"])
        try Data("y".utf8).write(to: root.appendingPathComponent("Sources/App.swift"))
        try Data("new".utf8).write(to: root.appendingPathComponent("Notes.md"))
        try FileManager.default.removeItem(at: root.appendingPathComponent("Sources/Old.swift"))
        return root
    }

    private func waitForDecorations(_ model: ExplorerModel) async throws {
        for _ in 0..<50 where model.decorations.isEmpty { try await Task.sleep(for: .milliseconds(100)) }
        try #require(!model.decorations.isEmpty)
    }

    @Test func `the tree decorates changes, filters to them and steps through them`() async throws {
        let root = try project()
        defer { try? FileManager.default.removeItem(at: root) }
        let model = ExplorerModel(root: root)
        model.start()
        defer { model.stop() }
        try await waitForDecorations(model)

        let sources = try #require(model.rows.first { $0.node.name == "Sources" }?.node)
        #expect(model.folderDecoration(for: sources) == .deleted)
        let notes = try #require(model.rows.first { $0.node.name == "Notes.md" }?.node)
        #expect(model.decoration(for: notes) == .untracked)

        model.showsChangesOnly = true
        #expect(model.rows.map(\.node.name) == ["Sources", "App.swift", "Old.swift", "Notes.md"])
        #expect(model.rows.map(\.depth) == [0, 1, 1, 0])
        model.toggle(sources)
        #expect(model.rows.map(\.node.name) == ["Sources", "Notes.md"])
        model.toggle(sources)

        let app = root.appendingPathComponent("Sources/App.swift").standardizedFileURL
        #expect(model.adjacentChange(1) == app)
        model.reveal(app)
        #expect(model.adjacentChange(1) == root.appendingPathComponent("Sources/Old.swift").standardizedFileURL)
        #expect(model.adjacentChange(-1) == root.appendingPathComponent("Notes.md").standardizedFileURL)
        // From a file that didn't change, the next change after it.
        model.selection = root.appendingPathComponent("README.md").standardizedFileURL
        #expect(model.adjacentChange(-1) == root.appendingPathComponent("Notes.md").standardizedFileURL)
        #expect(model.adjacentChange(1) == app)
    }

    @Test func `a folder outside git has no decorations`() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("plain-\(UUID().uuidString)").standardizedFileURL
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("x".utf8).write(to: root.appendingPathComponent("a.txt"))
        let model = ExplorerModel(root: root)
        model.start()
        defer { model.stop() }
        try await Task.sleep(for: .milliseconds(600))
        #expect(model.decorations.isEmpty)
        #expect(model.adjacentChange(1) == nil)
        model.showsChangesOnly = true
        #expect(model.rows.isEmpty)
    }
}
