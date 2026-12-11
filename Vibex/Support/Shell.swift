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
        let exit = try process.start()
        // Read stderr alongside stdout: a command that fills one pipe while we block on the other
        // would otherwise wait for us forever.
        let errorData = OSAllocatedUnfairLock(initialState: Data())
        let errorsRead = DispatchGroup()
        let errorHandle = errors.fileHandleForReading
        DispatchQueue.global(qos: .utility).async(group: errorsRead) {
            let data = errorHandle.readDataToEndOfFile()
            errorData.withLock { $0 = data }
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        errorsRead.wait()
        exit.wait()
        guard process.terminationStatus == 0 else {
            let message = String(decoding: errorData.withLock { $0 }, as: UTF8.self)
            throw ShellError.failed(command: ([executable] + arguments).joined(separator: " "), status: process.terminationStatus, message: message)
        }
        return data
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
