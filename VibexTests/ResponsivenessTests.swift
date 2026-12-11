import Foundation
import Testing
@testable import Vibex

/// Hangs and main-thread costs: pipes that can deadlock, logs read whole, file events on main.
@Suite struct ResponsivenessTests {
    private func temporaryFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("responsive-\(UUID().uuidString)").standardizedFileURL
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    // MARK: - Shell

    /// Reading stdout to the end before stderr deadlocked once stderr passed a pipe buffer (64 KB):
    /// the child blocks writing stderr and never closes stdout.
    @Test(.timeLimit(.minutes(1))) func `a command that floods stderr doesn't hang Shell.run`() throws {
        let data = try Shell.run("/bin/sh", ["-c", "head -c 300000 /dev/zero | tr '\\000' e >&2; echo ok"])
        #expect(String(decoding: data, as: UTF8.self) == "ok\n")
    }

    @Test(.timeLimit(.minutes(1))) func `a failing command's flood of stderr comes back in the error`() throws {
        do {
            _ = try Shell.run("/bin/sh", ["-c", "head -c 200000 /dev/zero | tr '\\000' x >&2; exit 3"])
            Issue.record("expected a failure")
        } catch let ShellError.failed(_, status, message) {
            #expect(status == 3)
            #expect(message.count == 200_000)
        }
    }

    @Test func `Shell.run gives commands no stdin to wait on`() throws {
        // `cat` with an inherited stdin could wait forever; with /dev/null it ends at once.
        let data = try Shell.run("/bin/cat", [])
        #expect(data.isEmpty)
    }

    // MARK: - Run transcript

    @Test func `the run tail reads only the end of a large transcript`() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let log = folder.appendingPathComponent("run.log")
        // ~30 MB, like a long xcodebuild, with colour codes on every line.
        var text = ""
        text.reserveCapacity(31_000_000)
        for index in 0..<300_000 { text += "\u{1B}[1;32mCompileSwift\u{1B}[0m normal arm64 /path/to/File\(index).swift ................................\n" }
        text += "** BUILD SUCCEEDED **"
        try Data(text.utf8).write(to: log)

        let clock = ContinuousClock()
        let started = clock.now
        let tail = await Runner.tail(of: log, lines: 3)
        let elapsed = clock.now - started
        #expect(tail == "CompileSwift normal arm64 /path/to/File299998.swift ................................\nCompileSwift normal arm64 /path/to/File299999.swift ................................\n** BUILD SUCCEEDED **")
        // Reading 30 MB and running the escape-stripping regexes over it took ~1 s on the main thread.
        #expect(elapsed < .milliseconds(250), "tail took \(elapsed)")
    }

    @Test func `a short transcript keeps its first line`() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let log = folder.appendingPathComponent("run.log")
        try Data("first\nsecond\u{1B}[0m\nthird".utf8).write(to: log)
        #expect(await Runner.tail(of: log, lines: 60) == "first\nsecond\nthird")
        #expect(await Runner.tail(of: log, lines: 1) == "third")
        #expect(await Runner.tail(of: folder.appendingPathComponent("missing.log"), lines: 5) == "")
    }

    // MARK: - File events

    @Test func `git's own churn is filtered out of file events`() {
        #expect(!FileWatcher.isRelevant(["/p/.git/objects/ab/cdef", "/p/.git/logs/HEAD", "/p/.git/FETCH_HEAD"]))
        #expect(FileWatcher.isRelevant(["/p/.git/objects/ab/cdef", "/p/Sources/App.swift"]))
        #expect(FileWatcher.isRelevant(["/p/.git/index"]))
        #expect(FileWatcher.isRelevant(["/p/.git/refs/heads/main"]))
        #expect(!FileWatcher.isRelevant([String]()))
    }

    @MainActor @Test(.timeLimit(.minutes(1))) func `file events still reach the main actor, and stop when stopped`() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        var calls = 0
        let watcher = FileWatcher(path: folder.path, latency: 0.05) {
            MainActor.assertIsolated()
            calls += 1
        }
        try await Task.sleep(for: .milliseconds(300))
        try Data("x".utf8).write(to: folder.appendingPathComponent("a.txt"))
        for _ in 0..<50 where calls == 0 { try await Task.sleep(for: .milliseconds(100)) }
        #expect(calls > 0)
        watcher.stop()
        let afterStop = calls
        try Data("y".utf8).write(to: folder.appendingPathComponent("b.txt"))
        try await Task.sleep(for: .milliseconds(600))
        #expect(calls == afterStop)
    }

    // MARK: - Explorer

    @Test func `re-listing reports folders that vanished`() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data("x".utf8).write(to: folder.appendingPathComponent("a.txt"))
        let gone = folder.appendingPathComponent("gone")
        let listings = await ExplorerModel.relist([folder, gone])
        #expect(listings.count == 2)
        #expect(listings[0].nodes?.map(\.name) == ["a.txt"])
        #expect(listings[1].nodes == nil)
    }

    // MARK: - Claude binary

    @Test func `the cached claude path is read without a lookup`() async {
        let found = await ClaudeBinary.locate()
        #expect(ClaudeBinary.known == found)
    }
}
