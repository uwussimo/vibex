import AppKit

/// The language Vibex shows itself in. "Same as Mac" follows System Settings; any other choice is
/// Vibex's own `AppleLanguages`, the setting macOS writes for one app in Language & Region, so the
/// two stay in step. Strings are read once at launch, so a change applies after a relaunch.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system = ""
    case english = "en"
    case russian = "ru"
    case uzbek = "uz"
    case spanish = "es"
    case chinese = "zh-Hans"

    var id: String { rawValue }

    /// Each language in its own name, so whoever needs it can find it.
    var title: String {
        switch self {
        case .system: String(localized: "Same as Mac (\(AppLanguage.mac.title))")
        case .english: "English"
        case .russian: "Русский"
        case .uzbek: "Oʻzbekcha"
        case .spanish: "Español"
        case .chinese: "简体中文"
        }
    }

    private static let key = "AppleLanguages"

    /// The choice saved for Vibex alone (not the Mac-wide list every app inherits).
    static var current: AppLanguage {
        get {
            let domain = Bundle.main.bundleIdentifier.flatMap { UserDefaults.standard.persistentDomain(forName: $0) }
            guard let first = (domain?[key] as? [String])?.first else { return .system }
            return allCases.first { $0 != .system && (first == $0.rawValue || first.hasPrefix($0.rawValue + "-")) } ?? .system
        }
        set {
            if newValue == .system {
                UserDefaults.standard.removeObject(forKey: key)
            } else {
                UserDefaults.standard.set([newValue.rawValue], forKey: key)
            }
        }
    }

    /// What "Same as Mac" resolves to: the first of the Mac's languages Vibex has, otherwise English.
    /// Reads the Mac-wide list, so Vibex's own choice doesn't colour it.
    static var mac: AppLanguage {
        let preferences = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?[key] as? [String]
            ?? Locale.preferredLanguages
        return resolve(preferences)
    }

    /// The language Vibex shows for a list of preferred languages, as macOS picks it.
    static func resolve(_ preferences: [String]) -> AppLanguage {
        let ours = allCases.filter { $0 != .system }.map(\.rawValue)
        let code = Bundle.preferredLocalizations(from: ours, forPreferences: preferences).first ?? "en"
        return allCases.first { $0 != .system && $0.rawValue == code } ?? .english
    }

    /// The language this launch is actually showing.
    static var showing: AppLanguage {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return allCases.first { $0 != .system && $0.rawValue == code } ?? .english
    }

    /// Quits and opens Vibex again once this process is gone, so the new language loads.
    static func relaunch() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "while /bin/kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; /usr/bin/open \"$0\"",
                             Bundle.main.bundlePath, String(ProcessInfo.processInfo.processIdentifier)]
        try? process.run()
        NSApp.terminate(nil)
    }
}
