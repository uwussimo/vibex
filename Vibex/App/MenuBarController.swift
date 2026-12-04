import AppKit
import SwiftUI

/// The Vibex icon in the macOS menu bar. Either click opens the menu: what is open across every
/// project, AI Usage, and the app-wide actions (open a folder, setup, the vibex command).
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let mcp: MCPService
    private let updater: Updater
    private var windows: WindowManager { .shared }
    private var bootedDevices: [SimDevice] = []
    /// A coffee cup beside the Vibex icon, only while Keep Awake is on; its menu is Keep Awake's.
    private var keepAwakeItem: NSStatusItem?
    private var keepAwake: KeepAwake { .shared }

    init(mcp: MCPService, updater: Updater) {
        self.mcp = mcp
        self.updater = updater
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        statusItem.button?.image = Self.icon(dot: nil)
        statusItem.button?.toolTip = String(localized: "Vibex")
        observeRuns()
        observeKeepAwake()
    }

    private func observeKeepAwake() {
        Task { [weak self] in
            let changes = Observations { (KeepAwake.shared.isActive, KeepAwake.shared.summary) }
            for await (active, summary) in changes {
                guard let self else { return }
                if active {
                    let item = keepAwakeItem ?? NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
                    if keepAwakeItem == nil {
                        let image = NSImage(named: "ph.coffee.fill")
                        image?.size = NSSize(width: 16, height: 16)
                        image?.isTemplate = true
                        item.button?.image = image
                        let menu = NSMenu()
                        menu.delegate = self
                        menu.autoenablesItems = false
                        item.menu = menu
                        keepAwakeItem = item
                    }
                    item.button?.toolTip = String(localized: "Keep Awake: \(summary)")
                } else if let item = keepAwakeItem {
                    NSStatusBar.system.removeStatusItem(item)
                    keepAwakeItem = nil
                }
            }
        }
    }

    /// Filled while any project is running, so a glance at the menu bar says something is live.
    /// Orange while Claude waits for the user anywhere, green while a project runs.
    private func observeRuns() {
        Task { [weak self] in
            let changes = Observations {
                (WindowManager.shared.windows.contains { $0.runner.phase.isActive }, !AttentionCenter.shared.waiting.isEmpty)
            }
            for await (running, waiting) in changes {
                self?.statusItem.button?.image = Self.icon(dot: waiting ? Theme.NS.orange : (running ? Theme.NS.green : nil))
                self?.statusItem.button?.toolTip = waiting ? String(localized: "Vibex: Claude is waiting for you") : String(localized: "Vibex")
            }
        }
    }

    /// The bolt from the app icon, with a dot while a project is running. Without a dot it stays a
    /// template image so macOS tints it for the menu bar; with one, it draws the bolt in the label color.
    static func icon(dot: NSColor?) -> NSImage? {
        guard let bolt = NSImage.icon(.zap, size: 16) else { return nil }
        guard let dot else { return bolt }
        let image = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            let glyph = NSRect(x: 1, y: 1, width: 16, height: 16)
            bolt.draw(in: glyph)
            NSColor.labelColor.set()
            glyph.fill(using: .sourceAtop)
            dot.setFill()
            NSBezierPath(ovalIn: NSRect(x: 13, y: 11, width: 6.5, height: 6.5)).fill()
            return true
        }
        image.accessibilityDescription = "Vibex"
        return image
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        if menu === keepAwakeItem?.menu {
            menu.removeAllItems()
            fillKeepAwake(menu)
        } else {
            rebuild()
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        Task {
            let devices = (try? await Simctl().listDevices()) ?? []
            let booted = devices.filter { $0.isBooted || $0.isTransitioning }
            guard booted != bootedDevices else { return }
            bootedDevices = booted
            rebuild()
        }
    }

    // MARK: - Building

    private func rebuild() {
        menu.removeAllItems()
        menu.addItem(statusRow())
        menu.addItem(.separator())

        let waiting = AttentionCenter.shared.all
        if !waiting.isEmpty {
            menu.addItem(header(String(localized: "Waiting for You")))
            for item in waiting {
                let project = windows.windows.first { $0.session.windowID == item.windowID }?.project.name ?? "Claude"
                let row = action("\(project): \(item.message)", #selector(jumpToWaiting(_:)), icon: item.kind == .permission ? .key : .message)
                row.representedObject = item.tabID.uuidString
                row.toolTip = item.message
                menu.addItem(row)
            }
            menu.addItem(.separator())
        }
        menu.addItem(header(String(localized: "Projects")))
        if windows.windows.isEmpty {
            menu.addItem(disabled(String(localized: "No open projects")))
        }
        for window in windows.windows {
            menu.addItem(projectItem(window))
        }
        let recents = ProjectStore.shared.recents.filter { recent in !windows.windows.contains { $0.project == recent } }.prefix(6)
        if !recents.isEmpty {
            let item = NSMenuItem(title: String(localized: "Open Recent"), action: nil, keyEquivalent: "")
            let submenu = NSMenu()
            for project in recents {
                let recent = action(project.name, #selector(openRecent(_:)), icon: .folder)
                recent.representedObject = project.path
                recent.toolTip = project.displayPath
                recent.isEnabled = project.exists
                submenu.addItem(recent)
            }
            item.submenu = submenu
            menu.addItem(item)
        }
        menu.addItem(action(String(localized: "Open Folder…"), #selector(openFolder(_:)), icon: .folderPlus))
        let agents = action(String(localized: "Usage"), #selector(showAgents(_:)), icon: .barChart)
        agents.toolTip = String(localized: "Claude and Codex usage, in the frontmost project window")
        agents.isEnabled = targetWindow != nil
        menu.addItem(agents)

        if !bootedDevices.isEmpty {
            menu.addItem(.separator())
            menu.addItem(header(String(localized: "Simulators")))
            for device in bootedDevices {
                let item = NSMenuItem(title: device.name, action: nil, keyEquivalent: "")
                item.image = .icon(.phone)
                item.badge = NSMenuItemBadge(string: device.isBooted ? device.runtime : device.state)
                let submenu = NSMenu()
                let shutdown = action(String(localized: "Shut Down"), #selector(shutdownSimulator(_:)), icon: .power)
                shutdown.representedObject = device.udid
                submenu.addItem(shutdown)
                item.submenu = submenu
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())
        if let version = updater.availableVersion {
            menu.addItem(action(String(localized: "Update to \(version)…"), #selector(AppDelegate.showUpdate(_:)), icon: .download, target: NSApp.delegate))
        } else {
            menu.addItem(action(String(localized: "Check for Updates…"), #selector(AppDelegate.checkForUpdates(_:)), icon: .download, target: NSApp.delegate))
        }
        let awake = NSMenuItem(title: String(localized: "Keep Awake"), action: nil, keyEquivalent: "")
        awake.image = NSImage(named: keepAwake.isActive ? "ph.coffee.fill" : "ph.coffee").map { image in
            image.size = NSSize(width: 16, height: 16)
            image.isTemplate = true
            return image
        }
        if keepAwake.isActive { awake.badge = NSMenuItemBadge(string: keepAwake.summary) }
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        fillKeepAwake(submenu)
        awake.submenu = submenu
        menu.addItem(awake)
        menu.addItem(action(String(localized: "Settings…"), #selector(AppDelegate.showSettings(_:)), icon: .settings, target: NSApp.delegate, key: ","))
        if CommandLineTool.installedPath == nil {
            menu.addItem(action(String(localized: "Install 'vibex' Command"), #selector(AppDelegate.installCommandLineTool(_:)), icon: .terminal, target: NSApp.delegate))
        }
        menu.addItem(action(String(localized: "Copy MCP Config"), #selector(AppDelegate.copyMCPConfig(_:)), icon: .copy, target: NSApp.delegate))
        menu.addItem(.separator())
        menu.addItem(action(String(localized: "Quit Vibex"), #selector(NSApplication.terminate(_:)), icon: nil, target: NSApp, key: "q"))
    }

    private func statusRow() -> NSMenuItem {
        let title: String
        let color: NSColor
        if !mcp.isRunning {
            (title, color) = (String(localized: "MCP server stopped"), .systemRed)
        } else if mcp.isClientActive {
            (title, color) = (String(localized: "MCP on :\(mcp.port), Claude Code connected"), .systemGreen)
        } else {
            (title, color) = (String(localized: "MCP on :\(mcp.port)"), .systemGray)
        }
        let item = disabled(title)
        item.image = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 7, weight: .regular).applying(.init(paletteColors: [color])))
        return item
    }

    private func projectItem(_ window: MainWindowController) -> NSMenuItem {
        let runner = window.runner
        let item = action(window.project.name, #selector(showProject(_:)), icon: runner.phase.isActive ? .play : .folder)
        item.representedObject = window.project.path
        item.toolTip = window.project.displayPath
        if runner.phase != .idle { item.badge = NSMenuItemBadge(string: runner.phase.label) }

        let submenu = NSMenu()
        let show = action(String(localized: "Show Window"), #selector(showProject(_:)), icon: .browser)
        show.representedObject = window.project.path
        submenu.addItem(show)
        // Claude starts runs over MCP; stopping one from here is the only control left outside the window.
        if runner.phase.isActive {
            let stop = action(runner.config.map { String(localized: "Stop \($0.summary)") } ?? String(localized: "Stop"), #selector(stopProject(_:)), icon: .stop)
            stop.representedObject = window.project.path
            submenu.addItem(stop)
        }
        let reveal = action(String(localized: "Show in Finder"), #selector(revealProject(_:)), icon: .folder)
        reveal.representedObject = window.project.path
        submenu.addItem(reveal)
        item.submenu = submenu
        return item
    }

    // MARK: - Keep Awake

    /// The lengths (checked when running), Stop, and the Claude option. "Until…" and the rest live in
    /// Settings, which a menu can't hold well.
    private func fillKeepAwake(_ menu: NSMenu) {
        menu.addItem(disabled(keepAwake.isActive ? String(localized: "Awake: \(keepAwake.summary)") : String(localized: "Keep your Mac awake for")))
        for length in KeepAwake.presets {
            let item = action(length == .indefinitely ? String(localized: "Until I turn it off") : Self.longLabel(length), #selector(toggleKeepAwake(_:)), icon: nil)
            item.representedObject = length.id
            item.state = keepAwake.length == length ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(action(String(localized: "Until a Time…"), #selector(AppDelegate.showKeepAwakeSettings(_:)), icon: nil, target: NSApp.delegate))
        if keepAwake.length != nil {
            menu.addItem(.separator())
            menu.addItem(action(String(localized: "Stop"), #selector(stopKeepAwake(_:)), icon: nil))
        }
        menu.addItem(.separator())
        let claude = action(String(localized: "While Claude Code Works"), #selector(toggleWhileClaude(_:)), icon: nil)
        claude.state = keepAwake.whileClaudeWorks ? .on : .off
        menu.addItem(claude)
        menu.addItem(action(String(localized: "Keep Awake Settings…"), #selector(AppDelegate.showKeepAwakeSettings(_:)), icon: nil, target: NSApp.delegate))
    }

    private static func longLabel(_ length: KeepAwake.Length) -> String {
        guard case let .minutes(m) = length else { return length.label }
        return m < 60 ? String(localized: "\(m) minutes") : (m == 60 ? String(localized: "1 hour") : String(localized: "\(m / 60) hours"))
    }

    @objc private func toggleKeepAwake(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let length = KeepAwake.presets.first(where: { $0.id == id }) else { return }
        keepAwake.toggle(length)
    }

    @objc private func stopKeepAwake(_ sender: Any?) { keepAwake.stop() }

    @objc private func toggleWhileClaude(_ sender: Any?) { keepAwake.whileClaudeWorks.toggle() }

    // MARK: - Actions

    @objc private func showProject(_ sender: NSMenuItem) {
        guard let window = window(for: sender) else { return }
        NSApp.activate()
        window.showWindow(nil)
        window.window?.makeKeyAndOrderFront(nil)
    }

    /// The project window used last, else any.
    private var targetWindow: MainWindowController? { windows.keyWindow ?? windows.windows.first }

    @objc private func jumpToWaiting(_ sender: NSMenuItem) {
        guard let tab = (sender.representedObject as? String).flatMap(UUID.init(uuidString:)) else { return }
        AttentionCenter.shared.jump(to: tab)
    }

    @objc private func showAgents(_ sender: Any?) {
        guard let window = targetWindow else { return }
        NSApp.activate()
        window.showWindow(nil)
        window.showAgents(nil)
    }

    @objc private func stopProject(_ sender: NSMenuItem) {
        window(for: sender)?.runner.stop()
    }

    @objc private func revealProject(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    @objc private func openRecent(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        NSApp.activate()
        windows.open(URL(fileURLWithPath: path))
    }

    @objc private func openFolder(_ sender: Any?) {
        NSApp.activate()
        windows.showOpenPanel()
    }

    @objc private func shutdownSimulator(_ sender: NSMenuItem) {
        guard let udid = sender.representedObject as? String else { return }
        Task { try? await Simctl().shutdown(udid) }
    }

    // MARK: - Helpers

    private func window(for item: NSMenuItem) -> MainWindowController? {
        guard let path = item.representedObject as? String else { return nil }
        return windows.windows.first { $0.project.path == path }
    }

    private func action(_ title: String, _ selector: Selector, icon: Icon?, target: AnyObject? = nil, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: selector, keyEquivalent: key)
        item.target = target ?? self
        if let icon { item.image = .icon(icon) }
        return item
    }

    private func header(_ title: String) -> NSMenuItem {
        NSMenuItem.sectionHeader(title: title)
    }

    private func disabled(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }
}
