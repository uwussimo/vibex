import AppKit

/// The main menu, built in code. Every item targets the responder chain so the focused pane decides
/// what ⌘W, ⌘R or ⌘L mean.
enum MainMenu {
    static func build() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(appMenu())
        menu.addItem(fileMenu())
        menu.addItem(editMenu())
        menu.addItem(viewMenu())
        menu.addItem(browserMenu())
        menu.addItem(simulatorMenu())
        menu.addItem(windowMenu())
        return menu
    }

    private static func appMenu() -> NSMenuItem {
        let menu = NSMenu(title: String(localized: "Vibex"))
        menu.addItem(withTitle: String(localized: "About Vibex"), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        menu.addItem(withTitle: String(localized: "Check for Updates…"), action: #selector(AppDelegate.checkForUpdates(_:)), keyEquivalent: "")
        menu.addItem(withTitle: String(localized: "Update…"), action: #selector(AppDelegate.showUpdate(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Settings…"), action: #selector(AppDelegate.showSettings(_:)), keyEquivalent: ",")
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Copy MCP Config"), action: #selector(AppDelegate.copyMCPConfig(_:)), keyEquivalent: "")
        menu.addItem(withTitle: String(localized: "Re-register MCP with Claude Code"), action: #selector(AppDelegate.reregisterMCP(_:)), keyEquivalent: "")
        menu.addItem(withTitle: String(localized: "Install 'vibex' Command"), action: #selector(AppDelegate.installCommandLineTool(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Hide Vibex"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = menu.addItem(withTitle: String(localized: "Hide Others"), action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        menu.addItem(withTitle: String(localized: "Show All"), action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Quit Vibex"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return item(menu)
    }

    private static func fileMenu() -> NSMenuItem {
        let menu = NSMenu(title: String(localized: "File"))
        menu.addItem(withTitle: String(localized: "Open Folder…"), action: #selector(AppDelegate.openFolder(_:)), keyEquivalent: "o")
        let recent = menu.addItem(withTitle: String(localized: "Open Recent"), action: nil, keyEquivalent: "")
        let recentMenu = NSMenu(title: String(localized: "Open Recent"))
        recentMenu.delegate = NSApp.delegate as? NSMenuDelegate
        recent.submenu = recentMenu
        menu.addItem(withTitle: String(localized: "New Window in Home Folder"), action: #selector(AppDelegate.newHomeWindow(_:)), keyEquivalent: "n")
        menu.addItem(withTitle: String(localized: "Welcome"), action: #selector(AppDelegate.showWelcome(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "New Tab"), action: #selector(TerminalPaneViewController.newTab(_:)), keyEquivalent: "t")
        menu.addItem(withTitle: String(localized: "Close Tab"), action: #selector(TerminalPaneViewController.closeTab(_:)), keyEquivalent: "w")
        menu.addItem(.separator())
        let next = menu.addItem(withTitle: String(localized: "Next Tab"), action: #selector(TerminalPaneViewController.nextTab(_:)), keyEquivalent: "]")
        next.keyEquivalentModifierMask = [.command, .shift]
        let previous = menu.addItem(withTitle: String(localized: "Previous Tab"), action: #selector(TerminalPaneViewController.previousTab(_:)), keyEquivalent: "[")
        previous.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Clear Terminal"), action: #selector(TerminalPaneViewController.clearTerminal(_:)), keyEquivalent: "k")
        menu.addItem(.separator())
        let closeWindow = menu.addItem(withTitle: String(localized: "Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        closeWindow.keyEquivalentModifierMask = [.command, .shift]
        return item(menu)
    }

    private static func editMenu() -> NSMenuItem {
        let menu = NSMenu(title: String(localized: "Edit"))
        menu.addItem(withTitle: String(localized: "Undo"), action: Selector(("undo:")), keyEquivalent: "z")
        let redo = menu.addItem(withTitle: String(localized: "Redo"), action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        menu.addItem(withTitle: String(localized: "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        menu.addItem(withTitle: String(localized: "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        menu.addItem(withTitle: String(localized: "Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        return item(menu)
    }

    private static func viewMenu() -> NSMenuItem {
        let menu = NSMenu(title: String(localized: "View"))
        let palette = menu.addItem(withTitle: String(localized: "Command Palette…"), action: #selector(MainWindowController.showCommandPalette(_:)), keyEquivalent: "p")
        palette.keyEquivalentModifierMask = [.command, .shift]
        let sourceControl = menu.addItem(withTitle: String(localized: "Source Control"), action: #selector(MainWindowController.toggleSourceControl(_:)), keyEquivalent: "g")
        sourceControl.keyEquivalentModifierMask = [.control, .shift]
        menu.addItem(withTitle: String(localized: "Devices"), action: #selector(MainWindowController.showDevices(_:)), keyEquivalent: "")
        let explorer = menu.addItem(withTitle: String(localized: "Explorer"), action: #selector(MainWindowController.toggleExplorer(_:)), keyEquivalent: "e")
        explorer.keyEquivalentModifierMask = [.command, .shift]
        let skills = menu.addItem(withTitle: String(localized: "Skills"), action: #selector(MainWindowController.toggleSkills(_:)), keyEquivalent: "k")
        skills.keyEquivalentModifierMask = [.control, .shift]
        menu.addItem(withTitle: String(localized: "Browse Skills…"), action: #selector(MainWindowController.browseSkills(_:)), keyEquivalent: "")
        let mcp = menu.addItem(withTitle: String(localized: "MCP Servers"), action: #selector(MainWindowController.toggleMCPServers(_:)), keyEquivalent: "m")
        mcp.keyEquivalentModifierMask = [.control, .shift]
        menu.addItem(withTitle: String(localized: "Browse MCP Servers…"), action: #selector(MainWindowController.browseMCPServers(_:)), keyEquivalent: "")
        menu.addItem(withTitle: String(localized: "Browse Plugins…"), action: #selector(MainWindowController.browsePlugins(_:)), keyEquivalent: "")
        let servers = menu.addItem(withTitle: String(localized: "Servers"), action: #selector(MainWindowController.toggleServers(_:)), keyEquivalent: "s")
        servers.keyEquivalentModifierMask = [.control, .shift]
        let agents = menu.addItem(withTitle: String(localized: "Usage"), action: #selector(MainWindowController.showAgents(_:)), keyEquivalent: "a")
        agents.keyEquivalentModifierMask = [.control, .shift]
        let nextChange = menu.addItem(withTitle: String(localized: "Next Change"), action: #selector(MainWindowController.nextChange(_:)), keyEquivalent: String(UnicodeScalar(NSDownArrowFunctionKey)!))
        nextChange.keyEquivalentModifierMask = [.command, .option]
        let previousChange = menu.addItem(withTitle: String(localized: "Previous Change"), action: #selector(MainWindowController.previousChange(_:)), keyEquivalent: String(UnicodeScalar(NSUpArrowFunctionKey)!))
        previousChange.keyEquivalentModifierMask = [.command, .option]
        menu.addItem(.separator())
        let build = menu.addItem(withTitle: String(localized: "Build Mode"), action: #selector(WorkspaceSplitViewController.toggleBuildMode(_:)), keyEquivalent: "b")
        build.keyEquivalentModifierMask = [.command, .shift]
        let watch = menu.addItem(withTitle: String(localized: "Watch Mode"), action: #selector(WorkspaceSplitViewController.toggleWatchMode(_:)), keyEquivalent: "w")
        watch.keyEquivalentModifierMask = [.command, .option]
        let balanced = menu.addItem(withTitle: String(localized: "Balanced Layout"), action: #selector(WorkspaceSplitViewController.balancedMode(_:)), keyEquivalent: "0")
        balanced.keyEquivalentModifierMask = [.command, .shift]
        addPaneItems(to: menu)
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Focus Terminal"), action: #selector(WorkspaceSplitViewController.focusTerminal(_:)), keyEquivalent: "1")
        menu.addItem(withTitle: String(localized: "Focus Simulator"), action: #selector(WorkspaceSplitViewController.focusSimulator(_:)), keyEquivalent: "2")
        menu.addItem(withTitle: String(localized: "Focus Browser"), action: #selector(WorkspaceSplitViewController.focusBrowser(_:)), keyEquivalent: "3")
        menu.addItem(withTitle: String(localized: "Design"), action: #selector(MainWindowController.showDesign(_:)), keyEquivalent: "4")
        let qa = menu.addItem(withTitle: String(localized: "QA"), action: #selector(MainWindowController.showQA(_:)), keyEquivalent: "5")
        showQAItem(qa, isOn: BetaFeatures.shared.qa)
        menu.addItem(.separator())
        let fullScreen = menu.addItem(withTitle: String(localized: "Enter Full Screen"), action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fullScreen.keyEquivalentModifierMask = [.command, .control]
        return item(menu)
    }

    /// Maximizing, swapping and sizing the workspace's panes from the keyboard.
    private static func addPaneItems(to menu: NSMenu) {
        let maximize = menu.addItem(withTitle: String(localized: "Maximize Pane"), action: #selector(WorkspaceSplitViewController.toggleMaximizePane(_:)), keyEquivalent: "\r")
        maximize.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(withTitle: String(localized: "Swap Panes"), action: #selector(WorkspaceSplitViewController.swapPanes(_:)), keyEquivalent: "")
        let left = menu.addItem(withTitle: String(localized: "Move Divider Left"), action: #selector(WorkspaceSplitViewController.moveDividerLeft(_:)), keyEquivalent: String(UnicodeScalar(NSLeftArrowFunctionKey)!))
        left.keyEquivalentModifierMask = [.command, .control]
        let right = menu.addItem(withTitle: String(localized: "Move Divider Right"), action: #selector(WorkspaceSplitViewController.moveDividerRight(_:)), keyEquivalent: String(UnicodeScalar(NSRightArrowFunctionKey)!))
        right.keyEquivalentModifierMask = [.command, .control]
        let reset = menu.addItem(withTitle: String(localized: "Reset Pane Sizes"), action: #selector(WorkspaceSplitViewController.resetPaneSizes(_:)), keyEquivalent: "0")
        reset.keyEquivalentModifierMask = [.command, .option]
    }

    /// Shows or hides the beta features' items after a switch changes in Settings.
    static func applyBetaFeatures(_ features: BetaFeatures = .shared, to mainMenu: NSMenu? = NSApp.mainMenu) {
        for menu in mainMenu?.items.compactMap(\.submenu) ?? [] {
            for item in menu.items where item.action == #selector(MainWindowController.showQA(_:)) {
                showQAItem(item, isOn: features.qa)
            }
        }
    }

    /// A feature that is off has no menu item and no shortcut: ⌘5 stays unused while QA is off
    /// (hidden items take no key equivalents; the key is cleared too, to be sure).
    private static func showQAItem(_ item: NSMenuItem, isOn: Bool) {
        item.isHidden = !isOn
        item.keyEquivalent = isOn ? "5" : ""
    }

    private static func browserMenu() -> NSMenuItem {
        let menu = NSMenu(title: String(localized: "Browser"))
        menu.addItem(withTitle: String(localized: "Open Location…"), action: #selector(BrowserPaneViewController.openLocation(_:)), keyEquivalent: "l")
        menu.addItem(withTitle: String(localized: "Reload Page"), action: #selector(BrowserPaneViewController.reloadPage(_:)), keyEquivalent: "r")
        let hard = menu.addItem(withTitle: String(localized: "Reload Without Cache"), action: #selector(BrowserPaneViewController.hardReloadPage(_:)), keyEquivalent: "r")
        hard.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Zoom In"), action: #selector(BrowserPaneViewController.zoomInPage(_:)), keyEquivalent: "=")
        menu.addItem(withTitle: String(localized: "Zoom Out"), action: #selector(BrowserPaneViewController.zoomOutPage(_:)), keyEquivalent: "-")
        menu.addItem(withTitle: String(localized: "Actual Size"), action: #selector(BrowserPaneViewController.actualSizePage(_:)), keyEquivalent: "0")
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Back"), action: #selector(BrowserPaneViewController.goBack(_:)), keyEquivalent: "[")
        menu.addItem(withTitle: String(localized: "Forward"), action: #selector(BrowserPaneViewController.goForward(_:)), keyEquivalent: "]")
        menu.addItem(.separator())
        let home = menu.addItem(withTitle: String(localized: "Go to Netflix"), action: #selector(BrowserPaneViewController.goHome(_:)), keyEquivalent: "n")
        home.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Open in Default Browser"), action: #selector(BrowserPaneViewController.openInDefaultBrowser(_:)), keyEquivalent: "")
        menu.addItem(withTitle: String(localized: "Clear Data for This Site"), action: #selector(BrowserPaneViewController.clearSiteData(_:)), keyEquivalent: "")
        return item(menu)
    }

    private static func simulatorMenu() -> NSMenuItem {
        let menu = NSMenu(title: String(localized: "Simulator"))
        menu.addItem(withTitle: String(localized: "Boot Device"), action: #selector(SimulatorPaneViewController.bootDevice(_:)), keyEquivalent: "")
        menu.addItem(withTitle: String(localized: "Shut Down Device"), action: #selector(SimulatorPaneViewController.shutdownDevice(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        let home = menu.addItem(withTitle: String(localized: "Home"), action: #selector(SimulatorPaneViewController.pressHome(_:)), keyEquivalent: "h")
        home.keyEquivalentModifierMask = [.command, .shift]
        let lock = menu.addItem(withTitle: String(localized: "Lock"), action: #selector(SimulatorPaneViewController.pressLock(_:)), keyEquivalent: "l")
        lock.keyEquivalentModifierMask = [.command, .shift]
        let shot = menu.addItem(withTitle: String(localized: "Copy Screenshot"), action: #selector(SimulatorPaneViewController.copyScreenshot(_:)), keyEquivalent: "s")
        shot.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Boot Slim (simslim)"), action: #selector(SimulatorPaneViewController.toggleSlimPreference(_:)), keyEquivalent: "")
        menu.addItem(withTitle: String(localized: "Slim Simulator Now"), action: #selector(SimulatorPaneViewController.toggleSlimNow(_:)), keyEquivalent: "")
        menu.addItem(withTitle: String(localized: "Install simslim…"), action: #selector(SimulatorPaneViewController.installSimslim(_:)), keyEquivalent: "")
        return item(menu)
    }

    private static func windowMenu() -> NSMenuItem {
        let menu = NSMenu(title: String(localized: "Window"))
        menu.addItem(withTitle: String(localized: "Minimize"), action: #selector(NSWindow.miniaturize(_:)), keyEquivalent: "m")
        menu.addItem(withTitle: String(localized: "Zoom"), action: #selector(NSWindow.zoom(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Bring All to Front"), action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
        NSApp.windowsMenu = menu
        return item(menu)
    }

    private static func item(_ menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem()
        item.submenu = menu
        return item
    }
}
