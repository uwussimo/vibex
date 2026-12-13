import Foundation

/// Where Vibex finds Xcode and the command-line tools it ships with.
nonisolated enum Toolchain {
    /// The active Xcode's Developer folder: $DEVELOPER_DIR, then `xcode-select -p` (ignoring the
    /// Command Line Tools, which have no simulators), then the default Xcode location.
    static let developerDir: String = {
        let fileManager = FileManager.default
        func isXcode(_ path: String) -> Bool { simulatorKit(inDeveloperDir: path) != nil }
        if let env = ProcessInfo.processInfo.environment["DEVELOPER_DIR"], isXcode(env) { return env }
        // `xcode-select -s` keeps its choice in this symlink. Reading it starts no process, which
        // matters here: this initializer runs on the main thread, inside dispatch_once.
        if let link = try? fileManager.destinationOfSymbolicLink(atPath: "/var/db/xcode_select_link"), isXcode(link) {
            return link
        }
        if let data = try? Shell.run("/usr/bin/xcode-select", ["-p"]),
           let path = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
           isXcode(path) {
            return path
        }
        let fallback = "/Applications/Xcode.app/Contents/Developer"
        if isXcode(fallback) { return fallback }
        // Any Xcode*.app in /Applications (betas, renamed copies).
        let apps = (try? fileManager.contentsOfDirectory(atPath: "/Applications")) ?? []
        for app in apps.sorted() where app.hasPrefix("Xcode") && app.hasSuffix(".app") {
            let path = "/Applications/\(app)/Contents/Developer"
            if isXcode(path) { return path }
        }
        return fallback
    }()

    /// SimulatorKit.framework of the Xcode whose Developer folder is `developerDir`, or nil when it has
    /// none. Xcode 26 and earlier keep it in Developer/Library/PrivateFrameworks; Xcode 27.2 has it in
    /// Contents/SharedFrameworks, next to the Developer folder.
    static func simulatorKit(inDeveloperDir developerDir: String, fileManager: FileManager = .default) -> String? {
        let candidates = [
            "\(developerDir)/Library/PrivateFrameworks/SimulatorKit.framework",
            "\(developerDir)/../SharedFrameworks/SimulatorKit.framework",
        ]
        return candidates
            .map { ($0 as NSString).standardizingPath }
            .first { fileManager.fileExists(atPath: $0) }
    }

    /// `Vibex.app/Contents/Resources/tools/bin`: simslim and XcodeGen bundled with release builds.
    static var bundledBin: String? {
        guard let resources = Bundle.main.resourceURL else { return nil }
        let bin = resources.appendingPathComponent("tools/bin").path
        return FileManager.default.fileExists(atPath: bin) ? bin : nil
    }

    /// A bundled tool, used only when the user has not installed their own.
    static func bundled(_ name: String) -> String? {
        bundledBin.map { "\($0)/\(name)" }.flatMap { FileManager.default.isExecutableFile(atPath: $0) ? $0 : nil }
    }

    /// PATH for shells and commands Vibex starts: the user's PATH first, the bundled tools last.
    static func path(appending base: String?) -> String {
        let current = base ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        guard let bundledBin, !current.split(separator: ":").contains(Substring(bundledBin)) else { return current }
        return current + ":" + bundledBin
    }
}
