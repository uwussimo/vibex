import CryptoKit
import Foundation

/// A folder opened in Vibex. Identified by a stable hash of its standardized path.
nonisolated struct Project: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let path: String

    init(url: URL) {
        let standardized = url.standardizedFileURL.resolvingSymlinksInPath().path
        path = standardized
        id = Self.identifier(for: standardized)
    }

    var url: URL { URL(fileURLWithPath: path, isDirectory: true) }
    var name: String { (path as NSString).lastPathComponent.isEmpty ? path : (path as NSString).lastPathComponent }

    /// `~/code/app` instead of `/Users/me/code/app`.
    var displayPath: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return path.hasPrefix(home) ? "~" + path.dropFirst(home.count) : path
    }

    var exists: Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    static func identifier(for path: String) -> String {
        let digest = SHA256.hash(data: Data(path.utf8))
        return digest.prefix(8).map { String(format: "%02x", $0) }.joined()
    }
}

/// Everything a project window remembers between launches.
nonisolated struct ProjectState: Codable, Equatable, Sendable {
    var terminalDirectories: [String] = []
    var browserTabURLs: [String] = []
    var browserSelectedTab = 0
    var deviceUDID: String?
    var layoutMode: String = LayoutMode.balanced.rawValue
    var manualWidths: [Double]?
    var lastOpened = Date()
    /// Optional so state saved by older versions still decodes.
    var sourceControlVisible: Bool?
    /// Which view the sidebar shows: "sourceControl" or "skills".
    var sidebarPanel: String?
    var sourceControlWidth: Double?
    /// The selected editor tab: "browser", "simulator" or "diff".
    var editorTab: String?
    /// The user closed every tab of the pane; it stays closed until reopened from the activity bar.
    var terminalClosed: Bool?
    /// The Design tab's conversation, to resume.
    var designSession: String?
    /// The QA tab's conversation, to resume.
    var qaSession: String?
    var browserClosed: Bool?
    /// The simulators in the Devices tab, by UDID.
    var matrixDevices: [String]?
    /// Widths the user dragged panes to, by `PaneSizing.memoryKey` ("terminal", "editor",
    /// "simulator.1206x2622"…). A pane without one opens at its ideal width.
    var paneWidths: [String: Double]?
    /// The editor area on the left and the terminal on the right.
    var panesSwapped: Bool?

    var layout: LayoutMode {
        get { LayoutMode(rawValue: layoutMode) ?? .balanced }
        set { layoutMode = newValue.rawValue }
    }

    /// Remembered pane widths, seeded from the two columns' widths older versions saved.
    var rememberedPaneWidths: [String: CGFloat] {
        get {
            if let paneWidths { return paneWidths.mapValues { CGFloat($0) } }
            guard let columnWidths, columnWidths.total > 0 else { return [:] }
            return ["terminal": columnWidths.terminal, "editor": columnWidths.editor]
        }
        set { paneWidths = newValue.mapValues { Double($0) } }
    }

    /// Saved as [terminal, editor]; versions before 1.2 saved [terminal, simulator, browser].
    var columnWidths: ColumnWidths? {
        get {
            guard let manualWidths else { return nil }
            switch manualWidths.count {
            case 2: return ColumnWidths(terminal: manualWidths[0], editor: manualWidths[1])
            case 3: return ColumnWidths(terminal: manualWidths[0], editor: manualWidths[1] + manualWidths[2])
            default: return nil
            }
        }
        set {
            manualWidths = newValue.map { [Double($0.terminal), Double($0.editor)] }
        }
    }
}

