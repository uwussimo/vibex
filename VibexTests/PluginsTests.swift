import Foundation
import Testing
@testable import Vibex

/// Small copies of the files Claude Code keeps in `~/.claude/plugins`, shaped like the real ones.
enum PluginFixtures {
    static let directory = """
    {"schemaVersion": 2, "fetchedAt": "2026-12-09T07:55:51.320Z",
     "listings": [
      {"id": "plugin_A", "name": "Superpowers", "manifest_name": "x", "updated_time": "2026-11-12T19:07:06.693766Z",
       "summary": "Core skills library for Claude Code: TDD, debugging", "release": {"version": "7.0.2"}, "links": {},
       "surfaces": ["claude_code", "cowork", "claude_ai"],
       "source": {"type": "directory", "repository": {"url": "https://github.com/obra/superpowers", "reviewed_commit": "22f0b463e7a5e579904dd6211a520321035526f7"}},
       "checks": {"review": {"state": "done", "by": {"type": "partner"}}}},
      {"id": "plugin_B", "name": "frontend-design", "updated_time": "2026-10-01T10:00:00Z", "summary": "Frontend design skill for UI/UX implementation",
       "links": {}, "surfaces": ["claude_code", "cowork", "claude_ai"],
       "source": {"type": "directory", "repository": {"url": "https://github.com/anthropics/claude-plugins-official", "path": "plugins/frontend-design", "reviewed_commit": "97d48671a0c2549d39b604f82d76fbd4e73e9d6a"}},
       "checks": {"review": {"state": "done", "by": {"type": "anthropic"}}}},
      {"id": "plugin_C", "name": "Humanizer", "updated_time": "2026-12-01T00:00:00Z", "summary": "Rewrite AI-sounding text",
       "links": {"documentation": "https://humanizer.example.com/docs"}, "surfaces": ["claude_code"],
       "publisher": {"name": "Blader"},
       "source": {"type": "directory", "repository": {"url": "https://github.com/blader/humanizer.git", "reviewed_commit": "225a6f39ac85f76ee48dbad772ea4abe4ed6c9d8"}},
       "checks": {"review": {"state": "none"}}},
      {"id": "plugin_D", "name": "QuickBooks", "updated_time": "2026-12-08T01:36:48Z", "summary": "Bookkeeping with an MCP server",
       "links": {}, "surfaces": ["cowork", "claude_ai"],
       "source": {"type": "directory", "repository": {"url": "https://github.com/intuit/qb", "reviewed_commit": "0be2c5a50be2c5a50be2c5a50be2c5a50be2c5a5"}},
       "checks": {"review": {"state": "none"}}},
      {"id": "plugin_E", "name": "Unpinned", "summary": "No reviewed commit", "links": {}, "surfaces": [],
       "source": {"type": "directory", "repository": {"url": "https://github.com/x/unpinned"}}, "checks": {"review": {"state": "none"}}},
      {"name": "row without an id"}
     ],
     "entryNames": {"plugin_A": "superpowers", "plugin_B": "frontend-design", "plugin_C": "humanizer-blader", "plugin_D": "quickbooks", "plugin_E": "unpinned"},
     "entryNameClaims": {"plugin_C": {"repositoryKey": "github.com/blader/humanizer#", "lastSeen": "2026-12-09T07:55:51.320Z"}}}
    """

    static let known = """
    {"claude-plugins-official": {"source": {"source": "github", "repo": "anthropics/claude-plugins-official"},
                                 "installLocation": "%ROOT%/plugins/marketplaces/claude-plugins-official"}}
    """

    static let marketplace = """
    {"name": "claude-plugins-official", "plugins": [
      {"name": "frontend-design", "description": "Frontend design", "author": {"name": "Anthropic"}, "category": "development",
       "source": "./plugins/frontend-design", "homepage": "https://github.com/anthropics/claude-plugins-public/tree/main/plugins/frontend-design"},
      {"name": "sentry", "description": "Sentry error monitoring with an MCP server", "author": {"name": "Sentry"}, "category": "monitoring",
       "source": {"source": "url", "url": "https://github.com/getsentry/sentry-for-claude.git"}, "homepage": "https://sentry.io"},
      {"name": "broken", "source": 42}
    ]}
    """

    static let catalog = """
    {"version": 1, "fetchedAt": "2026-10-16T13:24:31.043Z", "catalog": {"generated_at": "x", "plugins": {
      "frontend-design@claude-plugins-official": {"plugin": "frontend-design",
        "tokens": {"claude-opus-4-7": {"always_on": 120, "on_invoke": 4200}, "claude-sonnet-4-6": {"always_on": 90, "on_invoke": 3900}},
        "components": {"commands": [], "agents": [], "skills": [{"name": "frontend-design", "chars": {"always_on": 400, "on_invoke": 9000}}],
                       "hooks": [], "mcpServers": [], "lspServers": []},
        "unique_installs": 1266133, "last_updated": "2026-05-12T09:29:59-07:00"},
      "sentry@claude-plugins-official": {"plugin": "sentry", "tokens": {"claude-opus-4-7": {"always_on": 300, "on_invoke": 0}},
        "components": {"commands": [{"name": "seer"}], "agents": [], "skills": [], "hooks": ["PreToolUse"], "mcpServers": ["sentry"], "lspServers": []},
        "unique_installs": 50000, "last_updated": "2026-11-30T00:00:00Z"}
    }}}
    """

    /// A scratch `~/.claude` holding the fixtures.
    static func claudeFolder(directory: String? = PluginFixtures.directory) throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("plugins-\(UUID().uuidString)", isDirectory: true)
        let plugins = root.appendingPathComponent("plugins")
        let official = plugins.appendingPathComponent("marketplaces/claude-plugins-official/.claude-plugin")
        try FileManager.default.createDirectory(at: official, withIntermediateDirectories: true)
        if let directory { try Data(directory.utf8).write(to: plugins.appendingPathComponent("plugin-directory-cache-v2.json")) }
        try Data(known.replacingOccurrences(of: "%ROOT%", with: root.path).utf8).write(to: plugins.appendingPathComponent("known_marketplaces.json"))
        try Data(marketplace.utf8).write(to: official.appendingPathComponent("marketplace.json"))
        try Data(catalog.utf8).write(to: plugins.appendingPathComponent("plugin-catalog-cache.json"))
        return root
    }
}

@MainActor @Suite struct PluginsTests {
    // MARK: Parsing

    @Test func `directory listings take Claude Code's install names`() throws {
        let parsed = try #require(PluginDirectory.parseDirectory(Data(PluginFixtures.directory.utf8)))
        #expect(parsed.listings.map(\.id) == [
            "superpowers@anthropic-plugin-directory", "frontend-design@anthropic-plugin-directory",
            "humanizer-blader@anthropic-plugin-directory", "quickbooks@anthropic-plugin-directory", "unpinned@anthropic-plugin-directory",
        ])
        let humanizer = parsed.listings[2]
        #expect(humanizer.title == "Humanizer")
        #expect(humanizer.publisher == "Blader")
        #expect(humanizer.repositoryKey == "github.com/blader/humanizer#")
        #expect(humanizer.repository?.absoluteString == "https://github.com/blader/humanizer")
        #expect(humanizer.homepage?.absoluteString == "https://humanizer.example.com/docs")
        #expect(humanizer.installCommand == "claude plugin install humanizer-blader@anthropic-plugin-directory")
        #expect(parsed.listings.map(\.review) == [.partner, .anthropic, .none, .none, .none])
        #expect(parsed.listings[1].repository?.absoluteString == "https://github.com/anthropics/claude-plugins-official/tree/HEAD/plugins/frontend-design")
        #expect(parsed.fetchedAt == PluginDirectory.parseDate("2026-12-09T07:55:51Z"))
    }

    @Test func `only listings Claude Code accepts are installable`() throws {
        let listings = try #require(PluginDirectory.parseDirectory(Data(PluginFixtures.directory.utf8))).listings
        // Cowork/claude.ai only, and a listing without a reviewed commit, aren't for Claude Code.
        #expect(listings.map(\.worksInClaudeCode) == [true, true, true, false, false])
    }

    @Test func `dates with microseconds or offsets parse`() {
        #expect(PluginDirectory.parseDate("2026-11-12T19:07:06.693766Z") == PluginDirectory.parseDate("2026-11-12T19:07:06Z"))
        #expect(PluginDirectory.parseDate("2026-05-12T09:29:59-07:00") == PluginDirectory.parseDate("2026-05-12T16:29:59Z"))
        #expect(PluginDirectory.parseDate("not a date") == nil)
    }

    @Test func `an unknown schema reads as unreadable`() throws {
        #expect(PluginDirectory.parseDirectory(Data(#"{"schemaVersion": 3, "listings": []}"#.utf8)) == nil)
        let root = try PluginFixtures.claudeFolder(directory: "{ half written")
        defer { try? FileManager.default.removeItem(at: root) }
        let catalog = PluginDirectory.read(pluginsFolder: root.appendingPathComponent("plugins"))
        #expect(catalog.directory == .unreadable)
        // The marketplaces still show.
        #expect(catalog.listings.map(\.id) == ["frontend-design@claude-plugins-official", "sentry@claude-plugins-official"])
    }

    @Test func `without the directory, the marketplaces are what's on offer`() throws {
        let root = try PluginFixtures.claudeFolder(directory: nil)
        defer { try? FileManager.default.removeItem(at: root) }
        let catalog = PluginDirectory.read(pluginsFolder: root.appendingPathComponent("plugins"))
        #expect(catalog.directory == .missing)
        #expect(catalog.fetchedAt == nil)
        let sentry = try #require(catalog.listings.last)
        #expect(sentry.contents?.mcpServers == ["sentry"])
        #expect(sentry.installs == 50000)
        #expect(sentry.repository?.absoluteString == "https://github.com/getsentry/sentry-for-claude")
    }

    @Test func `marketplace entries enrich the directory listing with the same source`() throws {
        let root = try PluginFixtures.claudeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let catalog = PluginDirectory.read(pluginsFolder: root.appendingPathComponent("plugins"))
        #expect(catalog.directory == .loaded)
        #expect(catalog.marketplaces == ["claude-plugins-official"])
        // frontend-design is in both; sentry only in the marketplace, so it comes after the directory.
        #expect(catalog.listings.map(\.id) == [
            "superpowers@anthropic-plugin-directory", "frontend-design@anthropic-plugin-directory",
            "humanizer-blader@anthropic-plugin-directory", "quickbooks@anthropic-plugin-directory", "unpinned@anthropic-plugin-directory",
            "sentry@claude-plugins-official",
        ])
        let design = catalog.listings[1]
        #expect(design.aliases == ["frontend-design@claude-plugins-official"])
        #expect(design.category == "development")
        #expect(design.publisher == "Anthropic")
        #expect(design.contents?.skills == ["frontend-design"])
        #expect(design.installs == 1_266_133)
        // The larger model's cost.
        #expect(design.tokens == PluginTokens(alwaysOn: 120, onInvoke: 4200))
        #expect(catalog.categories == ["development", "monitoring"])
    }

    @Test func `repository keys match the way Claude Code writes them`() {
        #expect(PluginDirectory.repositoryKey(url: "https://GitHub.com/Owner/Repo.git/", path: "./plugins/x/") == "github.com/owner/repo#plugins/x")
        #expect(PluginDirectory.repositoryKey(url: "https://github.com/blader/humanizer", path: nil) == "github.com/blader/humanizer#")
        #expect(PluginDirectory.fallbackName("Small Business!") == "small-business")
    }

    // MARK: Search, filters, sort

    private func listings() throws -> [PluginListing] {
        let root = try PluginFixtures.claudeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        return PluginDirectory.read(pluginsFolder: root.appendingPathComponent("plugins")).listings
    }

    @Test func `search matches name, summary and publisher, best names first`() throws {
        let all = try listings()
        #expect(PluginBrowse.results(all, query: PluginQuery(text: "blader")).map(\.name) == ["humanizer-blader"])
        #expect(PluginBrowse.results(all, query: PluginQuery(text: "TDD debugging")).map(\.name) == ["superpowers"])
        // "design" starts frontend-design's summary words but not its name; still a name match beats a summary one.
        let design = PluginBrowse.results(all, query: PluginQuery(text: "design"))
        #expect(design.first?.name == "frontend-design")
        #expect(PluginBrowse.results(all, query: PluginQuery(text: "zzzz")).isEmpty)
    }

    @Test func `filters narrow by review, contents and Claude Code`() throws {
        let all = try listings()
        func names(_ filters: Set<PluginFilter>, category: String? = nil) -> [String] {
            PluginBrowse.results(all, query: PluginQuery(filters: filters, category: category)).map(\.name)
        }
        #expect(names([]).count == 6)
        #expect(names([.claudeCode]) == ["superpowers", "frontend-design", "humanizer-blader", "sentry"])
        #expect(names([.reviewed]) == ["superpowers", "frontend-design"])
        #expect(names([.anthropic]) == ["frontend-design"])
        // Sentry's contents are known; QuickBooks only says so in its description.
        #expect(names([.mcpServers]) == ["quickbooks", "sentry"])
        #expect(names([.mcpServers, .claudeCode]) == ["sentry"])
        // Known contents win over the description: frontend-design ships a skill and says nothing of one.
        #expect(names([.skills]) == ["superpowers", "frontend-design"])
        #expect(names([.commands]) == ["sentry"])
        #expect(names([], category: "monitoring") == ["sentry"])
    }

    @Test func `sorts by the directory's order, installs, updates or name`() throws {
        let all = try listings()
        func order(_ sort: PluginSort) -> [String] {
            PluginBrowse.results(all, query: PluginQuery(filters: [.claudeCode], sort: sort)).map(\.name)
        }
        #expect(order(.popular) == ["superpowers", "frontend-design", "humanizer-blader", "sentry"])
        // Unknown counts last, in the directory's order.
        #expect(order(.installs) == ["frontend-design", "sentry", "superpowers", "humanizer-blader"])
        // Newest first: Dec 1, Nov 30, Nov 12, Oct 1.
        #expect(order(.updated) == ["humanizer-blader", "sentry", "superpowers", "frontend-design"])
        #expect(order(.name) == ["frontend-design", "Humanizer", "sentry", "Superpowers"].map { title in all.first { $0.title == title }!.name })
    }

    @Test func `MCP mentions are whole words`() {
        func listing(_ summary: String) -> PluginListing {
            PluginListing(id: "x@m", name: "x", title: "X", summary: summary, marketplace: "m", rank: 0)
        }
        #expect(listing("Includes the Mobbin MCP and a skill").hasMCPServers)
        #expect(listing("Two MCPs for your data").hasMCPServers)
        #expect(!listing("Notes on McPherson's work").hasMCPServers)
        #expect(listing("A Model Context Protocol server").hasMCPServers)
    }

    // MARK: Installed state

    private func writeInstalls(in root: URL, project: URL, otherProject: URL) throws {
        let pluginInstall = root.appendingPathComponent("plugins/cache/x/custom/1.0.0")
        try FileManager.default.createDirectory(at: pluginInstall.appendingPathComponent("skills/write-docs"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: pluginInstall.appendingPathComponent("commands/git"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: pluginInstall.appendingPathComponent(".claude-plugin"), withIntermediateDirectories: true)
        try Data("# skill".utf8).write(to: pluginInstall.appendingPathComponent("skills/write-docs/SKILL.md"))
        try Data("# commit".utf8).write(to: pluginInstall.appendingPathComponent("commands/git/commit.md"))
        try Data(#"{"name": "custom", "description": "Made in-house", "mcpServers": {"db": {"command": "db-mcp"}}}"#.utf8)
            .write(to: pluginInstall.appendingPathComponent(".claude-plugin/plugin.json"))
        let installed = """
        {"version": 2, "plugins": {
          "frontend-design@claude-plugins-official": [
            {"scope": "project", "projectPath": "\(project.path)", "version": "1.1.1", "installedAt": "2026-08-07T19:44:42.924Z"},
            {"scope": "project", "projectPath": "\(otherProject.path)", "version": "1.1.1"}
          ],
          "humanizer@anthropic-plugin-directory": [
            {"scope": "user", "version": "3.1.0", "directoryRepositoryKey": "github.com/blader/humanizer#"}
          ],
          "custom@in-house": [{"scope": "user", "installPath": "\(pluginInstall.path)", "version": "1.0.0"}],
          "sentry@claude-plugins-official": [{"scope": "local", "projectPath": "\(otherProject.path)"}]
        }}
        """
        try Data(installed.utf8).write(to: root.appendingPathComponent("plugins/installed_plugins.json"))
        try Data(#"{"enabledPlugins": {"humanizer@anthropic-plugin-directory": true, "custom@in-house": true, "frontend-design@claude-plugins-official": false}}"#.utf8)
            .write(to: root.appendingPathComponent("settings.json"))
        try FileManager.default.createDirectory(at: project.appendingPathComponent(".claude"), withIntermediateDirectories: true)
        try Data(#"{"enabledPlugins": {"frontend-design@claude-plugins-official": true}}"#.utf8)
            .write(to: project.appendingPathComponent(".claude/settings.json"))
        try Data(#"{"enabledPlugins": {"custom@in-house": false}}"#.utf8)
            .write(to: project.appendingPathComponent(".claude/settings.local.json"))
    }

    @Test func `installs here are read with the settings that turn them on`() throws {
        let root = try PluginFixtures.claudeFolder()
        let project = root.appendingPathComponent("work/app")
        let other = root.appendingPathComponent("work/other")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try writeInstalls(in: root, project: project, otherProject: other)

        let installed = PluginInstalls.read(claudeFolder: root, project: project)
        // Installs in another project don't load here.
        #expect(installed.map(\.pluginID) == ["custom@in-house", "frontend-design@claude-plugins-official", "humanizer@anthropic-plugin-directory"])
        // The project's settings win over the user's, and its local file over both.
        #expect(installed.map(\.isEnabled) == [false, true, true])
        #expect(installed[1].scope == .project)
        #expect(installed[1].installedAt == PluginDirectory.parseDate("2026-08-07T19:44:42Z"))
    }

    @Test func `installs merge onto their listings, by alias and by source`() throws {
        let root = try PluginFixtures.claudeFolder()
        let project = root.appendingPathComponent("work/app")
        let other = root.appendingPathComponent("work/other")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try writeInstalls(in: root, project: project, otherProject: other)

        let catalog = PluginDirectory.read(pluginsFolder: root.appendingPathComponent("plugins"))
        let installed = PluginInstalls.read(claudeFolder: root, project: project)
        let listings = PluginMerge.listings(catalog.listings, installed: installed)
        let byListing = PluginMerge.installsByListing(listings, installed: installed)

        // The official marketplace's frontend-design lands on the directory listing that aliases it.
        #expect(byListing["frontend-design@anthropic-plugin-directory"]?.map(\.scope) == [.project])
        // A directory install made under an older name still finds its listing through its source.
        #expect(byListing["humanizer-blader@anthropic-plugin-directory"]?.first?.pluginID == "humanizer@anthropic-plugin-directory")
        // A plugin no catalog lists gets a listing of its own, with contents read from its folder.
        let custom = try #require(listings.first { $0.id == "custom@in-house" })
        #expect(custom.summary == "Made in-house")
        #expect(custom.contents?.skills == ["write-docs"])
        #expect(custom.contents?.commands == ["git:commit"])
        #expect(custom.contents?.mcpServers == ["db"])
        #expect(byListing["custom@in-house"]?.count == 1)
        #expect(byListing["sentry@claude-plugins-official"] == nil)
    }

    @Test func `the model puts installed plugins first`() async throws {
        let root = try PluginFixtures.claudeFolder()
        let project = root.appendingPathComponent("work/app")
        let other = root.appendingPathComponent("work/other")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try writeInstalls(in: root, project: project, otherProject: other)

        let model = PluginsModel(folder: project, claudeFolder: root)
        model.refresh()
        for _ in 0..<200 where model.catalog == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(model.installedResults.map(\.id) == ["frontend-design@anthropic-plugin-directory", "humanizer-blader@anthropic-plugin-directory", "custom@in-house"])
        #expect(model.results.map(\.id) == ["superpowers@anthropic-plugin-directory", "sentry@claude-plugins-official"])
        model.query.text = "sentry"
        #expect(model.installedResults.isEmpty)
        #expect(model.results.map(\.name) == ["sentry"])
        #expect(model.pluginsWithMCPServers(matching: "sentry").map(\.name) == ["sentry"])
        model.moveSelection(by: 1)
        #expect(model.selectedID == "sentry@claude-plugins-official")
    }

    // MARK: The CLI

    @Test func `CLI arguments carry the plugin id and scope`() {
        let record = InstalledPlugin(pluginID: "humanizer-blader@anthropic-plugin-directory", scope: .local, projectPath: "/p", isEnabled: true)
        #expect(PluginsCLI.installArguments("superpowers@anthropic-plugin-directory", scope: .user)
            == ["plugin", "install", "superpowers@anthropic-plugin-directory", "--scope", "user", "--json"])
        #expect(PluginsCLI.uninstallArguments(record) == ["plugin", "uninstall", "humanizer-blader@anthropic-plugin-directory", "--scope", "local", "--json"])
        #expect(PluginsCLI.enableArguments(record, enabled: false) == ["plugin", "disable", "humanizer-blader@anthropic-plugin-directory", "--scope", "local", "--json"])
        #expect(record.name == "humanizer-blader")
        #expect(record.marketplace == "anthropic-plugin-directory")
    }

    @Test func `JSON results are read from the last result line`() throws {
        // As `claude plugin install … --json` prints them.
        let ok = #"{"command":"install","outcome":"ok","plugin":"humanizer-blader@anthropic-plugin-directory","scope":"user","message":"Successfully installed plugin"}"#
        #expect(PluginsCLI.outcome(in: "warming up\n" + ok + "\n")?.outcome == "ok")
        let failed = #"{"command":"install","outcome":"failed","plugin":"nonexistent-zzz@anthropic-plugin-directory","scope":"user","message":"Plugin \"nonexistent-zzz\" not found in marketplace \"anthropic-plugin-directory\"","failureCode":"not_found"}"#
        let outcome = try #require(PluginsCLI.outcome(in: failed))
        #expect(PluginsCLI.message(for: outcome) == #"Plugin "nonexistent-zzz" not found in marketplace "anthropic-plugin-directory""#)
        let command = PluginsCLI.Outcome(outcome: "failed", message: "Rerun with --accept-command abc", failureCode: nil)
        #expect(PluginsCLI.message(for: command).contains("/plugin"))
        #expect(PluginsCLI.outcome(in: "plain text") == nil)
    }
}
