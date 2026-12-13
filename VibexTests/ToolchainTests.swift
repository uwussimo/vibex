import Foundation
import Testing
@testable import Vibex

@Suite struct ToolchainTests {
    /// A fake Xcode.app with SimulatorKit at `relativeFramework` inside Contents/; returns its Developer folder.
    private func fakeXcode(frameworkAt relativeFramework: String?) throws -> String {
        let contents = FileManager.default.temporaryDirectory
            .appendingPathComponent("ToolchainTests-\(UUID().uuidString)/Xcode.app/Contents")
        let developer = contents.appendingPathComponent("Developer")
        try FileManager.default.createDirectory(at: developer, withIntermediateDirectories: true)
        if let relativeFramework {
            try FileManager.default.createDirectory(
                at: contents.appendingPathComponent(relativeFramework), withIntermediateDirectories: true)
        }
        return developer.path
    }

    @Test func findsSimulatorKitInDeveloperPrivateFrameworks() throws {
        let developer = try fakeXcode(frameworkAt: "Developer/Library/PrivateFrameworks/SimulatorKit.framework")
        let found = Toolchain.simulatorKit(inDeveloperDir: developer)
        #expect(found?.hasSuffix("/Developer/Library/PrivateFrameworks/SimulatorKit.framework") == true)
    }

    @Test func findsSimulatorKitInSharedFrameworksOfXcode27() throws {
        let developer = try fakeXcode(frameworkAt: "SharedFrameworks/SimulatorKit.framework")
        let found = Toolchain.simulatorKit(inDeveloperDir: developer)
        #expect(found?.hasSuffix("/Xcode.app/Contents/SharedFrameworks/SimulatorKit.framework") == true)
        #expect(found?.contains("..") == false)
    }

    @Test func noSimulatorKitMeansNotAnXcode() throws {
        let developer = try fakeXcode(frameworkAt: nil)
        #expect(Toolchain.simulatorKit(inDeveloperDir: developer) == nil)
    }
}
