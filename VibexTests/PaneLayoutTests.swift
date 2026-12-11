import AppKit
import SwiftUI
import Testing
@testable import Vibex

/// Drives a real project window offscreen: closing the last browser or terminal tab closes that
/// column, both closed leaves "Nothing open", and the activity bar's actions bring them back.
@MainActor @Suite(.serialized) struct PaneLayoutTests {
    func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    @Test func closingAndReopeningPanes() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-panes-\(UUID().uuidString)")
        let folder = root.appendingPathComponent("habits")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = ProjectStore(directory: root.appendingPathComponent("state"))
        let project = Project(url: folder)
        var state = ProjectState()
        state.browserTabURLs = ["about:blank"]
        state.terminalDirectories = [folder.path]
        store.save(state, for: project)
        let session = ProjectSession(project: project, store: store)
        let controller = MainWindowController(session: session)
        let window = try #require(controller.window)
        window.setFrame(NSRect(x: -6000, y: 200, width: 1500, height: 820), display: false)
        controller.showWindow(nil)
        await wait(1.5)
        let workspace = controller.workspace
        let terminalView = workspace.terminalPane.view, editorView = workspace.editor.view
        func showing(_ view: NSView) -> Bool { view.window != nil && view.frame.width > 100 }
        #expect(showing(terminalView) && showing(editorView))
        #expect(workspace.panes.terminal && workspace.panes.editor)

        // A simulator booted on this Mac opens its own tab, which would keep the editor column.
        func closeSimulatorTab() {
            if workspace.editor.tabs.items.contains(where: { $0.tab == .simulator }) { workspace.editor.close(.simulator) }
        }
        closeSimulatorTab()

        // Last browser tab closes the editor column.
        let browserID = try #require(workspace.browserPane.tabs.first?.id)
        workspace.editor.close(.browser(browserID))
        await wait(0.8)
        #expect(!showing(editorView) && terminalView.frame.width > 1400)
        #expect(!workspace.panes.editor)
        #expect(session.state.browserClosed == true)

        // Browser button brings it back with a new tab.
        workspace.focusBrowser(nil)
        await wait(0.8)
        #expect(showing(editorView))
        #expect(workspace.browserPane.tabs.count == 1)
        #expect(session.state.browserClosed == false)
        #expect(terminalView.frame.width > 300)

        // Last terminal tab closes the terminal column.
        while !workspace.terminalPane.isEmpty { workspace.terminalPane.closeTab(nil) }
        await wait(0.8)
        #expect(!showing(terminalView) && editorView.frame.width > 1400)
        #expect(!workspace.panes.terminal)
        #expect(session.state.terminalClosed == true)

        // Both closed: the terminal column returns with "Nothing open".
        closeSimulatorTab()
        workspace.editor.close(.browser(try #require(workspace.browserPane.tabs.first?.id)))
        await wait(0.8)
        #expect(showing(terminalView) && !showing(editorView))

        // Terminal button opens a shell.
        workspace.focusTerminal(nil)
        await wait(1.0)
        #expect(!workspace.terminalPane.isEmpty)
        #expect(workspace.panes.terminal)
        workspace.focusBrowser(nil)
        await wait(1.0)
        #expect(terminalView.frame.width > 300 && editorView.frame.width > 300)

        controller.close()
        await wait(0.3)
        try? FileManager.default.removeItem(at: root)
    }

    @Test func `widening for a tab or restoring the layout doesn't bring the browser forward`() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-watch-\(UUID().uuidString)")
        let folder = root.appendingPathComponent("app")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ProjectStore(directory: root.appendingPathComponent("state"))
        let project = Project(url: folder)
        var state = ProjectState()
        state.browserTabURLs = ["about:blank"]
        state.layout = .watch
        state.editorTab = "design"
        store.save(state, for: project)
        let controller = MainWindowController(session: ProjectSession(project: project, store: store))
        controller.window?.setFrame(NSRect(x: -6000, y: 200, width: 1500, height: 820), display: false)
        controller.showWindow(nil)
        defer { controller.close() }
        try await Task.sleep(for: .seconds(1))
        let editor = controller.workspace.editor
        // Reopened in the Watch layout, the tab that was showing stays showing.
        #expect(editor.tabs.selected == .design)
        // Opening QA widens the area, and QA stays in front. QA is a beta feature, so turn it on
        // for this check and put the user's choice back afterwards.
        let qaWasOn = BetaFeatures.shared.qa
        BetaFeatures.shared.qa = true
        defer { BetaFeatures.shared.qa = qaWasOn }
        controller.showQA(nil)
        try await Task.sleep(for: .seconds(0.5))
        #expect(editor.tabs.selected == .qa)
        // Choosing Watch yourself is what brings the browser.
        controller.workspace.toggleWatchMode(nil)
        controller.workspace.toggleWatchMode(nil)
        try await Task.sleep(for: .seconds(0.3))
        if case .browser = editor.tabs.selected {} else { Issue.record("Watch from the menu should show the browser, got \(String(describing: editor.tabs.selected))") }
    }

    @Test func `maximize, restore, swap, keyboard steps and reset`() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-arrange-\(UUID().uuidString)")
        let folder = root.appendingPathComponent("app")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ProjectStore(directory: root.appendingPathComponent("state"))
        let project = Project(url: folder)
        var state = ProjectState()
        state.browserTabURLs = ["about:blank"]
        state.terminalDirectories = [folder.path]
        state.paneWidths = ["terminal": 900, "editor": 500]
        store.save(state, for: project)
        let session = ProjectSession(project: project, store: store)
        let controller = MainWindowController(session: session)
        controller.window?.setFrame(NSRect(x: -6000, y: 200, width: 1500, height: 820), display: false)
        controller.showWindow(nil)
        defer { controller.close() }
        await wait(1.5)
        let workspace = controller.workspace
        let terminalView = workspace.terminalPane.view, editorView = workspace.editor.view
        func visible(_ view: NSView) -> Bool { view.window != nil && !view.isHiddenOrHasHiddenAncestor && view.frame.width > 100 }
        func x(_ view: NSView) -> CGFloat { view.convert(view.bounds, to: nil).minX }

        // Remembered widths come back: the editor keeps 500, the terminal takes the rest.
        #expect(abs(editorView.frame.width - 500) <= 1)

        // Maximize the editor, then restore.
        workspace.editor.focusSelected()
        #expect(workspace.maximize(pane: "editor"))
        await wait(0.8)
        #expect(visible(editorView) && !visible(terminalView))
        workspace.restorePanes()
        await wait(1.0)
        #expect(visible(editorView) && visible(terminalView))
        #expect(abs(editorView.frame.width - 500) <= 1)

        // Swap: the editor area moves to the left, and back.
        workspace.swapPanes(nil)
        await wait(0.6)
        #expect(x(editorView) < x(terminalView), "editor \(x(editorView)) terminal \(x(terminalView)) widths \(editorView.frame.width) \(terminalView.frame.width)")
        #expect(session.state.panesSwapped == true)
        workspace.swapPanes(nil)
        await wait(0.6)
        #expect(x(terminalView) < x(editorView))

        // A keyboard step remembers the new widths.
        controller.window?.makeFirstResponder(nil)
        workspace.moveDividerLeft(nil)
        await wait(1.0)
        #expect(abs(editorView.frame.width - 540) <= 1)
        #expect(session.state.paneWidths?["editor"] == 540)

        // Reset forgets them: an even split.
        workspace.resetPaneSizes(nil)
        await wait(1.0)
        #expect(abs(editorView.frame.width - terminalView.frame.width) <= 2)
        #expect(session.state.paneWidths?["editor"] == nil)
    }
}

