import Foundation

/// Checked access to private Objective-C objects (CoreSimulator, SimulatorKit, the accessibility
/// translator), whose shape can change with any Xcode or macOS release.
///
/// KVC on a key an object doesn't have raises NSUndefinedKeyException, and a selector it doesn't
/// implement raises "unrecognized selector"; either one aborts the app. Everything here checks first
/// and answers nil, so a changed framework turns into an error message instead of a crash.
nonisolated enum PrivateAPI {
    static func responds(_ object: AnyObject?, to selector: String) -> Bool {
        guard let object, !(object is NSNull) else { return false }
        return object.responds(to: NSSelectorFromString(selector))
    }

    /// `value(forKey:)`, or nil when the object has no getter named `key`.
    static func value(_ object: AnyObject?, _ key: String) -> Any? {
        guard let object, responds(object, to: key) else { return nil }
        let value = object.value(forKey: key)
        return value is NSNull ? nil : value
    }

    /// `setValue(_:forKey:)`; false, and nothing set, when the object has no setter for `key`.
    @discardableResult
    static func set(_ value: Any?, forKey key: String, on object: AnyObject?) -> Bool {
        guard let object, let first = key.first,
              responds(object, to: "set\(first.uppercased())\(key.dropFirst()):")
        else { return false }
        object.setValue(value, forKey: key)
        return true
    }

    /// Sends a selector whose arguments and result are objects, or nil if the object doesn't respond.
    /// Every argument not given is passed as nil, so an `error:` out-parameter gets NULL rather than
    /// whatever happened to be in the register. At most two arguments.
    static func send(_ object: AnyObject?, _ selectorName: String, _ arguments: AnyObject?...) -> AnyObject? {
        guard let object, responds(object, to: selectorName) else { return nil }
        let selector = NSSelectorFromString(selectorName)
        let arity = selectorName.filter { $0 == ":" }.count
        guard arity <= 2, arguments.count <= arity else { return nil }
        let a = arguments.first ?? nil
        let b = arguments.count > 1 ? arguments[1] : nil
        switch arity {
        case 0: return object.perform(selector)?.takeUnretainedValue()
        case 1: return object.perform(selector, with: a)?.takeUnretainedValue()
        default: return object.perform(selector, with: a, with: b)?.takeUnretainedValue()
        }
    }
}
