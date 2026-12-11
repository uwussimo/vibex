import AppKit
import Foundation
import Testing
@testable import Vibex

/// Stands in for a private framework object whose shape changed: one real key, nothing else.
private final class FakePrivateObject: NSObject {
    @objc var name: String? = "iPhone"
    @objc var nothing: AnyObject?

    @objc(pair:with:) func pair(_ first: AnyObject?, with second: AnyObject?) -> AnyObject? {
        (second == nil ? "second was nil" : "second was set") as NSString
    }
}

@Suite struct PrivateAPITests {
    @Test func `reading a key the object doesn't have answers nil instead of raising`() {
        let object = FakePrivateObject()
        #expect(PrivateAPI.value(object, "name") as? String == "iPhone")
        #expect(PrivateAPI.value(object, "mainScreenSize") == nil)
        #expect(PrivateAPI.value(object, "nothing") == nil)
        #expect(PrivateAPI.value(NSNull(), "mainScreenSize") == nil)
        #expect(PrivateAPI.value(nil, "name") == nil)
    }

    @Test func `setting a key the object doesn't have does nothing and says so`() {
        let object = FakePrivateObject()
        #expect(PrivateAPI.set("iPad", forKey: "name", on: object))
        #expect(object.name == "iPad")
        #expect(!PrivateAPI.set("token", forKey: "bridgeDelegateToken", on: object))
    }

    @Test func `missing arguments are sent as nil, never left to chance`() {
        let object = FakePrivateObject()
        // An `…:error:` selector given only its first argument must get NULL for the error pointer.
        #expect(PrivateAPI.send(object, "pair:with:", "x" as NSString) as? String == "second was nil")
        #expect(PrivateAPI.send(object, "pair:with:", "x" as NSString, "y" as NSString) as? String == "second was set")
        #expect(PrivateAPI.send(object, "sharedServiceContextForDeveloperDir:error:") == nil)
        #expect(PrivateAPI.send(object, "name", "extra" as NSString) == nil)
    }

    @Test func `a display without either callback API is reported, not used`() {
        #expect(SimulatorFramebuffer.missingSelector(in: FakePrivateObject())
            == "registerScreenCallbacksWithUUID:callbackQueue:frameCallback:surfacesChangedCallback:propertiesChangedCallback:")
    }

    @Test func `odd device-type sizes fall back to real ones`() {
        #expect(CoreSimulatorBridge.screenSize(NSValue(size: CGSize(width: 1206, height: 2622))) == CGSize(width: 1206, height: 2622))
        #expect(CoreSimulatorBridge.screenSize(NSValue(size: .zero)) == CGSize(width: 1179, height: 2556))
        #expect(CoreSimulatorBridge.screenSize(NSValue(size: CGSize(width: CGFloat.nan, height: 10))) == CGSize(width: 1179, height: 2556))
        #expect(CoreSimulatorBridge.screenSize("not a size") == CGSize(width: 1179, height: 2556))
        #expect(CoreSimulatorBridge.screenScale(NSNumber(value: Float(2))) == 2)
        #expect(CoreSimulatorBridge.screenScale(NSNumber(value: Double.infinity)) == 3)
        #expect(CoreSimulatorBridge.screenScale(nil) == 3)
    }
}

@Suite struct ShellTests {
    /// `waitUntilExit()` spun the run loop, so main-queue work ran inside the caller, and inside a
    /// `static let` initializer that crashed in dispatch_once when the work read the same static.
    @MainActor @Test func `waiting for a command runs nothing else on the main thread`() throws {
        var ranDuringWait = false
        DispatchQueue.main.async { ranDuringWait = true }
        _ = try Shell.run("/bin/sleep", ["0.2"])
        #expect(!ranDuringWait)
    }

    @Test(.timeLimit(.minutes(1))) func `a command that floods stderr doesn't deadlock`() throws {
        let data = try Shell.run("/bin/sh", ["-c", "head -c 300000 /dev/zero >&2; echo done"])
        #expect(String(decoding: data, as: UTF8.self) == "done\n")
    }

    @Test func `a failing command throws with its stderr`() {
        #expect {
            try Shell.run("/bin/sh", ["-c", "echo broken >&2; exit 3"])
        } throws: { error in
            guard case let ShellError.failed(_, status, message) = error else { return false }
            return status == 3 && message.contains("broken")
        }
    }
}

@Suite struct SafeNumberTests {
    @Test func `saturating conversion never traps`() {
        #expect(Int(saturating: 12.7) == 12)
        #expect(Int(saturating: -3.2) == -3)
        #expect(Int(saturating: Double.nan) == 0)
        #expect(Int(saturating: Double.infinity) == .max)
        #expect(Int(saturating: -Double.infinity) == .min)
        #expect(Int(saturating: 1e300) == .max)
        #expect(Int(saturating: CGRect.null.minX) == .max)
    }

    @Test func `clamping handles NaN`() {
        #expect(Double.nan.clamped(to: 0...30) == 0)
        #expect(1e300.clamped(to: 0...30) == 30)
        #expect((-1.0).clamped(to: 0...30) == 0)
        #expect(0.35.clamped(to: 0...30) == 0.35)
    }

    @Test func `MCP numbers are finite`() {
        let args: [String: Any] = ["nan": "nan", "inf": "inf", "big": 1e300, "ok": "2.5", "count": 4]
        #expect(args.double("nan") == nil)
        #expect(args.double("inf") == nil)
        #expect(args.double("ok") == 2.5)
        #expect(args.int("big") == .max)
        #expect(args.int("count") == 4)
    }

    @Test func `a negative Content-Length is rejected instead of trapping`() {
        var parser = HTTPRequestParser()
        parser.append(Data("POST /mcp HTTP/1.1\r\nContent-Length: -5\r\n\r\nhello".utf8))
        #expect(throws: HTTPRequestParser.Failure.self) { try parser.next() }
    }

    @Test func `highlighting a span that starts inside a grapheme doesn't index past the end`() {
        // U+0600 (Arabic number sign) is a Prepend character: it joins the quote after it into one
        // grapheme, so the string span starts mid-grapheme and counts one Character too many.
        let text = "\u{0600}\"x\""
        let highlighted = CodeHighlight.attributed(text, language: .swift)
        #expect(String(highlighted.characters) == text)
    }
}
