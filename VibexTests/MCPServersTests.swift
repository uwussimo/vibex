import Foundation
import AppKit
import Testing
@testable import Vibex

@MainActor @Suite struct MCPServersTests {
    @Test func `stdio servers become claude mcp add with env vars`() {
        let spec = MCPServerSpec(name: "postgres", title: "Postgres", summary: "",
                                 kind: .stdio(command: ["npx", "-y", "pg-mcp@1.0"], environment: [
                                     MCPInputField(name: "DATABASE_URL", isSecret: true, isRequired: true),
                                     MCPInputField(name: "EMPTY", isSecret: false, isRequired: false),
                                 ]), homepage: nil)
        #expect(spec.addArguments(scope: "user", values: ["DATABASE_URL": "postgres://x", "EMPTY": ""])
            == ["mcp", "add", "postgres", "--scope", "user", "--env", "DATABASE_URL=postgres://x", "--", "npx", "-y", "pg-mcp@1.0"])
    }

    @Test func `remote servers fill header templates`() {
        let github = MCPFeatured.servers.first { $0.name == "github" }!
        #expect(github.addArguments(scope: "project", values: ["Authorization": "ghp_123"])
            == ["mcp", "add", "github", "https://api.githubcopilot.com/mcp/", "--transport", "http", "--scope", "project", "--header", "Authorization: Bearer ghp_123"])
        let sentry = MCPFeatured.servers.first { $0.name == "sentry" }!
        #expect(sentry.addArguments(scope: "user", values: [:]) == ["mcp", "add", "sentry", "https://mcp.sentry.dev/mcp", "--transport", "http", "--scope", "user"])
    }

    @Test func `registry entries parse to installable servers`() throws {
        let json = """
        {"servers": [
          {"server": {"name": "io.github.acme/weather-mcp", "description": "Weather", "repository": {"url": "https://github.com/acme/weather"},
                      "packages": [{"registryType": "npm", "identifier": "@acme/weather", "version": "2.1.0", "transport": {"type": "stdio"},
                                    "environmentVariables": [{"name": "API_KEY", "isRequired": true, "isSecret": true, "description": "Key"}]}]},
           "_meta": {"io.modelcontextprotocol.registry/official": {"isLatest": true}}},
          {"server": {"name": "io.github.acme/weather-mcp", "description": "Old"}, "_meta": {"io.modelcontextprotocol.registry/official": {"isLatest": false}}},
          {"server": {"name": "com.example/remote", "title": "Remote One", "remotes": [{"type": "streamable-http", "url": "https://x.dev/mcp",
                      "headers": [{"name": "X-Key", "value": "{key}", "isRequired": true}]}]}},
          {"server": {"name": "ai.smithery/proxy", "remotes": [{"type": "streamable-http", "url": "https://s/mcp"}]}},
          {"server": {"name": "com.example/docker-only", "packages": [{"registryType": "oci", "identifier": "x"}]}}
        ]}
        """
        let specs = MCPRegistry.parse(Data(json.utf8))
        #expect(specs.map(\.name) == ["weather-mcp", "example"])
        #expect(specs[0].kind == .stdio(command: ["npx", "-y", "@acme/weather@2.1.0"], environment: [MCPInputField(name: "API_KEY", summary: "Key", isSecret: true, isRequired: true)]))
        #expect(specs[0].homepage?.absoluteString == "https://github.com/acme/weather")
        #expect(specs[1].title == "Remote One")
        #expect(specs[1].addArguments(scope: "user", values: ["X-Key": "abc"]).contains("X-Key: abc"))
    }

    @Test func `installed servers come from every scope`() throws {
        let folder = try MCPTestFolder.make()
        defer { try? FileManager.default.removeItem(at: folder) }
        let claudeJSON = folder.appendingPathComponent("claude.json")
        let config: [String: Any] = [
            "mcpServers": ["vibex": ["type": "http", "url": "http://127.0.0.1:5150/mcp"], "playwright": ["command": "npx", "args": ["@playwright/mcp"]]],
            "projects": [MCPServersStore.realPath(folder.path): ["mcpServers": ["db": ["command": "uvx", "args": ["pg"]]]]],
        ]
        try JSONSerialization.data(withJSONObject: config).write(to: claudeJSON)
        try Data(#"{"mcpServers": {"linear": {"type": "http", "url": "https://mcp.linear.app/mcp"}}}"#.utf8).write(to: folder.appendingPathComponent(".mcp.json"))
        let servers = try MCPServersStore.installed(project: folder, claudeJSON: claudeJSON)
        #expect(servers.map(\.id) == ["user|playwright", "user|vibex", "local|db", "project|linear"])
        #expect(servers[0].detail == "npx @playwright/mcp")
        #expect(servers[1].isVibex && !servers[1].canRemove)
        #expect(servers[3].inheritedFrom == nil && servers[3].canRemove)
        // The entry comes back verbatim for Undo.
        #expect(servers[2].json == #"{"args":["pg"],"command":"uvx"}"#)
    }

    @Test func `claude mcp list output becomes health`() {
        let output = """
        Checking MCP server health…

        claude.ai Claude Docs: https://api.anthropic.com/v1/pages/mcp - ✔ Connected
        plugin:posthog:posthog: https://mcp.posthog.com/mcp (HTTP) - ! Needs authentication
        clickup: https://mcp.clickup.com/mcp (HTTP) - ✔ Connected
        weather: npx -y @acme/weather - ⏸ Pending approval (run `claude` to approve)
        broken: npx -y nothing-here - ✗ Failed to connect
        loc: echo hi - ✘ Failed to connect — CONNECTION_CLOSED: Connection closed
        wt: echo hi - ✘ Failed to connect — Not connected
        dash: node server.js - --port 3 - ✔ Connected
        outer: echo  - ⏸ Pending approval (run `claude` to approve)
        off: npx off - ⊘ Disabled for this project (re-enable via /mcp)
        no: npx no - Rejected (see disabledMcpjsonServers in settings)
        new: npx new - - Not checked (folder not trusted; run `claude` here)
        """
        let rows = MCPHealthReport.parse(output)
        #expect(rows.map(\.name) == ["claude.ai Claude Docs", "plugin:posthog:posthog", "clickup", "weather", "broken", "loc", "wt", "dash", "outer", "off", "no", "new"])
        #expect(rows.map(\.health) == [
            .connected, .needsSignIn, .connected, .waitingForApproval, .failed(nil),
            .failed("CONNECTION_CLOSED: Connection closed"), .failed("Not connected"), .connected,
            .waitingForApproval, .disabled, .rejected, .notChecked,
        ])
        #expect(rows[2].target == "https://mcp.clickup.com/mcp")
        #expect(rows[7].target == "node server.js - --port 3")
        #expect(rows[8].target == "echo")
        #expect(InstalledMCPServer(name: "plugin:posthog:posthog", scope: .user, detail: "", origin: "Plugin").displayName == "posthog")
        #expect(InstalledMCPServer(name: "claude.ai Claude Docs", scope: .user, detail: "", origin: "claude.ai").displayName == "Claude Docs")
    }

    @Test func `names and logos`() {
        #expect(MCPServerSpec.shortName("io.github.microsoft/playwright-mcp") == "playwright-mcp")
        #expect(MCPServerSpec.shortName("com.Example/My Server!") == "my-server")
        #expect(MCPServerSpec.shortName("com.stripe/mcp") == "stripe")
        #expect(MCPServerSpec.shortName("io.github.acme/mcp-server") == "acme")
        #expect(BrandLogo.forServer("chrome-devtools") == .chrome)
        #expect(BrandLogo.forServer("postgres-mcp") == .postgresql)
        #expect(BrandLogo.forServer("context7") == nil)
    }

    /// The real CLI, with its config in a scratch folder (`CLAUDE_CONFIG_DIR`), never the user's.
    @Test func `installs, removes and restores through claude`() async throws {
        guard ClaudeCodeRegistrar.findClaude() != nil else { return }
        let folder = try MCPTestFolder.make()
        defer { try? FileManager.default.removeItem(at: folder) }
        let configDirectory = folder.appendingPathComponent("config")
        try FileManager.default.createDirectory(at: configDirectory, withIntermediateDirectories: true)
        let environment = ["CLAUDE_CONFIG_DIR": configDirectory.path]
        let claudeJSON = configDirectory.appendingPathComponent(".claude.json")
        let project = folder.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)

        let spec = MCPFeatured.servers.first { $0.name == "sentry" }!
        try await MCPServersStore.claude(spec.addArguments(scope: "project", values: [:]), in: project, environment: environment)
        // Keys and headers used to swallow the name ("Invalid environment variable format").
        let keyed = MCPServerSpec(name: "weather", title: "", summary: "", kind: .stdio(command: ["npx", "-y", "weather-mcp"], environment: [
            MCPInputField(name: "API_KEY", isSecret: true, isRequired: true),
        ]), homepage: nil)
        try await MCPServersStore.claude(keyed.addArguments(scope: "local", values: ["API_KEY": "abc"]), in: project, environment: environment)
        let github = MCPFeatured.servers.first { $0.name == "github" }!
        try await MCPServersStore.claude(github.addArguments(scope: "user", values: ["Authorization": "x"]), in: project, environment: environment)

        var servers = try MCPServersStore.installed(project: project, claudeJSON: claudeJSON)
        #expect(servers.map(\.id) == ["user|github", "local|weather", "project|sentry"])
        let config = try String(contentsOf: project.appendingPathComponent(".mcp.json"), encoding: .utf8)
        #expect(config.contains("mcp.sentry.dev"))

        // Remove, then put back exactly as it was, the way Undo does.
        let weather = try #require(servers.first { $0.name == "weather" })
        try await MCPServersStore.claude(["mcp", "remove", "weather", "--scope", "local"], in: project, environment: environment)
        #expect(try MCPServersStore.installed(project: project, claudeJSON: claudeJSON).map(\.id) == ["user|github", "project|sentry"])
        try await MCPServersStore.claude(["mcp", "add-json", "weather", try #require(weather.json), "--scope", "local"], in: project, environment: environment)
        servers = try MCPServersStore.installed(project: project, claudeJSON: claudeJSON)
        #expect(servers.first { $0.name == "weather" }?.json == weather.json)
    }
}

enum MCPTestFolder {
    static func make() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mcp-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}

/// How Vibex reads Claude Code's config files, matched against what the CLI does.
@MainActor @Suite struct MCPConfigTests {
    private let root: URL

    init() throws {
        root = try MCPTestFolder.make()
    }

    private func write(_ text: String, to path: String) throws {
        let url = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    private func makeFolder(_ path: String) throws {
        try FileManager.default.createDirectory(at: root.appendingPathComponent(path), withIntermediateDirectories: true)
    }

    private var real: String { MCPServersStore.realPath(root.path) }

    /// Claude Code files local servers under the git root, and a worktree's under its main checkout,
    /// with symlinks resolved (`/var` → `/private/var`).
    @Test func `local servers are keyed by the canonical git root`() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let gitDir = "repo/" + ".git"
        try makeFolder(gitDir + "/worktrees/wt")
        try makeFolder("repo/app/sub")
        try makeFolder("plain")
        try write("gitdir: \(real)/\(gitDir)/worktrees/wt\n", to: "wt/" + ".git")
        try write("../..\n", to: gitDir + "/worktrees/wt/commondir")

        #expect(MCPServersStore.projectKey(for: root.appendingPathComponent("repo/app/sub")) == "\(real)/repo")
        #expect(MCPServersStore.projectKey(for: root.appendingPathComponent("wt")) == "\(real)/repo")
        #expect(MCPServersStore.projectKey(for: root.appendingPathComponent("plain")) == "\(real)/plain")

        let config: [String: Any] = ["projects": ["\(real)/repo": ["mcpServers": ["db": ["command": "uvx"]]]]]
        try JSONSerialization.data(withJSONObject: config).write(to: root.appendingPathComponent("claude.json"))
        let servers = try MCPServersStore.installed(project: root.appendingPathComponent("wt"), claudeJSON: root.appendingPathComponent("claude.json"))
        #expect(servers.map(\.id) == ["local|db"])
    }

    /// `.mcp.json` counts from the folder up to `/`; the closest file wins a name, and ones above the
    /// project can't be removed with `claude mcp remove`.
    @Test func `mcp json is read from parent folders, closest first`() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try write(#"{"mcpServers": {"outer": {"command": "echo"}, "shared": {"command": "cat"}}}"#, to: ".mcp.json")
        try write(#"{"mcpServers": {"shared": {"command": "echo", "args": ["near"]}}}"#, to: "project/.mcp.json")
        let servers = try MCPServersStore.installed(project: root.appendingPathComponent("project"), claudeJSON: root.appendingPathComponent("none.json"))
        let shared = try #require(servers.first { $0.name == "shared" })
        let outer = try #require(servers.first { $0.name == "outer" })
        #expect(servers.filter { $0.name == "shared" }.count == 1)
        #expect(shared.detail == "echo near" && shared.inheritedFrom == nil && shared.canRemove)
        #expect(outer.inheritedFrom?.path == "\(real)/.mcp.json" && !outer.canRemove)
    }

    /// A half-written ~/.claude.json must not read as "nothing installed".
    @Test func `an unreadable config throws instead of reading as empty`() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try write(#"{"mcpServers": {"a": "#, to: "claude.json")
        #expect(throws: MCPServersStore.Failure.self) {
            try MCPServersStore.installed(project: root, claudeJSON: root.appendingPathComponent("claude.json"))
        }
        #expect(try MCPServersStore.installed(project: root, claudeJSON: root.appendingPathComponent("missing.json")).isEmpty)
    }

    @Test func `the higher scope wins a shared name`() {
        defer { try? FileManager.default.removeItem(at: root) }
        let servers = [
            InstalledMCPServer(name: "db", scope: .user, detail: ""),
            InstalledMCPServer(name: "db", scope: .local, detail: ""),
            InstalledMCPServer(name: "db", scope: .project, detail: ""),
            InstalledMCPServer(name: "solo", scope: .user, detail: ""),
        ]
        #expect(MCPServersStore.shadowed(in: servers) == ["user|db": .local, "project|db": .local])
    }

    @Test func `servers claude reports but the files don't are external`() {
        defer { try? FileManager.default.removeItem(at: root) }
        let reports = [
            MCPHealthReport(name: "clickup", target: "https://mcp.clickup.com/mcp", health: .connected),
            MCPHealthReport(name: "plugin:figma:figma", target: "https://mcp.figma.com/mcp", health: .connected),
            MCPHealthReport(name: "claude.ai Tilmoch", target: "https://mcp.tilmoch.ai/mcp", health: .needsSignIn),
        ]
        let external = MCPServersModel.external(from: reports, installed: [InstalledMCPServer(name: "clickup", scope: .user, detail: "")])
        #expect(external.map(\.id) == ["Plugin|plugin:figma:figma", "claude.ai|claude.ai Tilmoch"])
        #expect(external.allSatisfy { !$0.canRemove })
    }

    @Test func `search shows matching featured servers once`() {
        defer { try? FileManager.default.removeItem(at: root) }
        let model = MCPServersModel(folder: root)
        model.query = " g "
        #expect(model.searchText == nil)
        #expect(model.featuredMatches.count == MCPFeatured.servers.count)
        model.query = "github"
        #expect(model.featuredMatches.map(\.name) == ["github"])
        #expect(model.registryResults.isEmpty)
        model.query = ""
    }

    /// Output goes to files, so a chatty child can't fill a pipe and hang; a stuck one is stopped.
    @Test func `child processes can't stall or hang`() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let loud = try await ChildProcess.run(
            executable: "/bin/sh", arguments: ["-c", "head -c 300000 /dev/zero | tr '\\0' x >&2; echo done"],
            directory: root, environment: [:], timeout: .seconds(20)
        )
        #expect(loud.status == 0 && loud.output == "done\n" && loud.error.count == 300_000)
        let clock = ContinuousClock()
        let start = clock.now
        await #expect(throws: MCPServersStore.Failure.timedOut) {
            _ = try await ChildProcess.run(executable: "/bin/sleep", arguments: ["30"], directory: root, environment: [:], timeout: .milliseconds(300))
        }
        #expect(clock.now - start < .seconds(10))
    }
}

@MainActor @Suite struct ServerFaviconTests {
    @Test func `root domains come from urls and commands`() {
        #expect(ServerDomain.root(in: "https://mcp.clickup.com/mcp") == "clickup.com")
        #expect(ServerDomain.root(in: "https://mcp.posthog.com/mcp") == "posthog.com")
        #expect(ServerDomain.root(in: "npx -y mcp-remote https://api.example.co.uk/sse") == "example.co.uk")
        #expect(ServerDomain.root(in: "https://my-tool.vercel.app/mcp") == "my-tool.vercel.app")
    }

    @Test func `local servers and plain commands have no domain`() {
        #expect(ServerDomain.root(in: "http://127.0.0.1:5150/mcp") == nil)
        #expect(ServerDomain.root(in: "http://localhost:3000/mcp") == nil)
        #expect(ServerDomain.root(in: "npx -y @upstash/context7-mcp") == nil)
    }

    @Test func `marketplace entries skip code hosts and read verified registry names`() {
        func spec(_ kind: MCPServerSpec.Kind, homepage: String?, registry: String? = nil) -> MCPServerSpec {
            MCPServerSpec(name: "x", title: "x", summary: "", kind: kind, homepage: homepage.flatMap(URL.init(string:)), registryName: registry)
        }
        let npm = MCPServerSpec.Kind.stdio(command: ["npx", "x"], environment: [])
        #expect(ServerDomain.root(for: spec(.remote(transport: "http", url: "https://mcp.sentry.dev/mcp", headers: []), homepage: "https://docs.sentry.io")) == "sentry.dev")
        #expect(ServerDomain.root(for: spec(npm, homepage: "https://github.com/acme/x")) == nil)
        #expect(ServerDomain.root(for: spec(npm, homepage: "https://docs.acme.io/mcp")) == "acme.io")
        #expect(ServerDomain.root(for: spec(npm, homepage: "https://github.com/acme/x", registry: "com.stripe/mcp")) == "stripe.com")
        #expect(ServerDomain.root(for: spec(npm, homepage: nil, registry: "io.github.acme/x")) == nil)
    }

    @Test func `page icons are ranked with the sharpest first`() throws {
        let page = """
        <link rel="icon" href="/small.png" sizes="16x16"><link rel="mask-icon" href="/mask.svg">
        <link href='/touch.png' rel='apple-touch-icon' sizes='180x180'/><link rel="stylesheet" href="/a.css">
        <link rel="shortcut icon" href="https://cdn.x.com/a.png?w=96&amp;h=96" sizes="96x96">
        """
        let urls = FaviconStore.links(inPage: page, base: try #require(URL(string: "https://x.com/home")))
        #expect(urls.map(\.absoluteString) == ["https://x.com/touch.png", "https://cdn.x.com/a.png?w=96&h=96", "https://x.com/small.png"])
    }

    @Test func `dark marks get a light plate and opaque squares fill the tile`() {
        func image(_ fill: NSColor, inset: CGFloat) -> NSImage {
            NSImage(size: NSSize(width: 32, height: 32), flipped: false) { rect in
                fill.setFill()
                rect.insetBy(dx: inset, dy: inset).fill()
                return true
            }
        }
        let mark = FaviconStore.favicon(image(.black, inset: 8))
        #expect(mark.isDark && !mark.fillsTile)
        let tile = FaviconStore.favicon(image(.systemBlue, inset: 0))
        #expect(!tile.isDark && tile.fillsTile)
        #expect(!FaviconStore.favicon(image(.white, inset: 8)).isDark)
    }
}
