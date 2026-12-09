import AppKit
import Foundation
import SwiftUI
import Testing
import WebKit
@testable import Vibex

/// The page the dialog tests drive: buttons for each kind of dialog, a file input, and a loop.
private let fixture = """
<!doctype html>
<title>Dialogs</title>
<button id=alert onclick="alert('Saved')">Alert</button>
<button id=confirm onclick="out.textContent = confirm('Delete?')">Confirm</button>
<button id=prompt onclick="out.textContent = prompt('Name?', 'Guest')">Prompt</button>
<button id=loop onclick="for (let i = 0; i < 100; i++) alert('again ' + i)">Loop</button>
<input id=file type=file multiple>
<p id=out></p>
"""
private let fixtureBase = URL(string: "http://dialogs.test:8080/")!

@MainActor private func until(_ done: () -> Bool) async throws {
    for _ in 0..<100 where !done() { try await Task.sleep(for: .milliseconds(50)) }
}

@MainActor @Suite(.serialized) struct BrowserDialogTests {
    private func page() async throws -> (WKWebView, BrowserUIDelegate) {
        let ui = BrowserUIDelegate()
        let web = WebViewFactory.make()
        web.uiDelegate = ui
        web.loadHTMLString(fixture, baseURL: fixtureBase)
        try await until { !web.isLoading && web.title == "Dialogs" }
        #expect(web.title == "Dialogs")
        return (web, ui)
    }

    /// Starts a script that will block on a dialog, and returns once the dialog is up.
    private func run(_ script: String, in web: WKWebView, ui: BrowserUIDelegate) async throws -> (Task<String?, any Error>, WebDialog) {
        let task = Task { try await web.evaluateJavaScript(script) as? String }
        try await until { ui.current != nil }
        return (task, try #require(ui.current))
    }

    @Test func `alert shows the page's origin and waits for OK`() async throws {
        let (web, ui) = try await page()
        let (task, dialog) = try await run("alert('Saved'); 'after'", in: web, ui: ui)
        #expect(dialog.kind == .alert)
        #expect(dialog.message == "Saved")
        #expect(dialog.origin == "dialogs.test:8080")
        #expect(dialog.title == "The page at dialogs.test:8080 says:")
        #expect(!dialog.offersSuppression)
        dialog.accept()
        #expect(try await task.value == "after")
        #expect(ui.dialogs.isEmpty)
    }

    @Test func `confirm answers true for OK and false for Cancel`() async throws {
        let (web, ui) = try await page()
        let (accepted, first) = try await run("String(confirm('Delete?'))", in: web, ui: ui)
        #expect(first.kind == .confirm)
        first.accept()
        #expect(try await accepted.value == "true")

        let (dismissed, second) = try await run("String(confirm('Delete?'))", in: web, ui: ui)
        second.respond(.dismiss)
        #expect(try await dismissed.value == "false")
    }

    @Test func `prompt returns what was typed, or null`() async throws {
        let (web, ui) = try await page()
        let (typed, first) = try await run("String(prompt('Name?', 'Guest'))", in: web, ui: ui)
        #expect(first.kind == .prompt(defaultText: "Guest"))
        #expect(first.text == "Guest")
        first.text = "Ada"
        first.accept()
        #expect(try await typed.value == "Ada")

        let (cancelled, second) = try await run("String(prompt('Name?'))", in: web, ui: ui)
        second.respond(.dismiss)
        #expect(try await cancelled.value == "null")
    }

    @Test func `a dialog answered twice tells the page once`() {
        var answers: [WebDialog.Response] = []
        let dialog = WebDialog(kind: .confirm, message: "Sure?", origin: "a.test") { response, _ in answers.append(response) }
        #expect(dialog.respond(.accept(nil)))
        #expect(!dialog.respond(.dismiss))
        dialog.accept()
        #expect(answers == [.accept(nil)])
        #expect(dialog.isAnswered)
    }

    @Test func `closing the tab answers what the page is still asking`() async throws {
        let (web, ui) = try await page()
        let (task, dialog) = try await run("String(confirm('Leave?'))", in: web, ui: ui)
        ui.cancelAll()
        #expect(dialog.isAnswered)
        #expect(ui.dialogs.isEmpty)
        #expect(try await task.value == "false")
        // Answering after the page moved on changes nothing.
        #expect(!dialog.respond(.accept(nil)))
    }

    @Test func `a page that keeps opening dialogs can be stopped`() async throws {
        let (web, ui) = try await page()
        let (first, one) = try await run("alert('1'); 'one'", in: web, ui: ui)
        #expect(!one.offersSuppression)
        one.accept()
        _ = try await first.value

        let (second, two) = try await run("alert('2'); 'two'", in: web, ui: ui)
        #expect(two.offersSuppression)
        two.suppressesMore = true
        two.accept()
        _ = try await second.value

        // No dialog this time: the page is answered at once.
        let result = try await web.evaluateJavaScript("alert('3'); String(confirm('4')) + ' ' + String(prompt('5'))") as? String
        #expect(result == "false null")
        #expect(ui.dialogs.isEmpty)

        // A new page may ask again.
        ui.pageDidChange()
        let (third, again) = try await run("alert('6'); 'six'", in: web, ui: ui)
        #expect(!again.offersSuppression)
        again.accept()
        _ = try await third.value
    }

    @Test func `dialogs past the queue limit are cancelled at once`() {
        let ui = BrowserUIDelegate()
        var answers: [Int: WebDialog.Response] = [:]
        for index in 0...BrowserUIDelegate.queueLimit + 1 {
            ui.enqueue(.confirm, message: "\(index)", origin: "a.test") { answers[index] = $0 }
        }
        #expect(ui.dialogs.count == BrowserUIDelegate.queueLimit + 1)
        #expect(answers == [BrowserUIDelegate.queueLimit + 1: .dismiss])
        ui.current?.accept()
        #expect(answers[0] == .accept(nil))
        #expect(ui.current?.message == "1")
        ui.cancelAll()
        #expect(answers.count == BrowserUIDelegate.queueLimit + 2)
        #expect(ui.dialogs.isEmpty)
    }

    @Test func `a file input asks for files and gets them`() async throws {
        let (web, ui) = try await page()
        var request: (([URL]?) -> Void)?
        ui.chooseFiles = { parameters, done in
            #expect(parameters.allowsMultipleSelection)
            request = done
        }
        _ = try await web.evaluateJavaScript("document.getElementById('file').click(); 1")
        try await until { request != nil }
        #expect(ui.isChoosingFiles)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-upload-\(UUID().uuidString).txt")
        try "hello".write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: file) }
        request?([file])
        #expect(!ui.isChoosingFiles)
        var count = 0
        for _ in 0..<40 where count == 0 {
            count = try await web.evaluateJavaScript("document.getElementById('file').files.length") as? Int ?? 0
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(count == 1)
        // A late second answer (the picker closing after the tab did) is ignored.
        request?(nil)
    }

    @Test func `origins read like Safari's`() {
        #expect(BrowserUIDelegate.origin(host: "www.example.com", scheme: "https", port: 443) == "example.com")
        #expect(BrowserUIDelegate.origin(host: "localhost", scheme: "http", port: 3000) == "localhost:3000")
        #expect(BrowserUIDelegate.origin(host: "", scheme: "data", port: 0) == "")
        let dialog = WebDialog(kind: .alert, message: "x", origin: "") { _, _ in }
        #expect(dialog.title == "This page says:")
    }
}

/// Browser tools stay usable while a page waits on a dialog: they report it instead of hanging.
@MainActor @Suite(.serialized) struct BrowserDialogAutomationTests {
    private func pane() throws -> (BrowserPaneViewController, NSWindow, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-dialogs-\(UUID().uuidString)")
        let folder = root.appendingPathComponent("app")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = ProjectStore(directory: root.appendingPathComponent("state"))
        let project = Project(url: folder)
        store.save(ProjectState(), for: project)
        let pane = BrowserPaneViewController(session: ProjectSession(project: project, store: store))
        let window = NSWindow(contentRect: NSRect(x: -7000, y: 0, width: 800, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentViewController = pane
        window.orderFront(nil)
        return (pane, window, root)
    }

    private func fixtureTab(_ pane: BrowserPaneViewController) async throws -> BrowserTab {
        let tab = try #require(pane.selectedTab)
        tab.webView.loadHTMLString(fixture, baseURL: fixtureBase)
        try await until { !tab.isLoading && tab.title == "Dialogs" }
        return tab
    }

    @Test func `browser tools report a dialog and answer it`() async throws {
        let (pane, window, root) = try pane()
        defer { window.close(); try? FileManager.default.removeItem(at: root) }
        let automation = BrowserAutomation(pane: pane)
        let tab = try await fixtureTab(pane)

        let started = Date.now
        await #expect(throws: BrowserAutomation.DialogOpen.self) {
            _ = try await automation.run(javaScript: "confirm('Delete?')", in: tab)
        }
        #expect(Date.now.timeIntervalSince(started) < 5)
        #expect(automation.describeTabs().contains("confirm dialog open"))
        // Anything else on the page says the same, at once.
        await #expect(throws: BrowserAutomation.DialogOpen.self) { _ = try await automation.pageText(tab) }

        #expect(try automation.answerDialog(accept: true, text: nil, in: tab).hasPrefix("Accepted the confirm dialog"))
        #expect(tab.ui.current == nil)
        #expect(try await automation.run(javaScript: "1 + 1", in: tab) == "2")

        // A click that opens a dialog did its job: it says so instead of failing.
        // (An off-screen window shows nothing to snapshot, so the ref is registered by hand.)
        _ = try await automation.snapshot(tab)
        _ = try await automation.evaluate("window.__vibex.refs.set('e99', document.getElementById('alert')); 1", in: tab)
        let reply = try await automation.click(ref: "e99", in: tab)
        #expect(reply.hasPrefix("clicked. The page at dialogs.test:8080 opened an alert dialog"))
        _ = try automation.answerDialog(accept: true, text: nil, in: tab)
        // The timer may fire before the script's result is back; either way the tool returns.
        _ = try? await automation.run(javaScript: "setTimeout(() => document.getElementById('prompt').click(), 0); 0", in: tab)
        try await until { tab.ui.current != nil }
        #expect(try automation.answerDialog(accept: true, text: "Ada", in: tab).hasPrefix("Accepted the prompt dialog"))
        #expect(try await automation.run(javaScript: "document.getElementById('out').textContent", in: tab) == "\"Ada\"")
        #expect(throws: ToolError.self) { try automation.answerDialog(accept: true, text: nil, in: tab) }
    }

    @Test func `the selected tab's dialog is drawn, and closing the tab answers it`() async throws {
        let (pane, window, root) = try pane()
        defer { window.close(); try? FileManager.default.removeItem(at: root) }
        let tab = try await fixtureTab(pane)
        let task = Task { try await tab.webView.evaluateJavaScript("String(confirm('Leave?'))") as? String }
        try await until { tab.ui.current != nil }
        try await Task.sleep(for: .milliseconds(100))
        let host = pane.view.subviews.first { $0 is NSHostingView<WebDialogView> }
        #expect(host?.isHidden == false)
        pane.close(tab.id)
        #expect(try await task.value == "false")
    }

    @Test func `window.open opens a tab that window.close closes`() async throws {
        let (pane, window, root) = try pane()
        defer { window.close(); try? FileManager.default.removeItem(at: root) }
        let tab = try await fixtureTab(pane)
        let opened = try await tab.webView.evaluateJavaScript("window.popup = window.open('about:blank', '_blank'); String(window.popup !== null)") as? String
        #expect(opened == "true")
        try await until { pane.tabs.count == 2 }
        #expect(pane.tabs.count == 2)
        let popup = try #require(pane.tabs.last)
        #expect(pane.selectedTab === popup)
        _ = try await tab.webView.evaluateJavaScript("window.popup.close(); 1")
        try await until { pane.tabs.count == 1 }
        #expect(pane.tabs.map(\.id) == [tab.id])
    }
}
