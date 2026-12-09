import AppKit
import Foundation
import SwiftUI
import Testing
@testable import Vibex

/// Times the canvas's hot paths on a synthetic 40-screen design, so a change can show its numbers.
/// Results are printed; the expectations only guard against gross regressions.
@MainActor @Suite(.serialized) struct DesignPerformanceTests {
    static let screenCount = 40

    /// A design with a kit and `count` screens that use it, like the ones Claude writes.
    static func makeDesign(screens count: Int = screenCount) throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-design-bench-\(UUID().uuidString)/\(DesignDocument.folderName)", isDirectory: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("screens"), withIntermediateDirectories: true)
        let manifest = ##"""
        {"name":"Bench","tokens":{"colors":{"primary":"#2F6BFF","background":"#FFFFFF","surface":"#F4F4F6","text":"#111114","muted":"#6E6E78"},"radii":{"md":12},"spacing":{"md":16}},
         "styles":{"title":{"size":28,"weight":"bold"},"body":{"size":15}},
         "components":{"Card":{"type":"column","gap":8,"padding":"$md","fill":"$surface","radius":"$md","shadow":"md","props":{"title":"Card"},
                                "children":[{"type":"text","text":"{{title}}","style":"title"},{"type":"text","text":"Some supporting copy that wraps across two lines.","style":"body","color":"$muted"},
                                            {"type":"row","gap":8,"children":[{"type":"icon","icon":"star.fill"},{"type":"button","text":"Open","variant":"secondary"}]}]}}}
        """##
        try manifest.write(to: root.appendingPathComponent("design.json"), atomically: true, encoding: .utf8)
        for index in 0..<count {
            try screenJSON(index).write(to: root.appendingPathComponent("screens/\(String(format: "%02d", index))-screen.json"), atomically: true, encoding: .utf8)
        }
        return root
    }

    static func screenJSON(_ index: Int, title: String? = nil) -> String {
        let cards = (0..<8).map { #"{"type":"Card","props":{"title":"Item \#($0)"}}"# }.joined(separator: ",")
        let rows = (0..<6).map { #"{"type":"row","justify":"between","padding":[10,16],"children":[{"type":"text","text":"Row \#($0)"},{"type":"toggle","isOn":true}]}"# }.joined(separator: ",")
        return #"""
        {"name":"\#(title ?? "Screen \(index)")","group":"\#(index < 20 ? "Main" : "More")","device":"iphone","root":{"type":"column","gap":12,"padding":16,"children":[
          {"type":"text","text":"Title \#(index)","style":"title"},
          {"type":"input","placeholder":"Search","icon":"magnifyingglass"},
          {"type":"grid","columns":2,"gap":12,"children":[\#(cards)]},
          {"type":"column","children":[\#(rows)]},
          {"type":"chart","chart":"bars","values":[3,5,2,8,6,4,7]}
        ]}}
        """#
    }

    static func time(_ label: String, repeat count: Int = 1, _ body: () throws -> Void) rethrows -> Duration {
        let clock = ContinuousClock()
        let elapsed = try clock.measure { for _ in 0..<count { try body() } }
        let each = elapsed / count
        print("⏱ \(label): \(each.formatted(.units(allowed: [.milliseconds, .microseconds], width: .narrow, fractionalPart: .show(length: 2)))) each (\(count)×)")
        return each
    }

    @Test func `loading and reloading 40 screens`() throws {
        let root = try Self.makeDesign()
        _ = Self.time("cold load of 40 screens", repeat: 5) { _ = DesignDocument.load(folder: root) }
        let model = DesignModel(project: root.deletingLastPathComponent(), environment: [:], resuming: nil)
        var step = 0
        let reload = Self.time("reload after one screen changes", repeat: 10) {
            step += 1
            try? Self.screenJSON(3, title: "Changed \(step)").write(to: root.appendingPathComponent("screens/03-screen.json"), atomically: true, encoding: .utf8)
            model.reload()
        }
        #expect(model.document.screens[3].name.hasPrefix("Changed"))
        let idle = Self.time("reload when nothing changed", repeat: 10) { model.reload() }
        #expect(reload < .seconds(1) && idle < .seconds(1))

        var cache = DesignDocument.load(folder: root, reusing: DesignLoadCache()).cache
        _ = Self.time("incremental load, one screen changed", repeat: 10) {
            step += 1
            try? Self.screenJSON(5, title: "Again \(step)").write(to: root.appendingPathComponent("screens/05-screen.json"), atomically: true, encoding: .utf8)
            cache = DesignDocument.load(folder: root, reusing: cache).cache
        }
        #expect(cache.parsed == 1)
        let before = DesignDocument.load(folder: root, reusing: cache).document
        let after = DesignDocument.load(folder: root, reusing: cache).document
        _ = Self.time("comparing two loads of the same files", repeat: 100) { #expect(before == after) }
    }

    /// The canvas in an offscreen window, driven the way the trackpad drives it.
    @Test func `panning, zooming and hovering the canvas`() throws {
        let model = DesignModel(project: try Self.makeDesign().deletingLastPathComponent(), environment: [:], resuming: nil)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1400, height: 900), styleMask: [.borderless], backing: .buffered, defer: false)
        let host = DesignCanvasView(model: model)
        window.contentView = host
        func flush() {
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
            CATransaction.flush()
        }
        flush()
        _ = Self.time("first layout", repeat: 1) {
            model.canvas.zoom(by: 1.01, around: .zero)
            host.settle()
            flush()
        }
        let pan = Self.time("pan step", repeat: 60) {
            model.canvas.pan(by: CGSize(width: 3, height: 2))
            flush()
        }
        _ = Self.time("settle after a pan", repeat: 1) {
            host.settle()
            flush()
        }
        _ = Self.time("short pan, then settle", repeat: 5) {
            model.canvas.pan(by: CGSize(width: 3, height: 2))
            host.settle()
            flush()
        }
        let zoom = Self.time("pinch step", repeat: 60) {
            model.canvas.zoom(by: 1.01, around: CGPoint(x: 500, y: 400))
            flush()
        }
        _ = Self.time("settle after a pinch (sharpen)", repeat: 1) {
            host.settle()
            flush()
        }
        // A real pinch from fit to 100% and back, fingers down for all 180 events, then lifted.
        // The board must not be drawn again mid-gesture (each of those was a visible hitch).
        model.canvas.fit(animated: false); host.settle(); flush()
        let before = model.canvas.rendered
        let factor = pow(1.0 / model.canvas.zoom, 1.0 / 90)
        var worst = Duration.zero
        host.isGesturing = true
        for step in 0..<180 {
            let took = ContinuousClock().measure {
                model.canvas.zoom(by: step < 90 ? factor : 1 / factor, around: CGPoint(x: 700, y: 450))
                flush()
            }
            worst = max(worst, took)
        }
        let midGesture = model.canvas.rendered != before
        host.isGesturing = false
        // Ending on 100%, the expensive case: sharp text for what's in view.
        model.canvas.zoom(to: 1, around: CGPoint(x: 700, y: 450))
        let lift = ContinuousClock().measure { host.settle(); flush() }
        // And lifting back at fit, where every screen is in view: the costliest sharpen.
        model.canvas.zoom(to: 1.0 / 3, around: CGPoint(x: 700, y: 450)); host.settle(); flush()
        model.canvas.fit(animated: false)
        let liftAtFit = ContinuousClock().measure { host.settle(); flush() }
        print("⏱ sharpen at fit on lift: \(liftAtFit.formatted(.units(allowed: [.milliseconds], width: .narrow, fractionalPart: .show(length: 1))))")
        print("⏱ real pinch: worst event \(worst.formatted(.units(allowed: [.milliseconds], width: .narrow, fractionalPart: .show(length: 1)))), drawn again mid-gesture: \(midGesture), sharpen at 100% on lift \(lift.formatted(.units(allowed: [.milliseconds], width: .narrow, fractionalPart: .show(length: 1))))")
        #expect(!midGesture)
        #expect(worst < .milliseconds(50))
        var index = 0
        let hover = Self.time("hover change", repeat: 60) {
            index += 1
            model.hovered = DesignHover(screen: "05-screen.json", path: [2, index % 8])
            flush()
        }
        #expect(pan < .seconds(1) && zoom < .seconds(1) && hover < .seconds(1))
    }

    @Test func `rendering a screen`() throws {
        let document = DesignDocument.load(folder: try Self.makeDesign(screens: 4))
        let theme = DesignTheme(document: document)
        let screen = document.screens[0]
        _ = Self.time("ImageRenderer, one screen at 2×", repeat: 5) {
            let renderer = ImageRenderer(content: DesignScreenView(screen: screen, theme: theme).fixedSize())
            renderer.scale = 2
            _ = renderer.cgImage
        }
    }
}
