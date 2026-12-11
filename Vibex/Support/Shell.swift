import Foundation
import os

enum ShellError: Error, LocalizedError {
    case failed(command: String, status: Int32, message: String)

    var errorDescription: String? {
        switch self {
        case let .failed(command, status, message):
            let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
            return "\((command as NSString).lastPathComponent) exited with \(status)\(text.isEmpty ? "" : ": \(text)")"
        }
    }
}

/// Runs a command to completion and returns stdout. Blocking; call from `@concurrent` code.
nonisolated enum Shell {
    static func run(_ executable: String, _ arguments: [String], environment: [String: String]? = nil) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        if let environment { process.environment = environment }
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        process.standardInput = FileHandle.nullDevice
        let exit = try process.start()
        // Drain stderr on its own thread: reading the two pipes one after the other deadlocks as
        // soon as a command writes more than a pipe buffer (64 KB) to stderr before closing stdout,
        // which `xcodebuild -downloadPlatform` progress and a failing `simctl` easily do.
        let errorReader = PipeDrain(errors.fileHandleForReading)
        let data = output.fileHandleForReading.readDataToEndOfFile()
        let errorData = errorReader.wait()
        exit.wait()
        guard process.terminationStatus == 0 else {
            let message = String(decoding: errorData, as: UTF8.self)
            throw ShellError.failed(command: ([executable] + arguments).joined(separator: " "), status: process.terminationStatus, message: message)
        }
        return data
    }

    /// Reads a pipe to its end on a background thread, so two pipes can drain at once.
    final class PipeDrain: @unchecked Sendable {
        private let done = DispatchSemaphore(value: 0)
        private var data = Data()

        init(_ handle: FileHandle) {
            let reader = Thread { [self] in
                data = handle.readDataToEndOfFile()
                done.signal()
            }
            // The caller waits on this thread, so it runs at the caller's priority (no inversion).
            reader.qualityOfService = Thread.current.qualityOfService
            reader.start()
        }

        /// Blocks until the writer closes its end. The semaphore orders the write before the read.
        func wait() -> Data {
            done.wait()
            return data
        }
    }

    /// First executable found among the candidates.
    static func find(_ candidates: [String]) -> String? {
        candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }
}

/// Signalled when a process started with `Process.start()` exits.
nonisolated final class ProcessExit: Sendable {
    private let exited = DispatchSemaphore(value: 0)

    fileprivate func signal() { exited.signal() }

    /// Blocks until the process has exited. Safe to call more than once.
    func wait() {
        exited.wait()
        exited.signal()
    }
}

nonisolated extension Process {
    /// Starts the process; `wait()` on the result instead of calling `waitUntilExit()`.
    ///
    /// `waitUntilExit()` spins the current run loop until the child exits. On the main thread that
    /// runs queued main-actor work in the middle of the caller, and when the caller is a `static let`
    /// initializer and that work reads the same static, dispatch_once traps ("trying to lock
    /// recursively"). Waiting on a semaphore never runs anything else. Sets `terminationHandler`.
    func start() throws -> ProcessExit {
        let exit = ProcessExit()
        terminationHandler = { _ in exit.signal() }
        try run()
        return exit
    }
}
