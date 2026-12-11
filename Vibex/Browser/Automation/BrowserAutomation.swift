import AppKit
import Foundation
import WebKit

/// What the browser tools call. Thin, main-actor, and tab-addressed.
final class BrowserAutomation {
    private let pane: BrowserPaneViewController

    init(pane: BrowserPaneViewController) {
        self.pane = pane
    }

    func tab(_ number: Int?) throws -> BrowserTab {
        if let number {
            guard let tab = pane.tabs.first(where: { $0.number == number }) else { throw ToolError("no tab #\(number); call browser_tabs") }
            return tab
        }
        guard let tab = pane.selectedTab else { throw ToolError("no browser tab is open") }
        return tab
    }

    func describeTabs() -> String {
        pane.tabs.map { tab in
            let marker = tab.id == pane.selectedID ? "*" : " "
            let dialog = tab.ui.current.map { "  (\($0.kindName) dialog open; see browser_dialog)" } ?? ""
            return "\(marker) #\(tab.number)  \(tab.title)  \(tab.url?.absoluteString ?? "")\(tab.isAsleep ? "  (asleep; wakes when used)" : "")\(dialog)"
        }.joined(separator: "\n")
    }

    func newTab(url: URL?) -> BrowserTab {
        pane.openTab(url: url)
    }

    func close(_ tab: BrowserTab) { pane.close(tab.id) }
    func select(_ tab: BrowserTab) { pane.select(tab.id) }

    // MARK: - Dialogs

    /// A page that shows alert(), confirm() or prompt() stops running until it's answered, and so does
    /// any script WebKit is evaluating in it. Page work therefore races the tab's dialogs: when one
    /// opens, the tool returns at once and says so, and browser_dialog answers it. The script WebKit
    /// was running finishes in the background once the page resumes; its result is dropped.
    struct DialogOpen: Error, LocalizedError {
        let description: String
        var errorDescription: String? { description }
    }

    private final class Race<Value> {
        var result: Result<Value, any Error>?
        var continuation: CheckedContinuation<Void, Never>?

        func finish(_ result: Result<Value, any Error>) {
            guard self.result == nil else { return }
            self.result = result
            continuation?.resume()
            continuation = nil
        }
    }

    func racingDialogs<Value>(in tab: BrowserTab, _ work: @escaping () async throws -> Value) async throws -> Value {
        if let dialog = tab.ui.current { throw DialogOpen(description: dialog.automationDescription) }
        let race = Race<Value>()
        Task {
            do { race.finish(.success(try await work())) } catch { race.finish(.failure(error)) }
        }
        let watcher = Task {
            while !Task.isCancelled, race.result == nil {
                if let dialog = tab.ui.current {
                    race.finish(.failure(DialogOpen(description: dialog.automationDescription)))
                    return
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
        if race.result == nil {
            await withCheckedContinuation { race.continuation = $0 }
        }
        watcher.cancel()
        return try race.result!.get()
    }

    /// Answers the tab's open dialog, as the user would with OK or Cancel.
    func answerDialog(accept: Bool, text: String?, in tab: BrowserTab) throws -> String {
        guard let dialog = tab.ui.current else { throw ToolError("no dialog is open in tab #\(tab.number)") }
        if accept {
            if let text, case .prompt = dialog.kind { dialog.text = text }
            dialog.accept()
        } else {
            dialog.respond(.dismiss)
        }
        var reply = "\(accept ? "Accepted" : "Dismissed") the \(dialog.kindName) dialog\(dialog.message.isEmpty ? "" : " “\(dialog.message.prefix(200))”")."
        if let next = tab.ui.current { reply += " Another is open: " + next.automationDescription }
        return reply
    }

    /// Click, type and press did their part when the page opened a dialog in response: that is a
    /// result, not a failure.
    private func reportingDialog(_ action: String, _ work: () async throws -> String) async throws -> String {
        do {
            return try await work()
        } catch let open as DialogOpen {
            return "\(action). \(open.description)"
        }
    }

    // MARK: - Page interaction

    @discardableResult
    func evaluate(_ script: String, in tab: BrowserTab) async throws -> Any? {
        do {
            let web = tab.webView
            await tab.finishWaking()
            return try await racingDialogs(in: tab) { try await web.evaluateJavaScript(script) }
        } catch let open as DialogOpen {
            throw open
        } catch {
            throw ToolError("JavaScript failed: \(error.localizedDescription)")
        }
    }

    func snapshot(_ tab: BrowserTab) async throws -> String {
        _ = try await evaluate(SnapshotScript.actions, in: tab)
        let result = try await evaluate(SnapshotScript.source, in: tab)
        return result as? String ?? "(empty page)"
    }

    private func ensureActions(_ tab: BrowserTab) async throws {
        let ready = try await evaluate("Boolean(window.__vibex && window.__vibex.click)", in: tab) as? Bool ?? false
        if !ready { _ = try await evaluate(SnapshotScript.actions, in: tab) }
    }

    func click(ref: String, in tab: BrowserTab) async throws -> String {
        try await ensureActions(tab)
        let before = tab.url
        let result: String
        do {
            result = try await evaluate("window.__vibex.click(\(Self.literal(ref)))", in: tab) as? String ?? "clicked"
        } catch let open as DialogOpen {
            return "clicked. \(open.description)"
        }
        // Give a navigation a moment to start, then settle, so the reply says where the page is now.
        try? await Task.sleep(for: .milliseconds(250))
        if tab.isLoading || tab.url != before {
            return "\(result); now at \(try await waitForLoad(tab, timeout: 10))"
        }
        return result
    }

    func type(ref: String, text: String, submit: Bool, in tab: BrowserTab) async throws -> String {
        try await ensureActions(tab)
        return try await reportingDialog("typed") {
            try await evaluate("window.__vibex.type(\(Self.literal(ref)), \(Self.literal(text)), \(submit))", in: tab) as? String ?? "typed"
        }
    }

    func press(key: String, in tab: BrowserTab) async throws -> String {
        try await ensureActions(tab)
        return try await reportingDialog("pressed") {
            try await evaluate("window.__vibex.press(\(Self.literal(key)))", in: tab) as? String ?? "pressed"
        }
    }

    func scroll(ref: String?, dx: Double, dy: Double, in tab: BrowserTab) async throws -> String {
        try await ensureActions(tab)
        let refLiteral = ref.map(Self.literal) ?? "null"
        return try await evaluate("window.__vibex.scroll(\(refLiteral), \(dx), \(dy))", in: tab) as? String ?? "scrolled"
    }

    func pageText(_ tab: BrowserTab) async throws -> String {
        try await ensureActions(tab)
        return try await evaluate("window.__vibex.text()", in: tab) as? String ?? ""
    }

    /// Runs arbitrary JS, returning a JSON-ish string. Promises are awaited.
    /// Uses callAsyncJavaScript: evaluateJavaScript would hand back the Promise object itself,
    /// which WebKit rejects as "a result of an unsupported type".
    func run(javaScript: String, in tab: BrowserTab) async throws -> String {
        let body = """
        try {
            const value = await (async () => { return eval(\(Self.literal(javaScript))); })();
            if (value === undefined) return "undefined";
            try { return JSON.stringify(value, null, 1); } catch (e) { return String(value); }
        } catch (error) {
            return "Error: " + (error && (error.stack || error.message) || String(error));
        }
        """
        let result: Any?
        do {
            let web = tab.webView
            await tab.finishWaking()
            result = try await racingDialogs(in: tab) { try await web.callAsyncJavaScript(body, arguments: [:], in: nil, contentWorld: .page) }
        } catch let open as DialogOpen {
            throw open
        } catch {
            throw ToolError("JavaScript failed: \(error.localizedDescription)")
        }
        let text = result as? String ?? String(describing: result ?? "null")
        return String(text.prefix(60_000))
    }

    func goBack(_ tab: BrowserTab) async throws -> String {
        tab.goBack()
        return try await waitForLoad(tab, timeout: 10)
    }

    func goForward(_ tab: BrowserTab) async throws -> String {
        tab.goForward()
        return try await waitForLoad(tab, timeout: 10)
    }

    func reload(_ tab: BrowserTab, bypassingCache: Bool = false) async throws -> String {
        tab.reload(bypassingCache: bypassingCache)
        return try await waitForLoad(tab, timeout: 15)
    }

    func navigate(_ url: URL, in tab: BrowserTab) async throws -> String {
        tab.load(url)
        return try await waitForLoad(tab, timeout: 15)
    }

    /// Waits until the tab finishes loading (or the timeout passes), then reports where it is.
    func waitForLoad(_ tab: BrowserTab, timeout: Double) async throws -> String {
        let deadline = Date().addingTimeInterval(timeout)
        try? await Task.sleep(for: .milliseconds(150))
        while tab.isLoading, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(100))
        }
        return "\(tab.title) — \(tab.url?.absoluteString ?? "")"
    }

    func wait(ms: Int?, selector: String?, text: String?, in tab: BrowserTab, timeout: Double) async throws -> String {
        if let ms { try? await Task.sleep(for: .milliseconds(ms)) }
        guard selector != nil || text != nil else { return "waited" }
        let deadline = Date().addingTimeInterval(timeout)
        let probe: String
        if let selector {
            probe = "Boolean(document.querySelector(\(Self.literal(selector))))"
        } else {
            probe = "(document.body && document.body.innerText || '').includes(\(Self.literal(text ?? "")))"
        }
        while Date() < deadline {
            if try await evaluate(probe, in: tab) as? Bool ?? false { return "found" }
            try? await Task.sleep(for: .milliseconds(200))
        }
        throw ToolError("timed out waiting for \(selector ?? text ?? "")")
    }

    func screenshot(_ tab: BrowserTab, maxWidth: Int) async throws -> Data {
        try await screenshotImage(tab, maxWidth: maxWidth)
    }

    private func screenshotImage(_ tab: BrowserTab, maxWidth: Int) async throws -> Data {
        let configuration = WKSnapshotConfiguration()
        configuration.afterScreenUpdates = true
        let image: NSImage
        do {
            let web = tab.webView
            await tab.finishWaking()
            image = try await racingDialogs(in: tab) { try await web.takeSnapshot(configuration: configuration) }
        } catch let open as DialogOpen {
            throw open
        } catch {
            throw ToolError("snapshot failed: \(error.localizedDescription)")
        }
        return try ImageEncoding.jpeg(from: image, maxWidth: maxWidth)
    }

    static func literal(_ string: String) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: [string])) ?? Data("[\"\"]".utf8)
        let array = String(decoding: data, as: UTF8.self)
        return String(array.dropFirst().dropLast())
    }
}

/// Screenshot encoding with downscaling, shared by browser and simulator tools. JPEG keeps the
/// payload small; the model reads pixels, not bytes.
enum ImageEncoding {
    static func jpeg(from image: NSImage, maxWidth: Int, quality: Double = 0.8) throws -> Data {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { throw ToolError("could not read image") }
        return try jpeg(from: cgImage, maxWidth: maxWidth, quality: quality)
    }

    static func jpeg(from cgImage: CGImage, maxWidth: Int, quality: Double = 0.8) throws -> Data {
        let rep = NSBitmapImageRep(cgImage: try scaled(cgImage, maxWidth: maxWidth))
        guard let data = rep.representation(using: .jpeg, properties: [.compressionFactor: quality]) else { throw ToolError("could not encode JPEG") }
        return data
    }

    static func scaled(_ cgImage: CGImage, maxWidth: Int) throws -> CGImage {
        var output = cgImage
        if cgImage.width > maxWidth, maxWidth > 0 {
            let scale = Double(maxWidth) / Double(cgImage.width)
            let width = maxWidth
            let height = max(1, Int(Double(cgImage.height) * scale))
            guard let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { throw ToolError("could not scale image") }
            context.interpolationQuality = .high
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            guard let scaled = context.makeImage() else { throw ToolError("could not scale image") }
            output = scaled
        }
        return output
    }
}
