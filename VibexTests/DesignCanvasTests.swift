import AppKit
import Foundation
import SwiftUI
import Testing
@testable import Vibex

/// The canvas moves a picture of the board while a gesture runs, and draws it again when it rests.
@MainActor @Suite struct DesignCanvasTests {
    /// `nesting` 0 puts the canvas straight in the window; 1 and 2 put it inside a plain or a
    /// flipped view, off the window's origin, as it sits inside the Design tab.
    private func canvasView(screens: Int = 6, nesting: Int = 0) throws -> (DesignModel, DesignCanvasView, NSWindow) {
        let model = DesignModel(project: try DesignPerformanceTests.makeDesign(screens: screens).deletingLastPathComponent(), environment: [:], resuming: nil)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1300, height: 900), styleMask: [.borderless], backing: .buffered, defer: false)
        let view = DesignCanvasView(model: model)
        if nesting == 0 {
            view.frame = NSRect(x: 0, y: 0, width: 1300, height: 900)
            window.contentView = view
        } else {
            let container = nesting == 1 ? NSView() : FlippedContainer()
            container.wantsLayer = true
            window.contentView = container
            view.frame = NSRect(x: 70, y: 30, width: 1200, height: 800)
            container.addSubview(view)
        }
        window.contentView?.layoutSubtreeIfNeeded()
        view.settle()
        // An offscreen window builds its layer tree only when asked to draw.
        window.contentView?.displayIfNeeded()
        CATransaction.flush()
        return (model, view, window)
    }

    private final class FlippedContainer: NSView {
        override var isFlipped: Bool { true }
    }

    private func close(_ a: CGPoint, _ b: CGPoint) -> Bool { abs(a.x - b.x) < 0.001 && abs(a.y - b.y) < 0.001 }

    @Test(arguments: [(0.5, CGSize(width: 60, height: 80), 1.7, CGSize(width: -300, height: 45)), (2.0, .zero, 0.1, CGSize(width: 12, height: -900))])
    func `a drawn board moved by the transform lands where the live camera draws it`(zoom: Double, offset: CGSize, liveZoom: Double, liveOffset: CGSize) {
        let drawn = DesignCamera(zoom: zoom, offset: offset), live = DesignCamera(zoom: liveZoom, offset: liveOffset)
        let transform = drawn.transform(to: live)
        for point in [CGPoint.zero, CGPoint(x: 393, y: 852), CGPoint(x: -40, y: 2000)] {
            let then = CGPoint(x: point.x * zoom + offset.width, y: point.y * zoom + offset.height)
            let now = CGPoint(x: point.x * liveZoom + liveOffset.width, y: point.y * liveZoom + liveOffset.height)
            #expect(close(then.applying(transform), now))
        }
        #expect(drawn.transform(to: drawn).isIdentity)
    }

    @Test(arguments: [0, 1, 2])
    func `a gesture moves the drawn board without drawing it again, and resting draws it`(nesting: Int) throws {
        let (model, view, window) = try canvasView(nesting: nesting)
        let canvas = model.canvas
        let drawn = canvas.rendered
        canvas.pan(by: CGSize(width: 40, height: -25))
        canvas.zoom(by: 1.3, around: CGPoint(x: 400, y: 300))
        // SwiftUI's camera hasn't moved: only the layer has.
        #expect(canvas.rendered == drawn)
        #expect(canvas.rendered != canvas.camera)
        #expect(view.isTransformed)
        // What Core Animation will composite, in the window's content: a board point goes where
        // the live camera puts it, measured with AppKit's own view geometry.
        let content = try #require(window.contentView)
        let board = try #require(view.board.layer), root = try #require(content.layer)
        let point = CGPoint(x: 100, y: 200)
        let drawnAt = CGPoint(x: point.x * drawn.zoom + drawn.offset.width, y: point.y * drawn.zoom + drawn.offset.height)
        let expected = CGPoint(x: point.x * canvas.zoom + canvas.offset.width, y: point.y * canvas.zoom + canvas.offset.height)
        #expect(close(board.convert(drawnAt, to: root), view.convert(expected, to: content)))

        view.settle()
        #expect(canvas.rendered == canvas.camera)
        #expect(!view.isTransformed)
        #expect(close(board.convert(expected, to: root), view.convert(expected, to: content)))
    }

    /// The board drawn on screen starts where the camera says. A board bigger than the canvas (any
    /// real design) once got centred by the hosting view, which put every screen off screen.
    @Test func `a board bigger than the canvas is drawn where the camera puts it`() async throws {
        let (model, view, _) = try canvasView(screens: 24)
        let canvas = model.canvas
        // Two fits in a row, as when screens arrive while the first is still gliding.
        canvas.fit()
        canvas.fit()
        try await Task.sleep(for: .seconds(1.2))
        #expect(canvas.contentSize.width > view.bounds.width || canvas.contentSize.height > view.bounds.height)
        #expect(canvas.rendered == canvas.camera)
        #expect(!view.isTransformed)

        func boardOrigin() throws -> CGPoint {
            let board = try #require(view.board.layer)
            var minX = CGFloat.infinity, minY = CGFloat.infinity
            func walk(_ layer: CALayer) {
                for sub in layer.sublayers ?? [] where sub.contents != nil || !(sub.sublayers ?? []).isEmpty {
                    let frame = sub.convert(sub.bounds, to: board)
                    if sub.contents != nil { minX = min(minX, frame.minX); minY = min(minY, frame.minY) }
                    walk(sub)
                }
            }
            walk(board)
            return CGPoint(x: minX, y: minY)
        }
        let origin = try boardOrigin()
        #expect(abs(origin.x - canvas.offset.width) < 4, "board drawn at x \(origin.x), camera at \(canvas.offset.width)")
        #expect(abs(origin.y - canvas.offset.height) < 4, "board drawn at y \(origin.y), camera at \(canvas.offset.height)")

        // And after moving around and resting.
        canvas.pan(by: CGSize(width: -120, height: -300))
        view.settle()
        view.board.layoutSubtreeIfNeeded()
        view.window?.contentView?.displayIfNeeded()
        CATransaction.flush()
        let moved = try boardOrigin()
        #expect(abs(moved.x - canvas.offset.width) < 4)
        #expect(abs(moved.y - canvas.offset.height) < 4)
    }

    @Test func `the picture is redrawn before it blurs or runs out`() {
        let size = CGSize(width: 1000, height: 800)
        #expect(!DesignCanvasView.needsRedraw(.identity, in: size))
        #expect(!DesignCanvasView.needsRedraw(CGAffineTransform(translationX: 300, y: -200), in: size))
        #expect(DesignCanvasView.needsRedraw(CGAffineTransform(translationX: 1500, y: 0), in: size))
        #expect(!DesignCanvasView.needsRedraw(CGAffineTransform(scaleX: 2, y: 2), in: size))
        #expect(DesignCanvasView.needsRedraw(CGAffineTransform(scaleX: 3, y: 3), in: size))
        #expect(DesignCanvasView.needsRedraw(CGAffineTransform(scaleX: 0.3, y: 0.3), in: size))
    }

    @Test func `screens far out of view are culled, and come back as the canvas nears`() {
        let canvas = DesignCanvasModel()
        canvas.viewport = CGSize(width: 1000, height: 800)
        canvas.screenFrames = ["near": CGRect(x: 100, y: 100, width: 393, height: 852), "far": CGRect(x: 20000, y: 0, width: 393, height: 852)]
        canvas.fit(animated: false)
        canvas.settle()
        #expect(canvas.culled == ["far"])
        canvas.pan(by: CGSize(width: -20000 * canvas.zoom, height: 0))
        #expect(canvas.culled == ["near"])
    }

    @Test func `the dots move with the board, one for one`() throws {
        let (model, view, _) = try canvasView(screens: 1)
        let dots = try #require(view.subviews.first as? DesignDotsView)
        let root = try #require(view.layer)
        // Composited exactly where the grid says, in the canvas's own (top-down) points.
        for delta in [CGSize.zero, CGSize(width: 5, height: 3), CGSize(width: -11, height: 40)] {
            model.canvas.pan(by: delta)
            let grid = DesignDotsView.grid(for: model.canvas.camera)
            #expect(close(dots.firstDot(in: root), grid.origin))
            // A board point on a dot stays on a dot as the board moves.
            let phase = (model.canvas.offset.height - grid.origin.y).truncatingRemainder(dividingBy: grid.spacing)
            #expect(abs(phase) < 0.001 || abs(abs(phase) - grid.spacing) < 0.001)
        }
        let grid = DesignDotsView.grid(for: DesignCamera(zoom: 0.2, offset: CGSize(width: 37, height: -12)))
        #expect(grid.spacing >= 14 && grid.origin.x <= 0 && grid.origin.x > -grid.spacing && grid.origin.y <= 0)
    }

    @Test func `100 percent and fit`() {
        let canvas = DesignCanvasModel()
        canvas.viewport = CGSize(width: 1000, height: 800)
        canvas.contentSize = CGSize(width: 5000, height: 2000)
        canvas.fit(animated: false)
        canvas.actualSize()
        #expect(canvas.zoom == 1)
        #expect(canvas.rendered.zoom == 1)
    }
}

/// Reloading reads only what changed, and does it off the main thread when the watcher asks.
@MainActor @Suite struct DesignLoadingTests {
    @Test func `a reload parses only the files that changed`() throws {
        let root = try DesignPerformanceTests.makeDesign(screens: 5)
        let first = DesignDocument.load(folder: root, reusing: DesignLoadCache())
        #expect(first.cache.parsed == 5)
        let same = DesignDocument.load(folder: root, reusing: first.cache)
        #expect(same.cache.parsed == 0)
        #expect(same.document == first.document)

        try DesignPerformanceTests.screenJSON(2, title: "Edited").write(to: root.appendingPathComponent("screens/02-screen.json"), atomically: true, encoding: .utf8)
        let edited = DesignDocument.load(folder: root, reusing: same.cache)
        #expect(edited.cache.parsed == 1)
        #expect(edited.document.screens[2].name == "Edited")
        #expect(edited.document.screens[1] == first.document.screens[1])

        try FileManager.default.removeItem(at: root.appendingPathComponent("screens/04-screen.json"))
        let removed = DesignDocument.load(folder: root, reusing: edited.cache)
        #expect(removed.document.screens.count == 4)
        #expect(removed.cache.screens["04-screen.json"] == nil)

        // The kit is in design.json, so changing it reads every screen again.
        let manifest = root.appendingPathComponent("design.json")
        try (try String(contentsOf: manifest, encoding: .utf8)).replacingOccurrences(of: "#2F6BFF", with: "#FF0000").write(to: manifest, atomically: true, encoding: .utf8)
        let restyled = DesignDocument.load(folder: root, reusing: removed.cache)
        #expect(restyled.cache.parsed == 4)
        #expect(restyled.document.tokens["primary"] == "#FF0000")
        #expect(restyled.document == DesignDocument.load(folder: root))
        #expect(restyled.document.uses["Card"] == 4 * 8)
    }

    @Test func `the watcher's reload runs in the background and drops undo`() async throws {
        let root = try DesignPerformanceTests.makeDesign(screens: 3)
        let model = DesignModel(project: root.deletingLastPathComponent(), environment: [:], resuming: nil)
        model.undoStack = [DesignUndoStep(url: root, data: Data(), group: nil, date: .now)]
        model.reloadIfChanged()
        await model.settleReloads()
        // Nothing changed on disk, so nothing is lost.
        #expect(model.undoStack.count == 1)

        try DesignPerformanceTests.screenJSON(1, title: "From Claude").write(to: root.appendingPathComponent("screens/01-screen.json"), atomically: true, encoding: .utf8)
        model.reloadIfChanged()
        model.reloadIfChanged()
        await model.settleReloads()
        #expect(model.document.screens[1].name == "From Claude")
        #expect(model.undoStack.isEmpty)
    }

    @Test func `pictures are decoded small and keep their size`() throws {
        let big = NSImage(size: NSSize(width: 5000, height: 2500), flipped: false) { rect in NSColor.blue.setFill(); rect.fill(); return true }
        let tiff = try #require(big.tiffRepresentation)
        let rep = try #require(NSBitmapImageRep(data: tiff))
        let png = try #require(rep.representation(using: .png, properties: [:]))
        let image = try #require(DesignImageStore.decoded(png))
        let cg = try #require(image.cgImage(forProposedRect: nil, context: nil, hints: nil))
        #expect(max(cg.width, cg.height) <= 2400)
        #expect(abs(image.size.width / image.size.height - 2) < 0.01)
    }
}
