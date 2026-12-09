import Foundation
import Observation

/// Features that work but aren't finished, each behind its own switch in Settings › General ›
/// Beta Features. All off by default; a feature that is off appears nowhere: not in the activity bar,
/// the menus, the command palette, saved tabs, or the MCP tool list.
@Observable
final class BetaFeatures {
    static let shared = BetaFeatures()
    /// Posted when a switch changes, for AppKit parts (menus, open tabs) that don't observe.
    static let changed = Notification.Name("Vibex.betaFeaturesChanged")

    /// Where the switches live, for messages that send the user there.
    static var settingsPath: String { "Settings › General › Beta Features" }

    enum Key {
        static let qa = "beta.qa"
    }

    @ObservationIgnored private let store: UserDefaults

    /// QA: Claude tests the app on several simulators at once.
    var qa: Bool {
        didSet {
            guard qa != oldValue else { return }
            store.set(qa, forKey: Key.qa)
            NotificationCenter.default.post(name: Self.changed, object: self)
        }
    }

    init(store: UserDefaults = .standard) {
        self.store = store
        qa = store.bool(forKey: Key.qa)
    }

    /// Why the QA tools can't run right now, or nil when they can. Read by Claude, so not localized.
    var qaUnavailableReason: String? {
        qa ? nil : "QA is a beta feature and is turned off. Ask the user to turn it on in Vibex \(Self.settingsPath) › QA."
    }

    /// The editor tab to bring back from a saved session: a beta feature's tab only while it is on.
    func restorableEditorTab(_ saved: String?) -> String? {
        saved == "qa" && !qa ? nil : saved
    }
}
