import AppKit
import os
import WebKit

/// One question a page asked: alert(), confirm(), prompt() or a camera/microphone request.
/// WebKit holds the page's script until it's answered, so the answer is given exactly once: by the
/// user, by browser automation, or by the tab closing or navigating away. Later answers are ignored.
@Observable
final class WebDialog: Identifiable {
    enum Kind: Equatable {
        case alert
        case confirm
        case prompt(defaultText: String)
        /// The page wants the camera, the microphone or both.
        case permission(WKMediaCaptureType)
    }

    enum Response: Equatable {
        /// OK or Allow. For a prompt, carries the text typed.
        case accept(String?)
        /// Cancel or Don't Allow, and what an unanswered dialog gets when its page goes away.
        case dismiss
    }

    let id = UUID()
    let kind: Kind
    let message: String
    /// "example.com", "localhost:3000", or empty for pages without a host (data:, about:, files).
    let origin: String
    /// The page keeps opening dialogs: the user may stop it.
    let offersSuppression: Bool
    /// The prompt's text field.
    var text: String
    /// "Don't allow more dialogs from this page" is checked.
    var suppressesMore = false
    private(set) var response: Response?

    @ObservationIgnored private var completion: ((Response, Bool) -> Void)?

    init(kind: Kind, message: String, origin: String, offersSuppression: Bool = false, completion: @escaping (Response, Bool) -> Void) {
        self.kind = kind
        self.message = message
        self.origin = origin
        self.offersSuppression = offersSuppression
        self.completion = completion
        if case .prompt(let defaultText) = kind { text = defaultText } else { text = "" }
    }

    var isAnswered: Bool { response != nil }

    /// Answers the page. Returns false if it was already answered.
    @discardableResult
    func respond(_ response: Response) -> Bool {
        guard let completion else { return false }
        self.completion = nil
        self.response = response
        completion(response, offersSuppression && suppressesMore)
        return true
    }

    /// Answers with what the user typed: OK sends the prompt's text field.
    func accept() {
        if case .prompt = kind { respond(.accept(text)) } else { respond(.accept(nil)) }
    }

    /// The title line: who is asking, the way Safari puts it.
    var title: String {
        switch kind {
        case .permission(let type):
            if origin.isEmpty {
                return switch type {
                case .camera: String(localized: "Allow this page to use your camera?")
                case .microphone: String(localized: "Allow this page to use your microphone?")
                default: String(localized: "Allow this page to use your camera and microphone?")
                }
            }
            return switch type {
            case .camera: String(localized: "Allow \(origin) to use your camera?")
            case .microphone: String(localized: "Allow \(origin) to use your microphone?")
            default: String(localized: "Allow \(origin) to use your camera and microphone?")
            }
        default:
            return origin.isEmpty ? String(localized: "This page says:") : String(localized: "The page at \(origin) says:")
        }
    }

    /// The kind in plain words, for browser automation.
    var kindName: String {
        switch kind {
        case .alert: "alert"
        case .confirm: "confirm"
        case .prompt: "prompt"
        case .permission(let type):
            switch type {
            case .camera: "camera permission"
            case .microphone: "microphone permission"
            default: "camera and microphone permission"
            }
        }
    }

    /// What browser automation is told while this dialog holds the page.
    var automationDescription: String {
        let article = kindName.hasPrefix("a") ? "an" : "a"
        var text = "The page\(origin.isEmpty ? "" : " at \(origin)") opened \(article) \(kindName) dialog"
        if !message.isEmpty { text += ": “\(message.prefix(500))”" }
        if case .prompt(let defaultText) = kind, !defaultText.isEmpty { text += " (default text “\(defaultText.prefix(200))”)" }
        return text + ". The page is paused until it's answered: call browser_dialog with action accept or dismiss (and text for a prompt)."
    }
}

/// The browser tab's WKUIDelegate. Without one, WebKit silently answers every alert, confirm and
/// prompt itself (confirm is false, prompt is null), opens no windows and offers no file picker.
/// Each tab owns one, and every web view the tab makes gets it, so tabs restored asleep, woken tabs
/// and popups all show their dialogs.
///
/// Dialogs wait in `dialogs`, first one showing; the pane draws it over that tab's page.
@Observable
final class BrowserUIDelegate: NSObject {
    /// Unanswered dialogs, oldest first. Only the first is on screen.
    private(set) var dialogs: [WebDialog] = []
    var current: WebDialog? { dialogs.first }
    /// The page is waiting for the user to pick files.
    private(set) var isChoosingFiles = false

    /// A page opened a window (window.open, target=_blank). Returns the web view to load it in,
    /// built with exactly that configuration, or nil to refuse.
    @ObservationIgnored var openWindow: (WKWebViewConfiguration, WKNavigationAction) -> WKWebView? = { _, _ in nil }
    /// The page called window.close() on a window it opened.
    @ObservationIgnored var closeWindow: () -> Void = {}
    /// Shows a file picker for <input type=file>; calls back once with the files, or nil.
    /// Tests replace this; nil shows an open panel on the page's window.
    @ObservationIgnored var chooseFiles: ((WKOpenPanelParameters, @escaping ([URL]?) -> Void) -> Void)?

    /// Dialogs waiting behind the one on screen; past this, the page is answered "Cancel" at once.
    static let queueLimit = 3
    /// From this many dialogs on one page, each offers to stop the page making more.
    static let suppressionThreshold = 2

    @ObservationIgnored private var dialogCounts: [String: Int] = [:]
    @ObservationIgnored private var suppressedOrigins: Set<String> = []
    /// Camera and microphone answers, per origin and type, for as long as the tab lives.
    @ObservationIgnored private var permissions: [String: WKPermissionDecision] = [:]
    @ObservationIgnored private var fileCompletion: (([URL]?) -> Void)?
    @ObservationIgnored private weak var openPanel: NSOpenPanel?
    /// Answers given while cancelling aren't the user's, so they aren't remembered.
    @ObservationIgnored private var isCancelling = false

    // MARK: - Dialogs

    /// Queues a dialog, or answers it straight away when the page has been stopped or is flooding.
    /// The completion runs exactly once.
    @discardableResult
    func enqueue(_ kind: WebDialog.Kind, message: String, origin: String, completion: @escaping (WebDialog.Response) -> Void) -> WebDialog? {
        let isPermission = if case .permission = kind { true } else { false }
        if !isPermission, suppressedOrigins.contains(origin) {
            completion(.dismiss)
            return nil
        }
        guard dialogs.count <= Self.queueLimit else {
            Log.browser.info("dialog dropped: \(self.dialogs.count, privacy: .public) already waiting")
            completion(.dismiss)
            return nil
        }
        var offers = false
        if !isPermission {
            dialogCounts[origin, default: 0] += 1
            offers = dialogCounts[origin, default: 0] >= Self.suppressionThreshold
        }
        let dialog = WebDialog(kind: kind, message: message, origin: origin, offersSuppression: offers) { [weak self] response, suppress in
            if suppress { self?.suppressedOrigins.insert(origin) }
            completion(response)
            self?.dialogs.removeAll { $0.isAnswered }
        }
        dialogs.append(dialog)
        return dialog
    }

    /// The tab is closing, sleeping or leaving the page: every question still open gets "Cancel",
    /// and a file picker still open is closed, so WebKit is never left waiting.
    func cancelAll() {
        isCancelling = true
        defer { isCancelling = false }
        for dialog in dialogs { dialog.respond(.dismiss) }
        dialogs = []
        finishChoosingFiles(nil)
    }

    /// A new document: its dialogs start counting from zero and may be shown again.
    func pageDidChange() {
        cancelAll()
        dialogCounts = [:]
        suppressedOrigins = []
    }

    // MARK: - Files

    private func finishChoosingFiles(_ urls: [URL]?) {
        guard let fileCompletion else { return }
        self.fileCompletion = nil
        isChoosingFiles = false
        openPanel?.cancel(nil)
        openPanel = nil
        fileCompletion(urls)
    }

    private func runOpenPanel(_ parameters: WKOpenPanelParameters, in webView: WKWebView, completion: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.prompt = String(localized: "Choose")
        openPanel = panel
        if let window = webView.window {
            panel.beginSheetModal(for: window) { result in
                completion(result == .OK ? panel.urls : nil)
            }
        } else {
            completion(panel.runModal() == .OK ? panel.urls : nil)
        }
    }

    // MARK: - Origins

    static func origin(of frame: WKFrameInfo) -> String {
        origin(host: frame.securityOrigin.host, scheme: frame.securityOrigin.protocol, port: frame.securityOrigin.port)
    }

    /// "example.com", with the port when it isn't the scheme's own, and without "www.".
    nonisolated static func origin(host: String, scheme: String, port: Int) -> String {
        guard !host.isEmpty else { return "" }
        var text = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        let defaultPort = scheme == "https" ? 443 : scheme == "http" ? 80 : 0
        if port != 0, port != defaultPort { text += ":\(port)" }
        return text
    }
}

extension BrowserUIDelegate: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable () -> Void
    ) {
        enqueue(.alert, message: message, origin: Self.origin(of: frame)) { _ in completionHandler() }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable (Bool) -> Void
    ) {
        enqueue(.confirm, message: message, origin: Self.origin(of: frame)) { response in
            completionHandler(response != .dismiss)
        }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable (String?) -> Void
    ) {
        enqueue(.prompt(defaultText: defaultText ?? ""), message: prompt, origin: Self.origin(of: frame)) { response in
            if case .accept(let text) = response { completionHandler(text ?? "") } else { completionHandler(nil) }
        }
    }

    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void
    ) {
        let site = Self.origin(host: origin.host, scheme: origin.protocol, port: origin.port)
        let key = "\(origin.protocol)://\(origin.host):\(origin.port)|\(type.rawValue)"
        if let decision = permissions[key] {
            decisionHandler(decision)
            return
        }
        enqueue(.permission(type), message: "", origin: site) { [weak self] response in
            let decision: WKPermissionDecision = response == .dismiss ? .deny : .grant
            // Remember the user's answer; a request cancelled by leaving the page asks again next time.
            if let self, !isCancelling { permissions[key] = decision }
            decisionHandler(decision)
        }
    }

    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable ([URL]?) -> Void
    ) {
        // One picker at a time; a second request while one is open is a no.
        guard fileCompletion == nil else {
            completionHandler(nil)
            return
        }
        fileCompletion = { completionHandler($0) }
        isChoosingFiles = true
        let done: ([URL]?) -> Void = { [weak self] urls in self?.finishChoosingFiles(urls) }
        if let chooseFiles { chooseFiles(parameters, done) } else { runOpenPanel(parameters, in: webView, completion: done) }
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        openWindow(configuration, navigationAction)
    }

    func webViewDidClose(_ webView: WKWebView) {
        closeWindow()
    }
}
