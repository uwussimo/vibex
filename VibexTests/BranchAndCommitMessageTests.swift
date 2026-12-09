import Foundation
import Testing
@testable import Vibex

@Suite struct GitHeadParsingTests {
    @Test func `upstream, ahead and behind`() {
        let status = GitStatus.parse("## feature/login...origin/feature/login [ahead 3, behind 12]\0")
        #expect(status.branch == "feature/login")
        #expect(status.upstream == "origin/feature/login")
        #expect(status.ahead == 3)
        #expect(status.behind == 12)
        #expect(!status.isUnborn)
    }

    @Test func `only behind, and a gone upstream`() {
        let behind = GitStatus.parse("## main...origin/main [behind 4]\0")
        #expect(behind.ahead == 0)
        #expect(behind.behind == 4)
        let gone = GitStatus.parse("## main...origin/main [gone]\0")
        #expect(gone.upstream == "origin/main")
        #expect(gone.ahead == 0 && gone.behind == 0)
    }

    @Test func `no commits yet`() {
        let status = GitStatus.parse("## No commits yet on trunk\0?? a.txt\0")
        #expect(status.branch == "trunk")
        #expect(status.isUnborn)
    }

    @Test func `merge message names the branch`() {
        #expect(GitOperation.mergedBranch(fromMessage: "Merge branch 'feature' into main\n\n# Conflicts:") == "feature")
        #expect(GitOperation.mergedBranch(fromMessage: "Merge remote-tracking branch 'origin/x'") == "origin/x")
        #expect(GitOperation.mergedBranch(fromMessage: "Some message") == nil)
    }

    @Test func `operations from the git directory`() throws {
        let gitDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-gitdir-\(UUID().uuidString)")
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: gitDirectory, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: gitDirectory) }
        #expect(GitOperation.read(gitDirectory: gitDirectory) == nil)

        try "Merge branch 'topic'\n".write(to: gitDirectory.appendingPathComponent("MERGE_MSG"), atomically: true, encoding: .utf8)
        try "abc\n".write(to: gitDirectory.appendingPathComponent("MERGE_HEAD"), atomically: true, encoding: .utf8)
        #expect(GitOperation.read(gitDirectory: gitDirectory) == GitOperation(kind: .merge, branch: "topic"))

        let rebase = gitDirectory.appendingPathComponent("rebase-merge")
        try fileManager.createDirectory(at: rebase, withIntermediateDirectories: true)
        try "refs/heads/feature\n".write(to: rebase.appendingPathComponent("head-name"), atomically: true, encoding: .utf8)
        try "0123456789abcdef\n".write(to: rebase.appendingPathComponent("onto"), atomically: true, encoding: .utf8)
        let operation = try #require(GitOperation.read(gitDirectory: gitDirectory))
        #expect(operation == GitOperation(kind: .rebase, branch: "feature", onto: "0123456"))
        #expect(operation.verb == "rebase")

        try "0123456789abcdef0123456789abcdef01234567\n".write(to: gitDirectory.appendingPathComponent("HEAD"), atomically: true, encoding: .utf8)
        #expect(GitRepository.detachedHead(in: gitDirectory) == "0123456")
        try "ref: refs/heads/main\n".write(to: gitDirectory.appendingPathComponent("HEAD"), atomically: true, encoding: .utf8)
        #expect(GitRepository.detachedHead(in: gitDirectory) == nil)
    }

    @Test func `for-each-ref lines`() {
        let output = [
            "refs/heads/feature\0feature\01700000100\0origin/feature\0*",
            "refs/heads/main\0main\01700000000\0\0 ",
            "refs/remotes/origin/HEAD\0origin\01700000000\0\0 ",
            "refs/remotes/origin/feature/x\0origin/feature/x\01700000050\0\0 ",
        ].joined(separator: "\n")
        let branches = GitBranch.parse(output)
        #expect(branches.map(\.name) == ["feature", "main", "origin/feature/x"])
        #expect(branches[0].isCurrent && branches[0].upstream == "origin/feature")
        #expect(!branches[1].isCurrent && branches[1].upstream == nil)
        #expect(branches[2].isRemote && branches[2].localName == "feature/x")
        #expect(branches[0].date == Date(timeIntervalSince1970: 1_700_000_100))
    }

    @Test func `typed branch names`() {
        #expect(GitBranch.sanitize("  fix login  bug ") == "fix-login-bug")
        #expect(GitBranch.sanitize("feature/x") == "feature/x")
        #expect(GitBranch.sanitize("   ").isEmpty)
    }

    @Test func `switching over local changes gets plain words`() {
        let problem = GitProblem.explain(GitError.failed("error: Your local changes to the following files would be overwritten by checkout:\n\ta.txt\nPlease commit your changes or stash them before you switch branches.\nAborting"))
        #expect(problem.message.contains("overwrite"))
        #expect(problem.detail?.contains("a.txt") == true)
    }
}

/// Real git in throwaway repositories.
@Suite(.serialized) struct GitBranchRepositoryTests {
    private func makeRepository() throws -> GitRepository {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-branch-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        for arguments in [["init", "-q", "-b", "main"], ["config", "user.name", "Test"], ["config", "user.email", "test@example.com"]] {
            try git(arguments, in: root)
        }
        try "one\n".write(to: root.appendingPathComponent("tracked.txt"), atomically: true, encoding: .utf8)
        try git(["add", "."], in: root)
        try git(["commit", "-qm", "Add tracked file"], in: root)
        return GitRepository(root: root.resolvingSymlinksInPath())
    }

    private func git(_ arguments: [String], in directory: URL) throws {
        _ = try Shell.run("/usr/bin/git", ["-C", directory.path] + arguments)
    }

    @Test func `create, list and switch branches without losing work`() async throws {
        let repository = try makeRepository()
        defer { try? FileManager.default.removeItem(at: repository.root) }

        try await repository.createBranch("feature")
        #expect(try await repository.status().branch == "feature")
        try "two\n".write(to: repository.root.appendingPathComponent("tracked.txt"), atomically: true, encoding: .utf8)
        try git(["commit", "-qam", "Change on feature"], in: repository.root)

        let branches = try await repository.branches()
        #expect(branches.first?.name == "feature")
        #expect(branches.first?.isCurrent == true)
        #expect(branches.map(\.name).contains("main"))

        // An edit that main's version would overwrite: git refuses and the edit stays.
        try "mine\n".write(to: repository.root.appendingPathComponent("tracked.txt"), atomically: true, encoding: .utf8)
        let main = try #require(branches.first { $0.name == "main" })
        await #expect(throws: GitError.self) { try await repository.switchBranch(to: main) }
        #expect(try String(contentsOf: repository.root.appendingPathComponent("tracked.txt"), encoding: .utf8) == "mine\n")
        #expect(try await repository.status().branch == "feature")
    }

    @Test func `detached head and a merge in progress`() async throws {
        let repository = try makeRepository()
        defer { try? FileManager.default.removeItem(at: repository.root) }
        let file = repository.root.appendingPathComponent("tracked.txt")
        try git(["switch", "-qc", "topic"], in: repository.root)
        try "topic\n".write(to: file, atomically: true, encoding: .utf8)
        try git(["commit", "-qam", "Topic"], in: repository.root)
        try git(["switch", "-q", "main"], in: repository.root)
        try "main\n".write(to: file, atomically: true, encoding: .utf8)
        try git(["commit", "-qam", "Main"], in: repository.root)

        _ = try? Shell.run("/usr/bin/git", ["-C", repository.root.path, "merge", "topic"])
        var status = try await repository.status()
        #expect(status.operation?.kind == .merge)
        #expect(status.operation?.branch == "topic")
        #expect(status.conflicted.map(\.path) == ["tracked.txt"])
        try await repository.abortOperation(try #require(status.operation))
        status = try await repository.status()
        #expect(status.operation == nil)
        #expect(status.isClean)

        try git(["switch", "-q", "--detach", "HEAD~1"], in: repository.root)
        status = try await repository.status()
        #expect(status.branch == nil)
        #expect(status.detachedHead?.count == 7)
    }

    @Test func `commit context covers what Commit would commit`() async throws {
        let repository = try makeRepository()
        defer { try? FileManager.default.removeItem(at: repository.root) }
        try "two\n".write(to: repository.root.appendingPathComponent("tracked.txt"), atomically: true, encoding: .utf8)
        try "hello\n".write(to: repository.root.appendingPathComponent("new.txt"), atomically: true, encoding: .utf8)

        let all = try await repository.commitContext(stagedOnly: false, untracked: ["new.txt"])
        #expect(all.diff.contains("+two"))
        #expect(all.newFiles.first?.text == "hello\n")
        #expect(all.subjects == ["Add tracked file"])
        #expect(all.stat.contains("tracked.txt"))

        let staged = try await repository.commitContext(stagedOnly: true, untracked: ["new.txt"])
        #expect(staged.diff.isEmpty)
        #expect(staged.newFiles.isEmpty)
    }
}

@Suite struct CommitMessagePromptTests {
    private func section(_ path: String, lines: Int) -> String {
        "diff --git a/\(path) b/\(path)\n--- a/\(path)\n+++ b/\(path)\n@@ -1 +1,\(lines) @@\n"
            + (0..<lines).map { "+line \($0) of \(path)" }.joined(separator: "\n")
    }

    @Test func `lockfiles and binaries are reduced to a line`() {
        let diff = [
            section("Sources/App.swift", lines: 3),
            section("package-lock.json", lines: 500),
            "diff --git a/icon.png b/icon.png\nindex 1..2 100644\nBinary files a/icon.png and b/icon.png differ",
        ].joined(separator: "\n")
        let result = CommitMessagePrompt.truncate(diff)
        #expect(result.contains("+line 2 of Sources/App.swift"))
        #expect(!result.contains("line 0 of package-lock.json"))
        #expect(result.contains("package-lock.json\n(generated or lock file"))
        #expect(result.contains("icon.png\n(binary file"))
    }

    @Test func `one huge file is capped and the rest are named`() {
        let big = section("Big.swift", lines: 2_000)
        let result = CommitMessagePrompt.truncate(big)
        #expect(result.count < CommitMessagePrompt.perFileLimit + 200)
        #expect(result.contains("more lines of this file left out"))

        let many = (0..<40).map { section("File\($0).swift", lines: 400) }.joined(separator: "\n")
        let capped = CommitMessagePrompt.truncate(many)
        #expect(capped.count <= CommitMessagePrompt.totalLimit + 2_000)
        #expect(capped.contains("more changed files not shown"))
        #expect(capped.contains("File20.swift"))
    }

    @Test func `the prompt has style, stat, draft and new files`() {
        let context = CommitContext(
            diff: section("A.swift", lines: 2),
            stat: " A.swift | 2 ++",
            subjects: ["Files shows what changed", "Fix crash on launch"],
            newFiles: [.init(path: "notes.md", text: "hello\nworld")],
            omittedNewFiles: 2
        )
        let prompt = CommitMessagePrompt.build(context, draft: "login fix")
        #expect(prompt.contains("- Files shows what changed"))
        #expect(prompt.contains("A.swift | 2 ++"))
        #expect(prompt.contains("notes.md (new file)"))
        #expect(prompt.contains("and 2 more new files"))
        #expect(prompt.contains("+world"))
        #expect(prompt.contains("login fix"))
        #expect(CommitMessagePrompt.build(CommitContext(diff: "x", stat: "", subjects: [])).contains("first commit"))
    }

    @Test(arguments: [
        ("```\nFix login on slow networks\n```", "Fix login on slow networks"),
        ("\"Fix login on slow networks\"", "Fix login on slow networks"),
        ("Commit message: Fix login", "Fix login"),
        ("Fix login\n\nCo-Authored-By: Claude <noreply@anthropic.com>", "Fix login"),
        ("Fix login\n\n🤖 Generated with [Claude Code](https://claude.com/claude-code)\n", "Fix login"),
        ("Fix login — retries now wait", "Fix login, retries now wait"),
        ("# Fix login\n\n\n\nBody line", "Fix login\n\nBody line"),
        ("**Fix login**", "Fix login"),
    ])
    func `answers are cleaned up`(raw: String, expected: String) {
        #expect(CommitMessagePrompt.clean(raw) == expected)
    }

    @Test func `the writer uses haiku, no tools and stdin, and never runs claude in tests`() async throws {
        let seen = LockedValue<[String]>([])
        let input = LockedValue("")
        let writer = CommitMessageWriter { arguments, stdin, _ in
            seen.value = arguments
            input.value = stdin
            return "```\nAdd branch menu\n```\n"
        }
        let context = CommitContext(diff: section("A.swift", lines: 1), stat: "", subjects: ["Earlier"])
        let message = try await writer.message(for: context, in: FileManager.default.temporaryDirectory)
        #expect(message == "Add branch menu")
        let arguments = seen.value
        #expect(arguments.contains("-p"))
        let model = try #require(arguments.firstIndex(of: "--model"))
        #expect(arguments[model + 1] == "haiku")
        let tools = try #require(arguments.firstIndex(of: "--tools"))
        #expect(arguments[tools + 1] == "")
        #expect(input.value.contains("- Earlier"))
    }

    @Test func `sign-in and empty problems become plain errors`() async {
        let context = CommitContext(diff: "diff --git a/a b/a\n+x", stat: "", subjects: [])
        let folder = FileManager.default.temporaryDirectory
        let signedOut = CommitMessageWriter { _, _, _ in throw MCPServersStore.Failure.failed("Invalid API key · Please run /login") }
        await #expect(throws: CommitMessageWriter.Failure.notSignedIn) { try await signedOut.message(for: context, in: folder) }
        let empty = CommitMessageWriter { _, _, _ in "  \n" }
        await #expect(throws: CommitMessageWriter.Failure.empty) { try await empty.message(for: context, in: folder) }
        let nothing = CommitMessageWriter { _, _, _ in "never" }
        await #expect(throws: CommitMessageWriter.Failure.nothingToDescribe) {
            try await nothing.message(for: CommitContext(diff: "", stat: "", subjects: []), in: folder)
        }
    }
}
