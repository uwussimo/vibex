import CoreGraphics
import Foundation
import Testing
@testable import Vibex

/// The pane-agnostic solver behind the workspace split: panes declare a range, an ideal width and
/// an elasticity; the solver shares the window out.
@Suite struct PaneLayoutSolverTests {
    let terminal = PaneSizing(id: "terminal", minimum: 420, elasticity: .primary)
    let browser = PaneSizing(id: "editor", minimum: 360, compact: 400, elasticity: .flexible)
    func simulator(ideal: CGFloat = 452, content: String = "1206x2622-framed") -> PaneSizing {
        PaneSizing(id: "simulator", minimum: 360, ideal: ideal, compact: 400, elasticity: .fixed, content: content)
    }

    func layout(_ panes: [PaneSizing], _ mode: LayoutMode = .balanced, available: CGFloat, remembered: [String: CGFloat] = [:]) -> [CGFloat] {
        let preferred = PaneLayout.preferred(panes, mode: mode, available: available, remembered: remembered)
        return PaneLayout.solve(panes, preferred: preferred, available: available)
    }

    @Test func `two flexible panes start at an even split`() {
        #expect(layout([terminal, browser], available: 1600) == [800, 800])
    }

    @Test(arguments: [900, 1200, 1600, 2400, 3000] as [CGFloat])
    func `the simulator opens at its natural width and keeps it while the window resizes`(available: CGFloat) {
        let widths = layout([terminal, simulator()], available: available)
        #expect(widths[1] == 452)
        #expect(widths[0] == available - 452)
        #expect(widths.reduce(0, +) == available)
    }

    @Test func `the panes' order doesn't change who takes the slack`() {
        #expect(layout([simulator(), terminal], available: 1600) == [452, 1148])
    }

    @Test(arguments: [(2000, [1300, 700]), (1600, [900, 700]), (1300, [600, 700]), (900, [420, 480])] as [(CGFloat, [CGFloat])])
    func `window resizes give and take slack from the terminal first`(available: CGFloat, expected: [CGFloat]) {
        let remembered: [String: CGFloat] = ["terminal": 900, "editor": 700]
        #expect(layout([terminal, browser], available: available, remembered: remembered) == expected)
    }

    @Test func `a window narrower than every minimum still adds up`() {
        let tight = layout([terminal, simulator()], available: 780)
        #expect(tight == [420, 360])
        let tooNarrow = layout([terminal, browser], available: 600, remembered: ["terminal": 10, "editor": 990])
        #expect(tooNarrow.reduce(0, +) == 600)
        #expect(tooNarrow.allSatisfy { $0 > 0 })
    }

    @Test func `odd widths round to whole points that still add up`() {
        let widths = layout([terminal, browser], available: 1601)
        #expect(widths.reduce(0, +) == 1601)
        #expect(widths.allSatisfy { $0 == $0.rounded() })
    }

    @Test func `a maximum hands the rest to the terminal`() {
        let capped = PaneSizing(id: "panel", minimum: 200, ideal: 300, maximum: 500, elasticity: .flexible)
        #expect(layout([terminal, capped], available: 2000, remembered: ["panel": 900]) == [1500, 500])
        // Nobody else can take it: the most elastic pane goes past its own maximum.
        let alone = PaneSizing(id: "alone", minimum: 100, maximum: 300, elasticity: .primary)
        #expect(layout([alone], available: 800) == [800])
    }

    @Test func `watch mode favours the editor area`() {
        let widths = layout([terminal, browser], .watch, available: 1600)
        #expect(widths[1] >= PaneLayout.watchMinimum)
        #expect(widths[0] >= 420)
        #expect(widths.reduce(0, +) == 1600)
    }

    @Test func `build mode sizes the editor to the simulator, or a mini player`() {
        #expect(layout([terminal, simulator()], .build, available: 1600)[1] == 452)
        #expect(layout([terminal, browser], .build, available: 1600)[1] == 400)
        // Build ignores dragged widths.
        #expect(layout([terminal, browser], .build, available: 1600, remembered: ["editor": 1000])[1] == 400)
    }

    @Test func `hiding and showing a pane brings it back at its remembered width`() {
        var memory: [String: CGFloat] = [:]
        PaneLayout.remember([1000, 600], panes: [terminal, browser], into: &memory)
        // Only the terminal showing: it takes everything.
        #expect(layout([terminal], available: 1600, remembered: memory) == [1600])
        // Shown again, both are where the user left them.
        #expect(layout([terminal, browser], available: 1600, remembered: memory) == [1000, 600])
    }

    @Test func `remembered widths survive a relaunch at another window width`() {
        var memory: [String: CGFloat] = [:]
        PaneLayout.remember([1000, 600], panes: [terminal, browser], into: &memory)
        var state = ProjectState()
        state.rememberedPaneWidths = memory
        let restored = state.rememberedPaneWidths
        #expect(layout([terminal, browser], available: 1600, remembered: restored) == [1000, 600])
        #expect(layout([terminal, browser], available: 1400, remembered: restored) == [800, 600])
    }

    @Test func `older two-column widths seed the remembered widths`() {
        var state = ProjectState()
        state.columnWidths = ColumnWidths(terminal: 900, editor: 600)
        #expect(state.rememberedPaneWidths == ["terminal": 900, "editor": 600])
        state.rememberedPaneWidths = ["terminal": 1000]
        #expect(state.rememberedPaneWidths == ["terminal": 1000])
    }

    @Test func `a pane left at its ideal follows the ideal`() {
        var memory: [String: CGFloat] = ["simulator.1206x2622-framed": 700]
        PaneLayout.remember([1148, 452], panes: [terminal, simulator()], into: &memory)
        #expect(memory["simulator.1206x2622-framed"] == nil)
        // A taller window makes the device wider: the pane follows.
        #expect(layout([terminal, simulator(ideal: 520)], available: 1600, remembered: memory)[1] == 520)
    }

    @Test func `a dragged simulator width is remembered per device and rotation`() {
        let memory: [String: CGFloat] = ["simulator.1206x2622-framed": 600]
        #expect(layout([terminal, simulator()], available: 1600, remembered: memory)[1] == 600)
        let rotated = simulator(ideal: 900, content: "2622x1206")
        #expect(layout([terminal, rotated], available: 1600, remembered: memory)[1] == 900)
    }

    @Test func `drags snap to the ideal width when close to it`() {
        #expect(PaneLayout.snap(458, to: 452) == 452)
        #expect(PaneLayout.snap(440, to: 452) == 452)
        #expect(PaneLayout.snap(470, to: 452) == 470)
        #expect(PaneLayout.snap(470, to: nil) == 470)
    }

    @Test func `keyboard steps stop at the ideal width and stay in range`() {
        let panes = [terminal, simulator()]
        #expect(PaneLayout.nudge([1148, 452], panes: panes, divider: 0, by: -40) == [1108, 492])
        #expect(PaneLayout.nudge([1130, 470], panes: panes, divider: 0, by: 40) == [1148, 452])
        #expect(PaneLayout.nudge([430, 1170], panes: panes, divider: 0, by: -40) == [420, 1180])
        #expect(PaneLayout.nudge([1240, 360], panes: panes, divider: 0, by: 40) == [1240, 360])
    }

    @Test func `divider positions follow the widths`() {
        #expect(PaneLayout.dividerPosition(0, widths: [800, 799], dividerThickness: 1) == 800)
        #expect(PaneLayout.dividerPosition(1, widths: [400, 400, 398], dividerThickness: 1) == 801)
    }
}

@Suite struct SpringTests {
    @Test func `critically damped spring settles without overshoot`() {
        let spring = Spring(response: 0.35, dampingRatio: 1)
        var state = Spring.State(value: 0)
        var maxValue = 0.0
        var steps = 0
        while !spring.isSettled(state, target: 100), steps < 1000 {
            spring.advance(&state, toward: 100, dt: 1.0 / 240)
            maxValue = max(maxValue, state.value)
            steps += 1
        }
        #expect(steps < 1000)
        #expect(maxValue <= 100.5)
        #expect(Double(steps) / 240 < 1.0)
    }
}

@Suite struct SimctlTests {
    @Test(arguments: [
        ("com.apple.CoreSimulator.SimRuntime.iOS-26-5", "iOS 26.5"),
        ("com.apple.CoreSimulator.SimRuntime.iOS-18-0", "iOS 18.0"),
        ("com.apple.CoreSimulator.SimRuntime.watchOS-11-2", "watchOS 11.2"),
        ("weird", "weird"),
    ])
    func `runtime identifiers become readable names`(input: String, expected: String) {
        #expect(Simctl.runtimeName(input) == expected)
    }

    @Test func `device window title matches Simulator's format`() {
        let device = SimDevice(udid: "x", name: "iPhone 17 Pro Max", runtime: "iOS 26.5", state: "Booted")
        #expect(device.windowTitle == "iPhone 17 Pro Max – iOS 26.5")
    }
}

@Suite struct WebViewFactoryTests {
    @Test func `typed input becomes a sensible URL`() {
        #expect(WebViewFactory.url(forInput: "netflix.com")?.absoluteString == "https://netflix.com")
        #expect(WebViewFactory.url(forInput: "http://localhost:3000")?.absoluteString == "http://localhost:3000")
        #expect(WebViewFactory.url(forInput: "localhost:3000")?.absoluteString == "http://localhost:3000")
        #expect(WebViewFactory.url(forInput: "swift concurrency")?.host() == "www.google.com")
        #expect(WebViewFactory.url(forInput: "   ") == nil)
    }
}

@Suite struct SimslimTests {
    @Test func `list json parses slim state and memory`() throws {
        let json = """
        [{"udid":"A","name":"iPhone 17 Pro Max","state":"Booted","platform":"iOS","osVersion":"26.5","set":"default",
          "managedDisabled":120,"managedTotal":168,"memory":{"processes":60,"bytes":900000000,"cpu":12.5}},
         {"udid":"B","name":"iPad","state":"Shutdown","platform":"iOS","osVersion":"26.5","set":"default","managedTotal":168}]
        """
        let result = try Simslim.parseList(Data(json.utf8))
        #expect(result["A"]?.isSlim == true)
        #expect(result["A"]?.processes == 60)
        #expect(result["A"]?.memoryText?.isEmpty == false)
        #expect(result["B"]?.isSlim == false)
        #expect(result["B"]?.memoryBytes == nil)
    }
}

@Suite struct SimulatorDisplayGeometryTests {
    @Test func `screen is aspect-fitted and centered`() {
        // Height-limited: the column is wider than the phone needs.
        let rect = SimulatorDisplayGeometry.fitRect(screen: CGSize(width: 1320, height: 2868), in: CGRect(x: 0, y: 0, width: 600, height: 1000), inset: 8)
        #expect(rect.height == 984)
        #expect(abs(rect.width - 984 * 1320 / 2868) <= 1)
        #expect(abs(rect.midX - 300) <= 1)
        #expect(abs(rect.midY - 500) <= 1)
        // Width-limited: a narrow column shrinks the phone.
        let narrow = SimulatorDisplayGeometry.fitRect(screen: CGSize(width: 1320, height: 2868), in: CGRect(x: 0, y: 0, width: 400, height: 1000), inset: 8)
        #expect(narrow.width == 384)
        #expect(abs(narrow.height - 384 * 2868 / 1320) <= 1)
    }

    @Test func `points map to clamped ratios`() {
        let rect = CGRect(x: 50, y: 20, width: 300, height: 600)
        #expect(SimulatorDisplayGeometry.ratio(for: CGPoint(x: 50, y: 20), in: rect) == CGPoint(x: 0, y: 0))
        #expect(SimulatorDisplayGeometry.ratio(for: CGPoint(x: 200, y: 320), in: rect) == CGPoint(x: 0.5, y: 0.5))
        #expect(SimulatorDisplayGeometry.ratio(for: CGPoint(x: 1000, y: -5), in: rect) == CGPoint(x: 1, y: 0))
    }

    @Test func `preferred width follows the device aspect`() {
        let width = SimulatorDisplayGeometry.preferredWidth(screen: CGSize(width: 1320, height: 2868), height: 900, gutter: 8, minimum: 280)
        #expect(width == (900 * 1320 / 2868 + 16).rounded())
        #expect(SimulatorDisplayGeometry.preferredWidth(screen: .zero, height: 900, gutter: 8, minimum: 280) == 280)
    }
}

@Suite struct IndigoEnvelopeTests {
    @Test func `single touch envelope matches the Indigo wire layout`() {
        var contact = [UInt8](repeating: 0, count: IndigoEnvelope.touchSize)
        contact[0] = 0xAA
        contact[8] = 0xCC
        contact[IndigoEnvelope.touchSize - 1] = 0xBB
        let message = contact.withUnsafeBytes { IndigoEnvelope.singleTouch(contact: $0) }
        defer { free(message) }
        #expect(message.load(fromByteOffset: 0x18, as: UInt32.self) == 0x90)
        #expect(message.load(fromByteOffset: 0x1c, as: UInt8.self) == 2)
        #expect(message.load(fromByteOffset: 0x20, as: UInt32.self) == 0xB)
        #expect(message.load(fromByteOffset: 0x30, as: UInt8.self) == 0xAA)
        #expect(message.load(fromByteOffset: 0x30 + IndigoEnvelope.touchSize - 1, as: UInt8.self) == 0xBB)
        // Second payload is a copy of the first, with field1/field2 marked as the repeated contact.
        #expect(message.load(fromByteOffset: 0xC0, as: UInt32.self) == 1)
        #expect(message.load(fromByteOffset: 0xC4, as: UInt32.self) == 2)
        #expect(message.load(fromByteOffset: 0xC8, as: UInt8.self) == 0xCC)
        #expect(message.load(fromByteOffset: 0xB0 + 0x10 + IndigoEnvelope.touchSize - 1, as: UInt8.self) == 0xBB)
    }
}
