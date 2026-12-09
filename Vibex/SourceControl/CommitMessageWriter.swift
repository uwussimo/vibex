import Foundation

/// What a commit would contain, gathered for writing its message.
nonisolated struct CommitContext: Equatable, Sendable {
    /// An untracked file Commit All would add. `git diff` doesn't show these, so they're read directly.
    struct NewFile: Equatable, Sendable {
        var path: String
        /// The start of the file, or nil when it's binary or unreadable.
        var text: String?
        var isBinary = false

        static func read(path: String, in root: URL) -> NewFile {
            let url = root.appendingPathComponent(path)
            guard let handle = try? FileHandle(forReadingFrom: url) else { return NewFile(path: path) }
            defer { try? handle.close() }
            let data = (try? handle.read(upToCount: CommitMessagePrompt.newFileBytes)) ?? Data()
            if data.contains(0) { return NewFile(path: path, isBinary: true) }
            return NewFile(path: path, text: String(decoding: data, as: UTF8.self))
        }
    }

    var diff: String
    var stat: String
    /// Recent commit subjects, newest first, so the message matches the repository's style.
    var subjects: [String]
    var newFiles: [NewFile] = []
    var omittedNewFiles = 0

    var isEmpty: Bool { diff.isEmpty && newFiles.isEmpty }
}

/// Builds the prompt that asks Claude for a commit message, and cleans up its answer. Pure, so it's tested
/// without running `claude`.
nonisolated enum CommitMessagePrompt {
    /// Lockfiles and generated files: their diffs are long and say nothing a message needs.
    static let skippedNames: Set<String> = [
        "package-lock.json", "yarn.lock", "pnpm-lock.yaml", "bun.lockb", "bun.lock", "npm-shrinkwrap.json",
        "Podfile.lock", "Package.resolved", "Cartfile.resolved", "Cargo.lock", "Gemfile.lock",
        "composer.lock", "poetry.lock", "Pipfile.lock", "uv.lock", "go.sum", "pubspec.lock", "mix.lock", "flake.lock",
    ]
    static let skippedExtensions: Set<String> = ["map", "pbxproj", "xcscheme", "svg", "snap"]

    /// The most one file's diff contributes.
    static let perFileLimit = 6_000
    /// The most all diffs together contribute; the rest are named but not shown.
    static let totalLimit = 60_000
    static let maxNewFiles = 40
    static let newFileBytes = 4_000

    static let systemPrompt = """
    You write git commit messages. Reply with the commit message only: no preamble, no quotes, no code fences, no markdown headings.

    Rules:
    - The first line is a short subject, at most 72 characters. Match the style of the repository's recent subjects: their tense, capitalisation, length and any prefixes (use a prefix such as "feat:" only if they do). No full stop at the end unless they use one.
    - For a small change, write the subject alone. For a large change, add a blank line and then a short body: a few plain sentences or "- " bullets about what changed and why it matters.
    - Say what changed for the person using the software. Don't list files, functions or variables unless that is the whole point of the change.
    - Plain words. Never use: enhance, streamline, leverage, robust, seamless, comprehensive, utilize, facilitate, improve the experience.
    - No em dashes. No emoji. No trailers such as Co-Authored-By or Signed-off-by. Don't mention AI or Claude.
    """

    /// The message sent on standard input: recent subjects, a stat summary, then the diff, cut down.
    static func build(_ context: CommitContext, draft: String = "") -> String {
        var parts: [String] = []
        if !context.subjects.isEmpty {
            parts.append("Recent commit subjects in this repository, newest first:\n" + context.subjects.map { "- \($0)" }.joined(separator: "\n"))
        } else {
            parts.append("This is the repository's first commit.")
        }
        let draft = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !draft.isEmpty {
            parts.append("The author's draft message, to build on:\n\(draft)")
        }
        var summary = context.stat.trimmingCharacters(in: .whitespacesAndNewlines)
        if !context.newFiles.isEmpty {
            let names = context.newFiles.map { " \($0.path) (new file)" }.joined(separator: "\n")
            summary = summary.isEmpty ? names : summary + "\n" + names
        }
        if context.omittedNewFiles > 0 {
            summary += "\n and \(context.omittedNewFiles) more new files"
        }
        if !summary.isEmpty { parts.append("Files changed:\n\(summary)") }
        parts.append("Diff:\n" + truncate(context.diff, newFiles: context.newFiles))
        return parts.joined(separator: "\n\n")
    }

    /// The diff, one file at a time: lockfiles and binaries reduced to a line, each file capped at
    /// `perFileLimit`, and once `totalLimit` is reached the remaining files only named.
    static func truncate(_ diff: String, newFiles: [CommitContext.NewFile] = []) -> String {
        var sections = split(diff).map { (path: path(ofSection: $0), text: $0) }
        for file in newFiles {
            let body: String
            if file.isBinary || file.text == nil {
                body = "Binary files /dev/null and b/\(file.path) differ"
            } else {
                body = "--- /dev/null\n+++ b/\(file.path)\n" + (file.text ?? "").split(separator: "\n", omittingEmptySubsequences: false).map { "+" + $0 }.joined(separator: "\n")
            }
            sections.append((file.path, "diff --git a/\(file.path) b/\(file.path)\nnew file\n" + body))
        }

        var output: [String] = []
        var used = 0
        var omitted: [String] = []
        for section in sections {
            let header = "diff --git a/\(section.path) b/\(section.path)"
            var text: String
            if isSkipped(section.path) {
                text = header + "\n(generated or lock file, diff left out)"
            } else if section.text.contains("\nBinary files ") || section.text.contains("\nGIT binary patch") {
                text = header + "\n(binary file, diff left out)"
            } else {
                text = cap(section.text, at: perFileLimit)
            }
            if used + text.count > totalLimit {
                omitted.append(section.path)
                continue
            }
            used += text.count
            output.append(text)
        }
        if !omitted.isEmpty {
            output.append("(\(omitted.count) more changed files not shown: \(omitted.prefix(30).joined(separator: ", "))\(omitted.count > 30 ? ", …" : ""))")
        }
        return output.joined(separator: "\n")
    }

    static func isSkipped(_ path: String) -> Bool {
        let name = (path as NSString).lastPathComponent
        let ext = (name as NSString).pathExtension.lowercased()
        return skippedNames.contains(name) || skippedExtensions.contains(ext)
            || name.hasSuffix(".min.js") || name.hasSuffix(".min.css")
    }

    /// Splits a unified diff at each `diff --git` line.
    private static func split(_ diff: String) -> [String] {
        var sections: [String] = []
        var current: [Substring] = []
        for line in diff.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("diff --git "), !current.isEmpty {
                sections.append(current.joined(separator: "\n"))
                current = []
            }
            current.append(line)
        }
        let last = current.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if !last.isEmpty { sections.append(current.joined(separator: "\n")) }
        return sections.map { $0.trimmingCharacters(in: .newlines) }
    }

    /// `diff --git a/x b/y` → y.
    private static func path(ofSection section: String) -> String {
        let first = section.prefix { $0 != "\n" }
        if let range = first.range(of: " b/", options: .backwards) { return String(first[range.upperBound...]) }
        return String(first.dropFirst("diff --git ".count))
    }

    /// Cuts at a line boundary and says how much was left out.
    private static func cap(_ text: String, at limit: Int) -> String {
        guard text.count > limit else { return text }
        let head = text.prefix(limit)
        let cut = head.lastIndex(of: "\n").map { head[..<$0] } ?? head
        let remaining = text[cut.endIndex...].split(separator: "\n").count
        return cut + "\n… (\(remaining) more lines of this file left out)"
    }

    // MARK: - Cleaning the answer

    /// Claude's answer as a commit message: no code fences, wrapping quotes, "Commit message:" labels,
    /// trailers or em dashes.
    static func clean(_ output: String) -> String {
        var text = output.replacingOccurrences(of: "\r\n", with: "\n").trimmingCharacters(in: .whitespacesAndNewlines)

        // ```text … ``` around the whole answer.
        if text.hasPrefix("```") {
            var lines = text.split(separator: "\n", omittingEmptySubsequences: false)
            lines.removeFirst()
            if let last = lines.last, last.trimmingCharacters(in: .whitespaces).hasPrefix("```") { lines.removeLast() }
            text = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        }

        for label in ["commit message:", "subject:", "message:"] where text.lowercased().hasPrefix(label) {
            text = String(text.dropFirst(label.count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        for (open, close) in [("\"", "\""), ("'", "'"), ("`", "`"), ("“", "”")]
        where text.count >= 2 && text.hasPrefix(open) && text.hasSuffix(close) && !text.dropFirst().dropLast().contains(close) {
            text = String(text.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Trailers and sign-offs at the end.
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        while let last = lines.last {
            let trimmed = last.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || isTrailer(trimmed) { lines.removeLast() } else { break }
        }
        lines = lines.filter { !isTrailer($0.trimmingCharacters(in: .whitespaces)) }

        // Subject: a markdown heading marker or bold isn't part of it.
        if var subject = lines.first {
            while subject.hasPrefix("#") { subject.removeFirst() }
            subject = subject.trimmingCharacters(in: .whitespaces)
            if subject.hasPrefix("**"), subject.hasSuffix("**"), subject.count > 4 { subject = String(subject.dropFirst(2).dropLast(2)) }
            lines[0] = subject
        }

        text = lines.joined(separator: "\n")
            .replacingOccurrences(of: " — ", with: ", ")
            .replacingOccurrences(of: "—", with: ", ")
            .replacingOccurrences(of: " – ", with: ", ")
        // At most one blank line in a row.
        while text.contains("\n\n\n") { text = text.replacingOccurrences(of: "\n\n\n", with: "\n\n") }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func isTrailer(_ line: String) -> Bool {
        let lower = line.lowercased()
        return ["co-authored-by:", "signed-off-by:", "generated with", "🤖"].contains { lower.hasPrefix($0) }
            || lower.contains("generated with [claude")
    }
}

/// Asks Claude Code for a commit message with `claude -p`: a fast model, no tools, no MCP servers, no
/// saved session. The runner is injected so tests never start `claude`.
nonisolated struct CommitMessageWriter: Sendable {
    /// Runs `claude` with these arguments and this standard input, in this folder; returns standard output.
    typealias Runner = @Sendable (_ arguments: [String], _ input: String, _ folder: URL) async throws -> String

    enum Failure: Error, LocalizedError, Equatable {
        case nothingToDescribe
        case notSignedIn
        case empty

        var errorDescription: String? {
            switch self {
            case .nothingToDescribe: String(localized: "There are no changes to describe.")
            case .notSignedIn: String(localized: "Claude Code isn't signed in. Run claude in the terminal and log in, then try again.")
            case .empty: String(localized: "Claude didn't write a message. Try again.")
            }
        }
    }

    static let model = "haiku"
    static let timeout: Duration = .seconds(90)

    var run: Runner = { arguments, input, folder in try await CommitMessageWriter.claude(arguments, input: input, folder: folder) }

    static var arguments: [String] {
        [
            "-p",
            "--model", model,
            "--tools", "",
            "--strict-mcp-config",
            "--no-session-persistence",
            "--disable-slash-commands",
            "--output-format", "text",
            "--system-prompt", CommitMessagePrompt.systemPrompt,
        ]
    }

    func message(for context: CommitContext, draft: String = "", in folder: URL) async throws -> String {
        guard !context.isEmpty else { throw Failure.nothingToDescribe }
        let output: String
        do {
            output = try await run(Self.arguments, CommitMessagePrompt.build(context, draft: draft), folder)
        } catch let MCPServersStore.Failure.failed(message) where Self.isSignInProblem(message) {
            throw Failure.notSignedIn
        }
        if Self.isSignInProblem(output), output.count < 300 { throw Failure.notSignedIn }
        let message = CommitMessagePrompt.clean(output)
        guard !message.isEmpty else { throw Failure.empty }
        return message
    }

    static func isSignInProblem(_ text: String) -> Bool {
        let lower = text.lowercased()
        return lower.contains("/login") || lower.contains("not logged in") || lower.contains("invalid api key")
            || lower.contains("please log in") || lower.contains("oauth token has expired")
    }

    /// The real runner: the `claude` Vibex already found, with the environment Claude Code expects.
    @concurrent static func claude(_ arguments: [String], input: String, folder: URL) async throws -> String {
        guard let binary = ClaudeBinary.path() else { throw MCPServersStore.Failure.claudeMissing }
        let result = try await ChildProcess.run(
            executable: binary,
            arguments: arguments,
            directory: folder,
            environment: ClaudeCodeRegistrar.environment(forBinary: binary),
            timeout: timeout,
            input: Data(input.utf8)
        )
        guard result.status == 0 else {
            let message = (result.error.isEmpty ? result.output : result.error).trimmingCharacters(in: .whitespacesAndNewlines)
            throw MCPServersStore.Failure.failed(message.isEmpty ? "claude exited with \(result.status)" : message)
        }
        return result.output
    }
}
