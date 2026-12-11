import AppKit
import Foundation
import os

/// Runs a project: builds and launches on the window's simulator, starts a dev server and previews it,
/// or just runs a command. Output goes to a "Run" terminal tab; a transcript is kept for MCP.
@Observable
final class Runner {
    enum Phase: Equatable {
        case idle
        case preparing(String)
        case building
        case launching
        case serving(URL)
        case running
        case succeeded(String)
        case failed(String)
        case stopped

        var isActive: Bool {
            switch self {
            case .preparing, .building, .launching, .serving, .running: true
            default: false
            }
        }

        /// A spinner beside the label while work is under way.
        var showsProgress: Bool {
            switch self {
            case .preparing, .building, .launching: true
            default: false
            }
        }

        var label: String {
            switch self {
            case .idle: String(localized: "Run")
            case let .preparing(what): what
            case .building: String(localized: "Building…")
            case .launching: String(localized: "Launching…")
            case let .serving(url): url.host().map { "\($0):\(url.port ?? 80)" } ?? String(localized: "Serving")
            case .running: String(localized: "Running")
            case let .succeeded(what): what
            case let .failed(why): why
            case .stopped: String(localized: "Stopped")
            }
        }
    }

    private(set) var phase: Phase = .idle
    private(set) var config: RunConfig?
    private(set) var lastExitCode: Int32?

    /// The app the last iOS run installed, so it can go on more devices (the Devices tab).
    struct Launch: Equatable { var app: URL; var bundleID: String }
    private(set) var lastLaunch: Launch?

    /// Weak: a run outlives its window when the project is closed mid-build (the build, the boot
    /// wait and the launch are all async), and an unowned read after that traps.
    @ObservationIgnored private weak var window: MainWindowController?
    /// The project as it was while the window was open, for the log path once it has closed.
    @ObservationIgnored private var lastProject: Project
    private var tabID: UUID?
    private var pollTask: Task<Void, Never>?
    private var previewTabID: UUID?
    private let simctl = Simctl()

    init(window: MainWindowController) {
        self.window = window
        lastProject = window.project
    }

    private var project: Project {
        if let window { lastProject = window.project }
        return lastProject
    }
    private var terminal: TerminalPaneViewController? { window?.workspace.terminalPane }

    var logURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Vibex/Logs/\(project.id)-run.log")
    }

    private var derivedData: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Vibex/DerivedData/\(project.id)", isDirectory: true)
    }

    /// `.vibex.json` if present, else detected from the folder.
    func resolveConfig() -> RunConfig? {
        RunConfig.load(from: project.url) ?? RunDetector.detect(in: project.url)
    }

    /// `resolveConfig()` off the main actor, for status polls that shouldn't read project files on it.
    func resolveConfigInBackground() async -> RunConfig? {
        await Self.resolveConfig(in: project.url)
    }

    @concurrent nonisolated private static func resolveConfig(in folder: URL) async -> RunConfig? {
        RunConfig.load(from: folder) ?? RunDetector.detect(in: folder)
    }

    // MARK: - Run / stop

    func run() {
        stop(quietly: true)
        guard let config = resolveConfig() else {
            fail(String(localized: "Nothing to run"), detail: String(localized: "Vibex couldn't tell how to run this project. Add a \(RunConfig.fileName) to its root, or run it in the terminal."))
            return
        }
        self.config = config
        lastExitCode = nil
        Log.app.info("run \(config.summary, privacy: .public) in \(self.project.name, privacy: .public)")
        switch config.kind {
        case .ios: Task { await runIOS(config) }
        case .macos: runXcode(config, destination: "platform=macOS")
        case .web: runWeb(config)
        case .command: runCommand(config)
        }
    }

    func stop(quietly: Bool = false) {
        pollTask?.cancel()
        pollTask = nil
        if let tabID, let terminal, terminal.isRunning(tabID) {
            terminal.terminate(tabID)
            if !quietly { phase = .stopped }
        } else if !quietly, phase.isActive {
            phase = .stopped
        }
    }

    // MARK: - Kinds

    private func runIOS(_ config: RunConfig) async {
        guard let model = window?.workspace.simulatorPane.model else { return }
        await model.refresh()
        guard let device = model.selectedDevice else {
            fail(String(localized: "No simulator"), detail: String(localized: "Pick a device in the simulator header first."))
            return
        }
        if !device.isBooted {
            phase = .preparing(String(localized: "Booting \(device.name)…"))
            // Boot alongside the build; launching waits for it below.
            Task { await model.bootSelected() }
        }
        runXcode(config, destination: "platform=iOS Simulator,id=\(device.udid)") { [weak self] app in
            await self?.installAndLaunch(app: app, udid: device.udid)
        }
    }

    private func runXcode(_ config: RunConfig, destination: String, launch: ((URL) async -> Void)? = nil) {
        let containerFlag = (config.project ?? "").hasSuffix(".xcworkspace") ? "-workspace" : "-project"
        var steps: [String] = []
        if let prepare = config.prepare { steps.append(prepare) }
        var build = "xcodebuild"
        if let container = config.project { build += " \(containerFlag) \(Self.quote(container))" }
        if let scheme = config.scheme { build += " -scheme \(Self.quote(scheme))" }
        build += " -configuration Debug -destination \(Self.quote(destination)) -derivedDataPath \(Self.quote(derivedData.path)) build"
        steps.append(build)
        let platformFolder = config.kind == .ios ? "Debug-iphonesimulator" : "Debug"
        let products = derivedData.appendingPathComponent("Build/Products/\(platformFolder)", isDirectory: true)
        phase = .building
        startTab(steps.joined(separator: " && ")) { [weak self] code in
            guard let self else { return }
            guard code == 0 else {
                fail(String(localized: "Build failed"), detail: String(localized: "xcodebuild exited with \(code ?? -1). See the Run tab."))
                return
            }
            guard let app = Self.newestApp(in: products, scheme: config.scheme) else {
                fail(String(localized: "No app built"), detail: String(localized: "Could not find a .app in \(products.path)."))
                return
            }
            if let launch {
                phase = .launching
                Task { await launch(app) }
            } else {
                NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
                succeed(String(localized: "Opened \(app.deletingPathExtension().lastPathComponent)"))
            }
        }
    }

    private func installAndLaunch(app: URL, udid: String) async {
        guard let model = window?.workspace.simulatorPane.model else { return }
        // Wait (up to a minute) for a boot that started with the build.
        for _ in 0..<60 {
            await model.refresh()
            if model.devices.first(where: { $0.udid == udid })?.isBooted == true { break }
            try? await Task.sleep(for: .seconds(1))
        }
        guard let bundleID = Bundle(url: app)?.bundleIdentifier else {
            fail(String(localized: "No bundle id"), detail: String(localized: "\(app.lastPathComponent) has no CFBundleIdentifier."))
            return
        }
        do {
            try await simctl.install(udid, appPath: app.path)
            _ = try await simctl.launch(udid, bundleID: bundleID, arguments: [])
            lastLaunch = Launch(app: app, bundleID: bundleID)
            succeed(String(localized: "Launched \(app.deletingPathExtension().lastPathComponent)"))
            // An "after" for Compare once the first screen has had a moment to settle.
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(3))
                await self?.window?.workspace.simulatorPane.captureSnapshot(label: String(localized: "After run"))
            }
        } catch {
            fail(String(localized: "Launch failed"), detail: error.localizedDescription)
        }
    }

    private func runWeb(_ config: RunConfig) {
        guard let command = config.command else {
            fail(String(localized: "No command"), detail: String(localized: "Set \"command\" in \(RunConfig.fileName)."))
            return
        }
        let url = config.url.flatMap(URL.init(string:)) ?? URL(string: "http://localhost:3000")!
        phase = .running
        startTab(command) { [weak self] code in
            guard let self else { return }
            pollTask?.cancel()
            if case .stopped = phase { return }
            code == 0 ? succeed(String(localized: "Server exited")) : fail(String(localized: "Server exited"), detail: String(localized: "\(command) exited with \(code ?? -1)."))
        }
        pollTask = Task { [weak self] in
            for _ in 0..<240 {
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }
                if await Self.responds(url) {
                    self?.serverIsUp(url)
                    return
                }
            }
        }
    }

    private func runCommand(_ config: RunConfig) {
        guard let command = config.command else {
            fail(String(localized: "No command"), detail: String(localized: "Set \"command\" in \(RunConfig.fileName)."))
            return
        }
        phase = .running
        startTab(command) { [weak self] code in
            guard let self else { return }
            if case .stopped = phase { return }
            code == 0 ? succeed(String(localized: "Finished")) : fail(String(localized: "Exited \(code ?? -1)"), detail: String(localized: "\(command) exited with \(code ?? -1)."))
        }
    }

    private func serverIsUp(_ url: URL) {
        phase = .serving(url)
        guard let window else { return }
        let browser = window.workspace.browserPane
        if let previewTabID, let tab = browser.tab(withID: previewTabID) {
            tab.load(url)
            browser.select(tab.id)
        } else {
            previewTabID = browser.openTab(url: url).id
        }
        window.toast.show(title: String(localized: "Preview ready"), message: url.absoluteString)
    }

    // MARK: - Helpers

    private func startTab(_ command: String, onExit: @escaping (Int32?) -> Void) {
        guard let terminal else { return }
        try? FileManager.default.removeItem(at: logURL)
        tabID = terminal.runProcessTab(
            title: String(localized: "Run"),
            command: command,
            directory: project.path,
            logURL: logURL,
            replacing: tabID
        ) { [weak self] code in
            self?.lastExitCode = code
            onExit(code)
        }
    }

    private func succeed(_ message: String) {
        phase = .succeeded(message)
        window?.toast.show(title: message, message: project.name)
    }

    private func fail(_ title: String, detail: String) {
        phase = .failed(title)
        window?.toast.show(title: title, message: detail)
        Log.app.error("run failed: \(title, privacy: .public) — \(detail, privacy: .public)")
    }

    /// Last lines of the transcript with terminal escapes removed. Claude polls this through
    /// `vibex_run_status` while xcodebuild writes tens of megabytes, so it reads only the end of
    /// the file, off the main actor.
    func outputTail(lines: Int = 60) async -> String {
        await Self.tail(of: logURL, lines: lines)
    }

    @concurrent nonisolated static func tail(of url: URL, lines: Int) async -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        guard let size = try? handle.seekToEnd() else { return "" }
        // About 1 KB a line covers xcodebuild's longest compile commands.
        let window = UInt64(min(max(lines, 1) * 1024, 1 << 20))
        let start = size > window ? size - window : 0
        guard (try? handle.seek(toOffset: start)) != nil, let data = try? handle.readToEnd() else { return "" }
        var text = Self.stripANSI(String(decoding: data, as: UTF8.self))[...]
        // Started mid-file: the first line (and any escape sequence in it) is only partly there.
        if start > 0, let newline = text.firstIndex(of: "\n") { text = text[text.index(after: newline)...] }
        return text.split(separator: "\n", omittingEmptySubsequences: false).suffix(lines).joined(separator: "\n")
    }

    nonisolated static func stripANSI(_ text: String) -> String {
        text
            .replacingOccurrences(of: #"\x{1B}\[[0-9;?]*[ -/]*[@-~]"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\x{1B}\][^\x{07}]*\x{07}"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "\u{04}", with: "")
            .replacingOccurrences(of: "\u{08}", with: "")
    }

    nonisolated static func quote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// The scheme's app if present, else the most recently built .app (test runners excluded).
    nonisolated static func newestApp(in folder: URL, scheme: String?) -> URL? {
        let apps = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
            .filter { $0.pathExtension == "app" && !$0.lastPathComponent.contains("-Runner") }
        if let scheme, let match = apps.first(where: { $0.deletingPathExtension().lastPathComponent == scheme }) { return match }
        return apps.max { a, b in
            let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return da < db
        }
    }

    nonisolated static func responds(_ url: URL) async -> Bool {
        var request = URLRequest(url: url, timeoutInterval: 1)
        request.httpMethod = "GET"
        guard let (_, response) = try? await URLSession.shared.data(for: request), let http = response as? HTTPURLResponse else { return false }
        return http.statusCode < 500
    }
}
