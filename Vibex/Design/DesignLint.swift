import AppKit
import SwiftUI

/// The checks a careful designer makes before showing a screen, run on the design's files: contrast,
/// spacing off the grid, too many text sizes or primary buttons, and copy that reads as generic or
/// machine-written. design_screenshot hands what it finds to Claude, so each line names the screen and
/// the element, and says what to change.
nonisolated struct DesignLint {
    let document: DesignDocument

    func problems() -> [String] {
        var found = spacingTokens()
        for screen in document.screens {
            guard let root = screen.root else { continue }
            let report = [contrast(screen, root), typeScale(screen, root), primaryButtons(root), copy(root)].flatMap(\.self)
            found += report.map { "\(screen.id): \($0)" }
        }
        return found + grid()
    }

    // MARK: Contrast

    /// What's behind an element: one color, or each stop of a gradient. Nil when it's a picture or
    /// something else that can't be known from the files.
    private struct Backdrop {
        var colors: [DesignColor.RGBA]
        var name: String
    }

    private struct LowContrast {
        var text: String
        var pair: String
        var ratio: Double
        var needed: Double
    }

    private func contrast(_ screen: DesignScreen, _ root: DesignNode) -> [String] {
        var found: [LowContrast] = []
        visit(root, behind: backdrop(screen.background ?? .color("$background"), over: nil), opacity: 1, into: &found)
        var seen = Set<String>()
        let unique = found.filter { seen.insert($0.pair).inserted }
        guard !unique.isEmpty else { return [] }
        let items = unique.map { "\(Self.quoted($0.text)) (\($0.pair)) is \(String(format: "%.1f", $0.ratio)):1, needs \(String(format: "%.1f", $0.needed)):1" }
        return ["low contrast: \(Self.listed(items, limit: 4)). Darken the text or change what's behind it."]
    }

    private func visit(_ node: DesignNode, behind: Backdrop?, opacity: Double, into found: inout [LowContrast]) {
        guard !node.isHidden else { return }
        let opacity = opacity * (node.opacity ?? 1)
        // Faded this far, it's disabled or decoration, which contrast rules leave out.
        guard opacity >= 0.6, node.kind != .image else { return }
        var here = node.fill.map { backdrop($0, over: behind) } ?? behind
        switch node.kind {
        case .text:
            if let text = node.text, !text.isEmpty {
                check(text, color: node.color ?? "$text", on: here, opacity: opacity, needed: Self.isLarge(size: node.size ?? 15, weight: node.weight) ? 3 : 4.5, into: &found)
            }
        case .icon:
            check(node.icon ?? "icon", color: node.color ?? "$text", on: here, opacity: opacity, needed: 3, into: &found)
        case .button:
            // The same choices DesignNodeView makes for a button's own look.
            let variant = node.variant?.lowercased() ?? "primary"
            let isPrimary = variant == "primary" || variant == "filled"
            if node.fill == nil {
                if isPrimary { here = backdrop(.color("$primary"), over: behind) }
                if variant == "secondary" || variant == "tonal" { here = backdrop(.color("$surface"), over: behind) }
            }
            let color = node.color ?? (isPrimary ? "$onPrimary" : (variant == "ghost" || variant == "link" ? "$primary" : "$text"))
            if let text = node.text, !text.isEmpty {
                check(text, color: color, on: here, opacity: opacity, needed: Self.isLarge(size: node.size ?? 16, weight: node.weight ?? "semibold") ? 3 : 4.5, into: &found)
            } else if let icon = node.icon {
                check(icon, color: color, on: here, opacity: opacity, needed: 3, into: &found)
            }
        default:
            break
        }
        let children = node.visibleChildren
        for (index, child) in children.enumerated() {
            // In a layer, whatever came before may be under this child: a picture, a card, a scrim.
            let covered = node.kind == .layer && children[..<index].contains { Self.paints($0) }
            visit(child, behind: covered ? nil : here, opacity: opacity, into: &found)
        }
    }

    private static func paints(_ node: DesignNode) -> Bool {
        var paints = false
        node.walk { if !$0.isHidden, $0.kind == .image || $0.fill != nil || $0.kind == .button { paints = true } }
        return paints
    }

    private func check(_ text: String, color: String, on backdrop: Backdrop?, opacity: Double, needed: Double, into found: inout [LowContrast]) {
        guard let backdrop, var foreground = rgba(color) else { return }
        foreground.alpha *= opacity
        let ratio = backdrop.colors.map { Self.ratio(Self.blend(foreground, over: $0), $0) }.min() ?? 21
        if ratio < needed - 0.05 {
            found.append(LowContrast(text: text, pair: "\(color) on \(backdrop.name)", ratio: ratio, needed: needed))
        }
    }

    private func backdrop(_ paint: DesignPaint, over base: Backdrop?) -> Backdrop? {
        var colors: [DesignColor.RGBA] = []
        for name in paint.colorNames {
            guard let color = rgba(name) else { return nil }
            if color.alpha >= 0.999 {
                colors.append(color)
            } else if color.alpha > 0 {
                guard let base else { return nil }
                colors += base.colors.map { Self.blend(color, over: $0) }
            } else {
                guard let base else { return nil }
                colors += base.colors
            }
        }
        guard !colors.isEmpty else { return base }
        if case let .color(name) = paint {
            // A fully clear fill shows what's behind it.
            return rgba(name)?.alpha == 0 ? base : Backdrop(colors: colors, name: name)
        }
        return Backdrop(colors: colors, name: "a gradient")
    }

    private func rgba(_ name: String) -> DesignColor.RGBA? {
        if name.hasPrefix("$") {
            let token = String(name.dropFirst())
            return (document.tokens[token] ?? DesignColor.defaultTokens[token]).flatMap(DesignColor.parse)
        }
        return DesignColor.parse(name)
    }

    /// WCAG's large text: 18 pt (24 px) regular, or 14 pt (about 19 px) bold.
    static func isLarge(size: Double, weight: String?) -> Bool {
        let bold = ["semibold", "bold", "heavy", "black", "600", "700", "800", "900"].contains(weight?.lowercased() ?? "")
        return size >= 24 || (size >= 18.5 && bold)
    }

    static func blend(_ top: DesignColor.RGBA, over bottom: DesignColor.RGBA) -> DesignColor.RGBA {
        let a = top.alpha
        return DesignColor.RGBA(red: top.red * a + bottom.red * (1 - a), green: top.green * a + bottom.green * (1 - a), blue: top.blue * a + bottom.blue * (1 - a), alpha: 1)
    }

    /// The WCAG contrast ratio between two opaque colors, from 1 to 21.
    static func ratio(_ one: DesignColor.RGBA, _ two: DesignColor.RGBA) -> Double {
        func channel(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        func luminance(_ color: DesignColor.RGBA) -> Double { 0.2126 * channel(color.red) + 0.7152 * channel(color.green) + 0.0722 * channel(color.blue) }
        let (a, b) = (luminance(one), luminance(two))
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    // MARK: Spacing, type and hierarchy

    private static func isOffGrid(_ value: Double) -> Bool { value > 2 && value.truncatingRemainder(dividingBy: 4) != 0 }

    private func spacingTokens() -> [String] {
        let off = document.scales.spacing.filter { Self.isOffGrid($0.value) }.sorted { $0.key < $1.key }
        guard !off.isEmpty else { return [] }
        return ["design.json: spacing tokens off the 4 pt grid: \(off.map { "$\($0.key) is \(Self.number($0.value))" }.joined(separator: ", ")). Use 4, 8, 12, 16, 20, 24, 32, 40, 48 or 64."]
    }

    /// One line for the whole design: off-grid values tend to repeat on every screen.
    private func grid() -> [String] {
        var values = Set<Double>()
        var examples: [String] = []
        var screens: [String] = []
        for screen in document.screens {
            var here = false
            screen.root?.walk { node in
                guard !node.isHidden else { return }
                let padding = node.padding.map { [$0.top, $0.right, $0.bottom, $0.left] } ?? []
                for (kind, value) in padding.map({ ("padding", $0) }) + [node.gap].compactMap(\.self).map({ ("gap", $0) }) where Self.isOffGrid(value) {
                    here = true
                    if values.insert(value).inserted { examples.append("\(kind) \(Self.number(value)) in \(Self.quoted(node.layerName)) on \(screen.id)") }
                }
            }
            if here { screens.append(screen.id) }
        }
        guard !values.isEmpty else { return [] }
        let list = values.sorted().map(Self.number).joined(separator: ", ")
        return ["spacing off the 4 pt grid on \(screens.count == 1 ? screens[0] : "\(screens.count) screens"): \(list) (\(Self.listed(examples, limit: 3))). Use 4, 8, 12, 16, 20, 24, 32 and so on, ideally as spacing tokens."]
    }

    private func typeScale(_ screen: DesignScreen, _ root: DesignNode) -> [String] {
        var sizes = Set<Double>()
        var tiny: [String] = []
        let smallest: Double = screen.device.width < 600 || screen.device.chrome == .tablet ? 11 : 12
        root.walk { node in
            guard !node.isHidden, node.kind == .text || node.kind == .button, let text = node.text, !text.isEmpty else { return }
            let size = node.size ?? (node.kind == .button ? 16 : 15)
            sizes.insert(size)
            if size < smallest { tiny.append("\(Self.quoted(text)) is \(Self.number(size)) pt") }
        }
        var found: [String] = []
        if sizes.count > 6 {
            found.append("\(sizes.count) text sizes (\(sizes.sorted().map(Self.number).joined(separator: ", "))). Keep to five or six from the type scale.")
        }
        if !tiny.isEmpty {
            found.append("text too small to read: \(Self.listed(tiny, limit: 3)). Nothing under \(Self.number(smallest)) pt here.")
        }
        return found
    }

    private func primaryButtons(_ root: DesignNode) -> [String] {
        var labels: [String] = []
        root.walk { node in
            guard !node.isHidden, node.kind == .button, (node.opacity ?? 1) >= 0.6 else { return }
            let variant = node.variant?.lowercased() ?? "primary"
            let looksPrimary = node.fill == nil ? variant == "primary" || variant == "filled" : node.fill == .color("$primary")
            if looksPrimary, let label = node.text ?? node.icon, !labels.contains(label) { labels.append(label) }
        }
        guard labels.count > 1 else { return [] }
        return ["\(labels.count) primary buttons (\(Self.listed(labels.map(Self.quoted), limit: 4))). Keep one primary action and make the others secondary, outline or ghost."]
    }

    // MARK: Copy

    /// Words and phrases that make copy read as generic marketing or machine-written, from the unslop rules.
    static let sloppyPhrases = [
        "seamless", "seamlessly", "elevate", "elevates", "elevated", "supercharge", "supercharged", "supercharges",
        "leverage", "leverages", "leveraging", "delve", "delves", "empower", "empowers", "empowering",
        "revolutionize", "revolutionizes", "revolutionary", "revolutionizing", "effortless", "effortlessly",
        "game-changer", "game-changing", "cutting-edge", "next-level", "next level", "unleash", "unleashes",
        "synergy", "utilize", "utilizes", "reimagined", "reimagine", "best-in-class", "world-class", "state-of-the-art",
        "streamline", "streamlines", "streamlined", "robust", "testament", "vibrant", "pivotal", "crucial", "foster",
        "showcase", "underscore", "hassle-free", "unlock the power", "unlock your", "unlock new", "all-in-one",
        "one-stop", "at your fingertips", "like never before", "look no further", "in today's", "whether you're",
        "your journey", "embark", "made simple", "made easy", "the future of", "not just",
    ]

    /// Buttons that don't say what happens.
    static let vagueButtons: Set<String> = [
        "get started", "learn more", "click here", "submit", "discover more", "explore", "explore now",
        "start now", "let's go", "sign up now", "try it now", "find out more", "get started now", "start your journey",
    ]

    /// Text that was never replaced with real content.
    static let fillerText: Set<String> = [
        "title", "subtitle", "heading", "label", "button", "text", "description", "item 1", "item 2", "john doe",
        "jane doe", "user name", "username", "your name", "placeholder", "lorem ipsum",
    ]

    private static let smallWords: Set<String> = ["a", "an", "the", "and", "or", "of", "to", "in", "on", "for", "with", "at", "by", "from", "your", "you", "is", "it", "our", "my", "this"]

    /// What's wrong with one piece of copy, if anything. Empty when it reads fine.
    static func copyIssues(_ text: String, isButton: Bool) -> [String] {
        let straight = text.replacingOccurrences(of: "\u{2019}", with: "'")
        let lower = straight.lowercased()
        var issues: [String] = []
        let normalized = " " + String(lower.map { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "'" ? $0 : " " }).split(separator: " ").joined(separator: " ") + " "
        let hits = sloppyPhrases.filter { normalized.contains(" \($0) ") }
        if !hits.isEmpty { issues.append("uses \(hits.map { "\"\($0)\"" }.joined(separator: ", ")); say what it does, with a noun or a number") }
        if text.contains("\u{2014}") || hasDashedEnDash(text) || text.contains(" - ") || text.contains("--") {
            issues.append("has a dash; use a period or a comma")
        }
        if text.contains(where: Self.isEmoji) { issues.append("has an emoji; use an icon or nothing") }
        if lower.contains("lorem") || lower.contains("ipsum") || fillerText.contains(lower.trimmingCharacters(in: .whitespacesAndNewlines)) {
            issues.append("is filler; write real content for this product")
        }
        let bare = lower.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        if isButton, vagueButtons.contains(bare) { issues.append("is a vague button; name the action, like \"Book table\"") }
        if isTitleCase(straight) { issues.append("is in Title Case; use sentence case") }
        // "Fast. Simple. Secure."
        let fragments = straight.split(separator: ".").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if straight.hasSuffix("."), fragments.count == 3, fragments.allSatisfy({ $0.split(separator: " ").count <= 2 }) {
            issues.append("is a triplet of slogans; make one specific claim")
        }
        return issues
    }

    /// An en dash in a range of numbers or times ("6:00 – 8:00") is right; anywhere else it's a dash.
    private static func hasDashedEnDash(_ text: String) -> Bool {
        let characters = Array(text)
        for (index, character) in characters.enumerated() where character == "\u{2013}" {
            let before = characters[..<index].last { $0 != " " }
            let after = characters[(index + 1)...].first { $0 != " " }
            let isRange = (before?.isNumber == true || before == "M") && after?.isNumber == true
            if !isRange { return true }
        }
        return false
    }

    private static func isEmoji(_ character: Character) -> Bool {
        let scalars = character.unicodeScalars
        guard let first = scalars.first else { return false }
        return first.properties.isEmojiPresentation || (first.properties.isEmoji && scalars.contains { $0.value == 0xFE0F })
    }

    private static func isTitleCase(_ text: String) -> Bool {
        let words = text.split(separator: " ").filter { $0.first?.isLetter == true }
        guard words.count >= 3, text != text.uppercased() else { return false }
        let capitalized = words.map { $0.first?.isUppercase == true }
        guard capitalized.allSatisfy(\.self) else { return false }
        // Proper names are capitalized too, so ask for a small word or a long run.
        let hasSmallWord = words.dropFirst().contains { smallWords.contains($0.lowercased()) }
        return hasSmallWord || words.count >= 5
    }

    private func copy(_ root: DesignNode) -> [String] {
        var items: [String] = []
        var seen = Set<String>()
        root.walk { node in
            guard !node.isHidden else { return }
            for text in [node.text, node.label, node.placeholder].compactMap(\.self) where !text.isEmpty && seen.insert(text).inserted {
                let issues = Self.copyIssues(text, isButton: node.kind == .button)
                if !issues.isEmpty { items.append("\(Self.quoted(text)) \(issues.joined(separator: ", and "))") }
            }
        }
        return items.map { "copy: \($0)." }
    }

    // MARK: Wording

    static func quoted(_ text: String) -> String {
        let line = text.replacingOccurrences(of: "\n", with: " ")
        return "\"\(line.count > 40 ? String(line.prefix(39)) + "…" : line)\""
    }

    static func number(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }

    static func listed(_ items: [String], limit: Int) -> String {
        let shown = items.prefix(limit).joined(separator: "; ")
        return items.count > limit ? "\(shown); and \(items.count - limit) more" : shown
    }
}

// MARK: - Measured from the layout

/// Where each element of a screen ended up, written down while SwiftUI lays it out. Only the lint sets
/// one, so the canvas pays nothing for it.
final class DesignLayoutProbe {
    static let space = "designLayoutProbe"
    private(set) var frames: [[Int]: CGRect] = [:]

    func record(_ path: [Int], _ frame: CGRect) { frames[path] = frame }

    func reader(for path: [Int]) -> some View {
        GeometryReader { proxy in
            let _ = self.record(path, proxy.frame(in: .named(Self.space)))
            Color.clear
        }
    }
}

extension EnvironmentValues {
    @Entry var designLayoutProbe: DesignLayoutProbe? = nil
}

/// The checks that need the real layout: elements past the screen's edges, cut off at the bottom,
/// overlapping, labels cut short, and tap targets too small for a finger.
enum DesignLayoutLint {
    static func problems(in document: DesignDocument, screen name: String? = nil) -> [String] {
        guard name?.lowercased() != "kit" else { return [] }
        let theme = DesignTheme(document: document)
        return document.screens
            .filter { $0.error == nil && $0.root != nil && (name == nil || $0.id == name || $0.name.lowercased() == name?.lowercased()) }
            .flatMap { screen in problems(of: screen, theme: theme, document: document).map { "\(screen.id): \($0)" } }
    }

    static func problems(of screen: DesignScreen, theme: DesignTheme, document: DesignDocument) -> [String] {
        guard let root = screen.root else { return [] }
        let probe = DesignLayoutProbe()
        let view = DesignScreenView(screen: screen, theme: theme)
            .environment(\.designLayoutProbe, probe)
            .background { probe.reader(for: [-1]) }
            .coordinateSpace(.named(DesignLayoutProbe.space))
            .fixedSize()
        ImageRenderer(content: view).render { _, _ in }
        guard let outer = probe.frames[[-1]], !probe.frames.isEmpty else { return [] }
        return Measured(screen: screen, root: root, frames: probe.frames, outer: outer, document: document).problems()
    }
}

private struct Measured {
    let screen: DesignScreen
    let root: DesignNode
    let frames: [[Int]: CGRect]
    let document: DesignDocument
    /// The device's screen, without its bezel or browser bar.
    let content: CGRect

    init(screen: DesignScreen, root: DesignNode, frames: [[Int]: CGRect], outer: CGRect, document: DesignDocument) {
        self.screen = screen
        self.root = root
        self.document = document
        // Layout doesn't see an `x`/`y` nudge, so move each frame by its own and its parents' nudges.
        var placed: [[Int]: CGRect] = [:]
        func place(_ node: DesignNode, by offset: CGSize) {
            let offset = CGSize(width: offset.width + (node.x ?? 0), height: offset.height + (node.y ?? 0))
            if let frame = frames[node.path] { placed[node.path] = frame.offsetBy(dx: offset.width, dy: offset.height) }
            for child in node.visibleChildren { place(child, by: offset) }
        }
        place(root, by: .zero)
        self.frames = placed
        let width = screen.device.width
        // A browser's bar sits on top; every other frame is even all round.
        let height = screen.device.height ?? outer.height
        let top = screen.device.chrome == .browser ? outer.maxY - height : outer.midY - height / 2
        content = CGRect(x: outer.midX - width / 2, y: top, width: width, height: height)
    }

    private var isPhone: Bool { screen.device.width < 600 }

    func problems() -> [String] {
        var edges: [String] = [], cut: [String] = [], overlaps: [String] = [], targets: [String] = [], clipped: [String] = [], island: [String] = []
        var lowest = content.maxY
        func walk(_ node: DesignNode, clippedAbove: Bool, offEdge: Bool) {
            guard let frame = frames[node.path], node.kind != .spacer else { return }
            let name = DesignLint.quoted(node.layerName)
            var offEdge = offEdge
            // A carousel runs off the edge on purpose.
            if !clippedAbove, !offEdge, !node.clips, frame.width > 0, Self.hasContent(node) {
                let past = max(content.minX - frame.minX, frame.maxX - content.maxX)
                if past > 1 {
                    edges.append("\(name) by \(Int(past.rounded())) pt")
                    offEdge = true
                }
            }
            if Self.isLeaf(node), !clippedAbove {
                lowest = max(lowest, frame.maxY)
                if screen.device.height != nil, frame.maxY > content.maxY + 1 { cut.append(name) }
                if screen.device.chrome == .phone, !screen.safeArea, frame.minY < content.minY + statusBar, frame.maxY > content.minY {
                    island.append(name)
                }
            }
            if node.kind == .button { button(node, frame, name, targets: &targets, clipped: &clipped) }
            if node.kind == .text { text(node, frame, name, clipped: &clipped) }
            let shown = node.visibleChildren.filter { $0.kind != .spacer && $0.kind != .divider }
            if node.kind == .row || node.kind == .column || node.kind == .grid, (node.gap ?? 0) >= 0, shown.count <= 60 {
                for (index, one) in shown.enumerated() {
                    for other in shown[(index + 1)...] {
                        guard let a = frames[one.path], let b = frames[other.path] else { continue }
                        let both = a.intersection(b)
                        if !both.isNull, both.width > 1, both.height > 1 { overlaps.append("\(DesignLint.quoted(one.layerName)) and \(DesignLint.quoted(other.layerName))") }
                    }
                }
            }
            for child in node.visibleChildren { walk(child, clippedAbove: clippedAbove || node.clips, offEdge: offEdge) }
        }
        walk(root, clippedAbove: false, offEdge: false)

        var found: [String] = []
        if !edges.isEmpty { found.append("past the screen's edge: \(DesignLint.listed(edges, limit: 3)). Let text wrap with \"width\": \"fill\", or remove something from the row.") }
        if !cut.isEmpty {
            found.append("cut off at the bottom, \(Int((lowest - content.maxY).rounded())) pt too tall: \(DesignLint.listed(cut, limit: 3)). Make room, or give the screen \"height\": \"auto\" if it scrolls.")
        }
        if !overlaps.isEmpty { found.append("overlapping: \(DesignLint.listed(overlaps, limit: 3)).") }
        if !clipped.isEmpty { found.append("text cut short: \(DesignLint.listed(clipped, limit: 3)). Shorten it or give it room.") }
        if !targets.isEmpty {
            found.append("tap targets under \(Int(minimumTarget)) pt: \(DesignLint.listed(targets, limit: 3)). Make them at least \(Int(minimumTarget)) × \(Int(minimumTarget)).")
        }
        if !island.isEmpty { found.append("under the status bar: \(DesignLint.listed(island, limit: 3)). Move it \(Int(statusBar)) pt down, or turn safeArea on.") }
        return found
    }

    /// The same space DesignScreenView keeps for a phone's status bar.
    private var statusBar: Double { (screen.device.height ?? 852) < 700 ? 20 : 54 }

    private var minimumTarget: Double { screen.device.chrome == .android ? 48 : 44 }

    private func button(_ node: DesignNode, _ frame: CGRect, _ name: String, targets: inout [String], clipped: inout [String]) {
        let variant = node.variant?.lowercased() ?? "primary"
        if isPhone, variant != "link" {
            let isIconOnly = node.text?.isEmpty ?? true
            if frame.height < minimumTarget - 0.5 || (isIconOnly && frame.width < minimumTarget - 0.5) {
                targets.append("\(name) is \(Int(frame.width.rounded())) × \(Int(frame.height.rounded()))")
            }
        }
        guard let text = node.text, !text.isEmpty else { return }
        let font = font(node, size: node.size ?? 16, weight: node.weight ?? "semibold")
        let padding = node.padding.map { $0.left + $0.right } ?? (variant == "link" ? 0 : 36)
        let icon = node.icon == nil ? 0 : ((node.size ?? 16) + 1) * 1.2 + 8
        let room = frame.width - padding - icon
        let needed = (text as NSString).size(withAttributes: [.font: font]).width
        if needed > room * 1.05 + 2 { clipped.append("\(name) needs \(Int(needed.rounded())) pt and has \(Int(max(room, 0).rounded()))") }
    }

    private func text(_ node: DesignNode, _ frame: CGRect, _ name: String, clipped: inout [String]) {
        guard let text = node.text, !text.isEmpty, frame.width > 0 else { return }
        let size = node.size ?? 15
        let font = font(node, size: size, weight: node.weight)
        if let lines = node.lines, lines > 0 {
            let attributed = NSAttributedString(string: text, attributes: [.font: font, .kern: node.tracking ?? 0])
            // AppKit measures a little wider than SwiftUI draws, so allow for it.
            let height = attributed.boundingRect(with: NSSize(width: frame.width * 1.05 + 2, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin]).height
            let needed = Int((height / NSLayoutManager().defaultLineHeight(for: font)).rounded())
            if needed > lines { clipped.append("\(name) needs \(needed) lines and is limited to \(lines)") }
        }
        if frame.width < size * 4, text.count > 12, text.contains(" ") {
            clipped.append("\(name) is squeezed into \(Int(frame.width.rounded())) pt and wraps word by word")
        }
    }

    private func font(_ node: DesignNode, size: Double, weight: String?) -> NSFont {
        let family = (node.font ?? document.font)?.lowercased()
        let weight: NSFont.Weight = switch weight?.lowercased() {
        case "thin", "100": .thin
        case "light", "300": .light
        case "medium", "500": .medium
        case "semibold", "600": .semibold
        case "bold", "700": .bold
        case "heavy", "800": .heavy
        case "black", "900": .black
        default: .regular
        }
        let system = NSFont.systemFont(ofSize: size, weight: weight)
        func design(_ design: NSFontDescriptor.SystemDesign) -> NSFont {
            system.fontDescriptor.withDesign(design).flatMap { NSFont(descriptor: $0, size: size) } ?? system
        }
        switch family {
        case nil, "sans", "system", "sf", "sf pro":
            return system
        case "rounded":
            return design(.rounded)
        case "serif", "new york":
            return design(.serif)
        case "mono", "monospace", "code":
            return .monospacedSystemFont(ofSize: size, weight: weight)
        default:
            return NSFont(name: node.font ?? document.font ?? "", size: size) ?? .systemFont(ofSize: size, weight: weight)
        }
    }

    /// Text, controls and icons: what a reader loses when it's cut.
    private static func isLeaf(_ node: DesignNode) -> Bool {
        [.text, .button, .input, .icon, .toggle].contains(node.kind)
    }

    private static func hasContent(_ node: DesignNode) -> Bool {
        var found = false
        node.walk { if !$0.isHidden, isLeaf($0) { found = true } }
        return found
    }
}
