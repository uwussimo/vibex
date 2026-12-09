import Foundation
import Testing
@testable import Vibex

@MainActor @Suite struct DesignLintTests {
    /// A design folder with one screen holding `root`, on an iPhone unless `screen` says otherwise.
    private func document(root: String, screen: String = "", design: String? = nil) throws -> DesignDocument {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("vibex-lint-\(UUID().uuidString)/\(DesignDocument.folderName)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("screens"), withIntermediateDirectories: true)
        if let design { try design.write(to: folder.appendingPathComponent("design.json"), atomically: true, encoding: .utf8) }
        let file = #"{"name":"Home"\#(screen.isEmpty ? "" : "," + screen),"root":\#(root)}"#
        try file.write(to: folder.appendingPathComponent("screens/01-home.json"), atomically: true, encoding: .utf8)
        return DesignDocument.load(folder: folder)
    }

    private func lint(_ root: String, screen: String = "", design: String? = nil) throws -> [String] {
        DesignLint(document: try document(root: root, screen: screen, design: design)).problems()
    }

    private func layout(_ root: String, screen: String = "") throws -> [String] {
        DesignLayoutLint.problems(in: try document(root: root, screen: screen))
    }

    @Test func `the design chat is given the craft rules after the brief`() {
        #expect(DesignModel.craftBrief.contains("## The review loop"))
        let model = DesignModel(project: FileManager.default.temporaryDirectory.appendingPathComponent("lint-\(UUID().uuidString)"), environment: [:], resuming: nil)
        let line = ClaudeChatModel.commandLine(resume: nil, mode: model.chat.mode, model: "", extra: model.chat.extraArguments)
        #expect(line.contains("# Design craft"))
    }

    // MARK: Contrast

    @Test func `pale text on white is reported with its ratio, dark text isn't`() throws {
        let problems = try lint(##"{"type":"column","children":[{"type":"text","text":"Due today","color":"#BBBBBB"},{"type":"text","text":"Rent","color":"#222222"}]}"##)
        let line = try #require(problems.first { $0.contains("low contrast") })
        #expect(line.hasPrefix("01-home.json"))
        #expect(line.contains("\"Due today\"") && line.contains("needs 4.5:1"))
        #expect(!line.contains("Rent"))
    }

    @Test func `contrast is measured against the nearest fill and a button's own color`() throws {
        let design = ##"{"tokens":{"primary":"#FFB020","onPrimary":"#FFFFFF"}}"##
        let problems = try lint(##"{"type":"column","fill":"#111111","children":[{"type":"text","text":"Night mode","color":"#FFFFFF"},{"type":"button","text":"Book table"}]}"##, design: design)
        let line = try #require(problems.first { $0.contains("low contrast") })
        #expect(line.contains("\"Book table\"") && line.contains("$onPrimary on $primary"))
        #expect(!line.contains("Night mode"))
    }

    @Test func `large text needs 3 to 1, and faded or over-picture text is left out`() throws {
        // #959595 on white is about 3:1: fine for a 28 pt title, not for body text.
        let problems = try lint(##"{"type":"column","children":[{"type":"text","text":"Big","size":28,"color":"#949494"},{"type":"text","text":"Off","color":"#DDDDDD","opacity":0.4},{"type":"layer","children":[{"type":"image"},{"type":"text","text":"Over art","color":"#FFFFFF"}]}]}"##)
        #expect(!problems.contains { $0.contains("low contrast") })
        #expect(DesignLint.ratio(DesignColor.RGBA(red: 0, green: 0, blue: 0, alpha: 1), DesignColor.RGBA(red: 1, green: 1, blue: 1, alpha: 1)) > 20.9)
    }

    // MARK: Spacing, type and hierarchy

    @Test func `spacing off the 4 pt grid names the value and the element`() throws {
        let problems = try lint(#"{"type":"column","name":"Header","gap":10,"padding":16,"children":[{"type":"row","gap":12,"padding":[2,8],"children":[]}]}"#, design: #"{"tokens":{"spacing":{"md":14,"lg":24}}}"#)
        #expect(problems.contains { $0.contains("gap 10 in \"Header\"") })
        #expect(!problems.contains { $0.contains("gap 12") || $0.contains("padding 2") })
        #expect(problems.contains { $0.hasPrefix("design.json") && $0.contains("$md is 14") && !$0.contains("$lg") })
    }

    @Test func `too many text sizes and tiny text are reported`() throws {
        let sizes = [10, 13, 15, 17, 20, 22, 28, 34].map { #"{"type":"text","text":"Size \#($0)","size":\#($0)}"# }.joined(separator: ",")
        let problems = try lint(#"{"type":"column","children":[\#(sizes)]}"#)
        #expect(problems.contains { $0.contains("8 text sizes") })
        #expect(problems.contains { $0.contains("too small") && $0.contains("\"Size 10\" is 10 pt") })
    }

    @Test func `more than one primary action is reported`() throws {
        let two = try lint(#"{"type":"column","children":[{"type":"button","text":"Pay $40"},{"type":"button","text":"Save card"},{"type":"button","text":"Cancel","variant":"ghost"}]}"#)
        #expect(two.contains { $0.contains("2 primary buttons") && $0.contains("Pay $40") && !$0.contains("Cancel") })
        let one = try lint(#"{"type":"column","children":[{"type":"button","text":"Pay $40"},{"type":"button","text":"Save card","variant":"secondary"}]}"#)
        #expect(!one.contains { $0.contains("primary buttons") })
    }

    // MARK: Copy

    @Test(arguments: [
        ("Unlock the power of your pantry", "unlock the power"),
        ("Seamlessly plan meals", "seamlessly"),
        ("Dinner at 8 — table for two", "dash"),
        ("Fresh picks 🥑", "emoji"),
        ("Plan Your Week Ahead", "Title Case"),
        ("Fast. Simple. Secure.", "triplet"),
        ("Lorem ipsum dolor", "filler"),
    ])
    func `sloppy copy is named with what to do`(text: String, issue: String) throws {
        let problems = try lint(#"{"type":"column","children":[{"type":"text","text":"\#(text)"}]}"#)
        #expect(problems.contains { $0.contains("copy:") && $0.contains(issue) })
    }

    @Test func `vague buttons are reported and specific copy passes`() throws {
        #expect(DesignLint.copyIssues("Get started", isButton: true).contains { $0.contains("vague button") })
        #expect(DesignLint.copyIssues("Get started", isButton: false).isEmpty)
        for fine in ["Book table", "Groceries from Nur Market in 25 minutes", "New York Times", "Saves 3 hours a week", "Sign-in code", "6:00 – 8:00 AM"] {
            #expect(DesignLint.copyIssues(fine, isButton: true).isEmpty, "\(fine)")
        }
    }

    // MARK: Measured

    @Test func `a row wider than the phone runs past its edge`() throws {
        let problems = try layout(#"{"type":"row","name":"Chips","gap":8,"children":[{"type":"text","text":"Breakfast","width":160},{"type":"text","text":"Lunch","width":160},{"type":"text","text":"Dinner","width":160}]}"#)
        #expect(problems.contains { $0.contains("past the screen's edge") && $0.contains("\"Chips\"") })
    }

    @Test func `a carousel that clips may run off the edge`() throws {
        let problems = try layout(#"{"type":"row","overflow":"clip","gap":8,"children":[{"type":"text","text":"One","width":200},{"type":"text","text":"Two","width":200},{"type":"text","text":"Three","width":200}]}"#)
        #expect(!problems.contains { $0.contains("past the screen's edge") })
    }

    @Test func `content taller than the device is cut off at the bottom`() throws {
        let problems = try layout(#"{"type":"column","children":[{"type":"image","height":900},{"type":"text","text":"Checkout total"}]}"#)
        #expect(problems.contains { $0.contains("cut off at the bottom") && $0.contains("\"Checkout total\"") })
        let web = try layout(#"{"type":"column","children":[{"type":"image","height":1400},{"type":"text","text":"Footer"}]}"#, screen: #""device":"desktop","height":"auto""#)
        #expect(!web.contains { $0.contains("cut off") })
    }

    @Test func `small buttons on a phone are too small to tap`() throws {
        let problems = try layout(#"{"type":"column","children":[{"type":"button","text":"Add","height":32},{"type":"button","text":"Pay $40"}]}"#)
        let line = try #require(problems.first { $0.contains("tap targets") })
        #expect(line.contains("\"Add\"") && !line.contains("Pay"))
        let desktop = try layout(#"{"type":"column","children":[{"type":"button","text":"Add","height":32}]}"#, screen: #""device":"desktop""#)
        #expect(!desktop.contains { $0.contains("tap targets") })
    }

    @Test func `labels and limited text that don't fit are cut short`() throws {
        let problems = try layout(#"{"type":"column","children":[{"type":"button","text":"Reserve a table for this Friday","width":140},{"type":"text","text":"A long description of the tasting menu that goes on for a while","lines":1}]}"#)
        let line = try #require(problems.first { $0.contains("text cut short") })
        #expect(line.contains("\"Reserve a table") && line.contains("limited to 1"))
    }

    @Test func `siblings nudged onto each other overlap`() throws {
        let problems = try layout(#"{"type":"column","children":[{"type":"text","text":"Total","name":"Total"},{"type":"text","text":"$40","name":"Price","y":-10}]}"#)
        #expect(problems.contains { $0.contains("overlapping") && $0.contains("\"Total\"") && $0.contains("\"Price\"") })
    }

    @Test func `text under the status bar is reported when the safe area is off`() throws {
        let problems = try layout(#"{"type":"column","children":[{"type":"text","text":"Today"}]}"#, screen: #""safeArea":false"#)
        #expect(problems.contains { $0.contains("under the status bar") })
        #expect(try !layout(#"{"type":"column","children":[{"type":"text","text":"Today"}]}"#).contains { $0.contains("status bar") })
    }
}
