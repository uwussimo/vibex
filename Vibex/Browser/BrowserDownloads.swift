import AppKit
import os
import WebKit

/// Saves what the browser can't show (a zip, a PDF sent as an attachment, a build) to ~/Downloads,
/// under a name that doesn't overwrite anything, and says so when it's there.
final class BrowserDownloads: NSObject, WKDownloadDelegate {
    /// Called when a download finishes (with its file) or fails (with nil).
    var onFinish: (_ name: String, _ file: URL?) -> Void = { _, _ in }

    private var destinations: [ObjectIdentifier: URL] = [:]
    private let folder: URL

    init(folder: URL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")) {
        self.folder = folder
    }

    func track(_ download: WKDownload) {
        download.delegate = self
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String) async -> URL? {
        let destination = Self.uniqueURL(for: suggestedFilename, in: folder)
        destinations[ObjectIdentifier(download)] = destination
        Log.browser.info("downloading \(destination.lastPathComponent, privacy: .public)")
        return destination
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let file = destinations.removeValue(forKey: ObjectIdentifier(download)) else { return }
        // Bounces the Downloads stack in the Dock, as Safari does.
        DistributedNotificationCenter.default().post(name: .init("com.apple.DownloadFileFinished"), object: file.path)
        onFinish(file.lastPathComponent, file)
    }

    func download(_ download: WKDownload, didFailWithError error: any Error, resumeData: Data?) {
        let file = destinations.removeValue(forKey: ObjectIdentifier(download))
        Log.browser.error("download failed: \(error.localizedDescription, privacy: .public)")
        onFinish(file?.lastPathComponent ?? download.originalRequest?.url?.lastPathComponent ?? "", nil)
    }

    /// "report.pdf", then "report 2.pdf", "report 3.pdf"… A name with a path in it keeps only its last part.
    nonisolated static func uniqueURL(for suggested: String, in folder: URL, exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }) -> URL {
        let clean = (suggested as NSString).lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = clean.isEmpty || clean == "." || clean == ".." ? "download" : clean
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var candidate = folder.appendingPathComponent(name)
        var number = 2
        while exists(candidate) {
            candidate = folder.appendingPathComponent(ext.isEmpty ? "\(base) \(number)" : "\(base) \(number).\(ext)")
            number += 1
        }
        return candidate
    }
}
