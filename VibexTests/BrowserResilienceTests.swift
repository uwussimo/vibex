import AppKit
import Foundation
import Testing
import WebKit
@testable import Vibex

@MainActor private func until(seconds: Double = 10, _ done: () -> Bool) async throws {
    let deadline = Date.now.addingTimeInterval(seconds)
    while !done(), Date.now < deadline { try await Task.sleep(for: .milliseconds(50)) }
}

/// A local dev server for the tests: `/` is a page whose title comes from `/app.js`, which counts
/// how often it was really served and may be cached for an hour; a conditional request gets 304, as
/// a dev server's would. `/file.zip` is an attachment.
private final class DevServer {
    let port: Int
    private let process = Process()

    private static let script = #"""
    import http.server, sys
    count = 0
    class H(http.server.BaseHTTPRequestHandler):
        def log_message(self, *a): pass
        def do_GET(self):
            global count
            if self.path == "/app.js":
                if self.headers.get("If-None-Match") or self.headers.get("If-Modified-Since"):
                    self.send_response(304); self.end_headers(); return
                count += 1
                body = ("document.title = 'build %d';" % count).encode()
                self.send_response(200)
                self.send_header("Content-Type", "text/javascript")
                self.send_header("Cache-Control", "max-age=3600")
                self.send_header("ETag", '"v%d"' % count)
            elif self.path == "/file.zip":
                body = b"PK\x05\x06" + b"\x00" * 18
                self.send_response(200)
                self.send_header("Content-Type", "application/zip")
                self.send_header("Content-Disposition", 'attachment; filename="build.zip"')
            else:
                body = b"<!doctype html><title>loading</title><script src='/app.js'></script>"
                self.send_response(200)
                self.send_header("Content-Type", "text/html")
                self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
    # Ends with the test host, even when it's quit mid-run and never gets to stop this.
    import os, threading, time
    parent = os.getppid()
    def watch():
        while os.getppid() == parent: time.sleep(1)
        os._exit(0)
    threading.Thread(target=watch, daemon=True).start()
    http.server.HTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
    """#

    init(port: Int) throws {
        self.port = port
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-devserver-\(UUID().uuidString).py")
        try Self.script.write(to: file, atomically: true, encoding: .utf8)
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-I", file.path, String(port)]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
    }

    func waitUntilUp() async throws {
        for _ in 0..<100 {
            if (try? await URLSession.shared.data(from: URL(string: "http://127.0.0.1:\(port)/")!)) != nil { return }
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    deinit { process.terminate() }
}

private func freePort() -> Int {
    let fd = socket(AF_INET, SOCK_STREAM, 0)
    defer { close(fd) }
    var address = sockaddr_in()
    address.sin_family = sa_family_t(AF_INET)
    address.sin_addr.s_addr = inet_addr("127.0.0.1")
    address.sin_port = 0
    var length = socklen_t(MemoryLayout<sockaddr_in>.size)
    _ = withUnsafePointer(to: &address) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, length) } }
    _ = withUnsafeMutablePointer(to: &address) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &length) } }
    return Int(UInt16(bigEndian: address.sin_port))
}

@Suite struct BrowserResilienceUnitTests {
    @Test func `zoom steps through the levels and stops at the ends`() {
        #expect(BrowserTab.zoomLevel(from: 1, step: 1) == 1.1)
        #expect(BrowserTab.zoomLevel(from: 1, step: -1) == 0.9)
        #expect(BrowserTab.zoomLevel(from: 1.5, step: 0) == 1)
        #expect(BrowserTab.zoomLevel(from: 3, step: 1) == 3)
        #expect(BrowserTab.zoomLevel(from: 0.5, step: -1) == 0.5)
    }

    @Test func `a download never overwrites and never leaves the folder`() {
        let folder = URL(fileURLWithPath: "/tmp/downloads")
        let taken: Set<String> = ["/tmp/downloads/build.zip", "/tmp/downloads/build 2.zip"]
        let exists = { (url: URL) in taken.contains(url.path) }
        #expect(BrowserDownloads.uniqueURL(for: "build.zip", in: folder, exists: exists).lastPathComponent == "build 3.zip")
        #expect(BrowserDownloads.uniqueURL(for: "../../etc/passwd", in: folder, exists: exists).path == "/tmp/downloads/passwd")
        #expect(BrowserDownloads.uniqueURL(for: "  ", in: folder, exists: exists).lastPathComponent == "download")
        #expect(BrowserDownloads.uniqueURL(for: "README", in: folder) { $0.lastPathComponent == "README" }.lastPathComponent == "README 2")
    }

    @Test func `site data matches the site and its subdomains only`() {
        #expect(BrowserPaneViewController.record("localhost", matches: "localhost"))
        #expect(BrowserPaneViewController.record("google.com", matches: "www.google.com"))
        #expect(!BrowserPaneViewController.record("google.com", matches: "notgoogle.com"))
        #expect(!BrowserPaneViewController.record("example.com", matches: "localhost"))
    }

    @Test func `a dead dev server says so, and other failures say what happened`() {
        let refused = NSError(domain: NSURLErrorDomain, code: NSURLErrorCannotConnectToHost)
        #expect(BrowserErrorPage.content(for: refused, url: URL(string: "http://localhost:5173/app")!).title == "Nothing is running at localhost:5173")
        let offline = NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet)
        #expect(BrowserErrorPage.content(for: offline, url: URL(string: "https://acme.com")!).title == "You're offline")
        #expect(BrowserErrorPage.isIgnorable(NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled)))
        #expect(BrowserErrorPage.isIgnorable(NSError(domain: "WebKitErrorDomain", code: 102)))
        #expect(!BrowserErrorPage.isIgnorable(refused))
    }

    @Test func `the error page escapes what it shows`() {
        let html = BrowserErrorPage.html(.init(title: "<script>x</script>", message: "a & b"), url: URL(string: "http://x.test/?q=\"><img")!)
        #expect(!html.contains("<script>x"))
        #expect(html.contains("&lt;script&gt;"))
        #expect(html.contains("a &amp; b"))
        #expect(!html.contains("\"><img"))
    }
}

/// Real web views, a real local server.
@MainActor @Suite(.serialized) struct BrowserResilienceTests {
    private func pane(downloads: URL? = nil) throws -> (BrowserPaneViewController, NSWindow) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-browser-\(UUID().uuidString)")
        let folder = root.appendingPathComponent("app")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = ProjectStore(directory: root.appendingPathComponent("state"))
        let project = Project(url: folder)
        store.save(ProjectState(), for: project)
        let pane = BrowserPaneViewController(session: ProjectSession(project: project, store: store), downloadsFolder: downloads)
        let window = NSWindow(contentRect: NSRect(x: -7000, y: 0, width: 800, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentViewController = pane
        window.orderFront(nil)
        return (pane, window)
    }

    @Test func `a stopped dev server shows why, and reload brings the page once it runs`() async throws {
        let (pane, _) = try pane()
        let tab = try #require(pane.selectedTab)
        let port = freePort()
        let url = URL(string: "http://localhost:\(port)/")!
        tab.load(url)
        try await until { tab.failedURL != nil && !tab.isLoading && tab.title.hasPrefix("Nothing is running") }
        #expect(tab.title == "Nothing is running at localhost:\(port)")
        #expect(tab.url == url)
        #expect(tab.console.contains { $0.level == "error" && $0.text.contains("localhost:\(port)") })

        let server = try DevServer(port: port)
        try await server.waitUntilUp()
        tab.reload()
        try await until { tab.title == "build 1" }
        #expect(tab.title == "build 1")
        #expect(tab.failedURL == nil)
    }

    @Test func `reloading a dev server's page fetches its scripts again`() async throws {
        let (pane, _) = try pane()
        let tab = try #require(pane.selectedTab)
        let port = freePort()
        let server = try DevServer(port: port)
        try await server.waitUntilUp()
        tab.load(URL(string: "http://127.0.0.1:\(port)/")!)
        try await until { tab.title == "build 1" }
        #expect(tab.title == "build 1")
        tab.reload()
        try await until { tab.title == "build 2" }
        #expect(tab.title == "build 2", "a cached app.js would leave it at build 1")
    }

    @Test func `a crashed page reloads by itself`() async throws {
        let (pane, _) = try pane()
        let tab = try #require(pane.selectedTab)
        let port = freePort()
        let server = try DevServer(port: port)
        try await server.waitUntilUp()
        tab.load(URL(string: "http://127.0.0.1:\(port)/")!)
        try await until { tab.title == "build 1" }
        // Killed from outside, as a crash or a memory kill would end it. (WebKit's own
        // _killWebContentProcess doesn't count: it doesn't report exits the app asked for.)
        let pid = try #require(tab.webView.value(forKey: "_webProcessIdentifier") as? Int32)
        #expect(pid > 0)
        kill(pid, SIGKILL)
        // Back in a new web process, with the page running again (not a blank or frozen view).
        func newProcess() -> Int32? {
            (tab.webView.value(forKey: "_webProcessIdentifier") as? Int32).flatMap { $0 > 0 && $0 != pid ? $0 : nil }
        }
        try await until { newProcess() != nil && !tab.isLoading }
        #expect(newProcess() != nil)
        let title = try await tab.webView.evaluateJavaScript("document.title") as? String
        #expect(title?.hasPrefix("build ") == true)
        #expect(tab.console.contains { $0.text.contains("web process ended") })
    }

    @Test func `an attachment is saved to the downloads folder`() async throws {
        let downloads = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-downloads-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: downloads, withIntermediateDirectories: true)
        let (pane, _) = try pane(downloads: downloads)
        let tab = try #require(pane.selectedTab)
        let port = freePort()
        let server = try DevServer(port: port)
        try await server.waitUntilUp()
        tab.load(URL(string: "http://127.0.0.1:\(port)/file.zip")!)
        let file = downloads.appendingPathComponent("build.zip")
        try await until { FileManager.default.fileExists(atPath: file.path) && !tab.isLoading }
        #expect(FileManager.default.fileExists(atPath: file.path))
        #expect(tab.failedURL == nil, "a download is not a failed load")
    }
}
