import Foundation

/// The page a tab shows when a page couldn't load, or its web process kept crashing, instead of a
/// blank or stale view. "Try Again" is a plain link to the page, so it is a real new load.
nonisolated enum BrowserErrorPage {
    struct Content: Equatable {
        let title: String
        let message: String
    }

    /// Errors that aren't failures: a load the user replaced, or one that became a download.
    static func isIgnorable(_ error: any Error) -> Bool {
        let error = error as NSError
        if error.domain == NSURLErrorDomain, error.code == NSURLErrorCancelled { return true }
        // WebKitErrorFrameLoadInterruptedByPolicyChange (a download) and PlugInWillHandleLoad.
        if error.domain == "WebKitErrorDomain", [102, 204].contains(error.code) { return true }
        return false
    }

    static func content(for error: any Error, url: URL) -> Content {
        let error = error as NSError
        let host = url.host() ?? url.absoluteString
        let place = url.port.map { "\(host):\($0)" } ?? host
        let local = WebViewFactory.isLocal(place)
        if error.domain == NSURLErrorDomain {
            switch error.code {
            case NSURLErrorCannotConnectToHost where local, NSURLErrorNetworkConnectionLost where local:
                return Content(
                    title: String(localized: "Nothing is running at \(place)"),
                    message: String(localized: "Start the dev server, then try again.")
                )
            case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed:
                return Content(title: String(localized: "Can't find \(host)"), message: String(localized: "Check the address, or your connection."))
            case NSURLErrorNotConnectedToInternet:
                return Content(title: String(localized: "You're offline"), message: String(localized: "Connect to the internet, then try again."))
            case NSURLErrorTimedOut:
                return Content(title: String(localized: "\(host) took too long to answer"), message: error.localizedDescription)
            case NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasBadDate,
                 NSURLErrorServerCertificateNotYetValid, NSURLErrorServerCertificateHasUnknownRoot, NSURLErrorClientCertificateRejected:
                return Content(title: String(localized: "Can't open \(host) securely"), message: error.localizedDescription)
            default:
                break
            }
        }
        return Content(title: String(localized: "Can't open \(host)"), message: error.localizedDescription)
    }

    /// After the page's web process ended several times in a row.
    static func crashed(url: URL) -> Content {
        Content(
            title: String(localized: "This page keeps crashing"),
            message: String(localized: "Its web process ended several times in a row, often from running out of memory. Check the console, then try again.")
        )
    }

    static func html(_ content: Content, url: URL) -> String {
        let retry = String(localized: "Try Again")
        return """
        <!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">
        <title>\(escape(content.title))</title>
        <style>
        :root { color-scheme: light dark; }
        body { margin: 0; min-height: 100vh; display: flex; align-items: center; justify-content: center;
               font: 14px/1.5 -apple-system, system-ui, sans-serif; background: Canvas; color: CanvasText; }
        main { max-width: 440px; padding: 32px; }
        h1 { font-size: 20px; font-weight: 600; margin: 0 0 8px; }
        p { margin: 0 0 20px; opacity: .7; }
        code { font: 12px ui-monospace, monospace; opacity: .55; display: block; margin-bottom: 20px; word-break: break-all; }
        a { display: inline-block; padding: 7px 16px; border-radius: 6px; background: AccentColor; color: white;
            text-decoration: none; font-weight: 500; }
        </style></head><body><main>
        <h1>\(escape(content.title))</h1>
        <p>\(escape(content.message))</p>
        <code>\(escape(url.absoluteString))</code>
        <a href="\(escape(url.absoluteString))">\(escape(retry))</a>
        </main></body></html>
        """
    }

    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }
}
