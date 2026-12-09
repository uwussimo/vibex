import AppKit
import SwiftUI

/// The MCP sidebar: the servers Claude Code uses here, for every project and for this one, whether
/// each connects, and what to do when one doesn't.
struct MCPServersSidebar: View {
    let model: MCPServersModel
    let browse: () -> Void
    /// Opens Claude Code in a terminal tab, where `/mcp` signs in and approves servers.
    let openClaude: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    banners
                    if !model.hasLoaded {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Reading Claude Code's config…").font(.vibex(size: 12)).foregroundStyle(Theme.muted)
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 6)
                    } else {
                        section(
                            String(localized: "Every Project"),
                            empty: String(localized: "Servers installed globally load in every project."),
                            servers: model.installed.filter { $0.scope == .user }
                        )
                        section(
                            String(localized: "This Project"),
                            empty: String(localized: "Servers installed for \(model.projectName) load only here."),
                            servers: model.installed.filter { $0.scope != .user }
                        )
                        if !model.external.isEmpty {
                            section(String(localized: "From Plugins and claude.ai"), empty: "", servers: model.external)
                        }
                    }
                }
                .padding(.vertical, 10)
            }
            .scrollIndicators(.automatic)
            Rectangle().fill(Theme.line).frame(height: 1)
            VStack(spacing: 8) {
                Button {
                    model.section = .servers
                    browse()
                } label: {
                    Label {
                        Text("Browse MCP Servers")
                    } icon: {
                        IconView(.search, size: 13)
                    }
                    .font(.vibex(size: 12.5, weight: .medium))
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                Button {
                    model.section = .plugins
                    browse()
                } label: {
                    Label {
                        Text("Browse Plugins")
                    } icon: {
                        IconView(.puzzle, size: 13)
                    }
                    .font(.vibex(size: 12.5, weight: .medium))
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .help("Claude's plugin directory: skills, commands, agents and MCP servers in one install")
            }
            .controlSize(.regular)
            .padding(12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear(perform: model.refresh)
        // Back from a browser sign-in or a terminal `claude mcp add`: pick up what changed.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in model.refresh() }
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 1), value: model.installed.map(\.id))
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 1), value: model.external.map(\.id))
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 1), value: model.notice)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text("MCP Servers").font(.vibex(size: 12, weight: .semibold)).foregroundStyle(Theme.muted)
            Spacer()
            if model.isCheckingHealth {
                ProgressView().controlSize(.mini)
                    .help("Checking which servers connect…")
                    .accessibilityLabel("Checking which servers connect")
            }
            ToolbarIconButton(icon: .refresh, help: String(localized: "Refresh and check connections"), action: model.refreshNow)
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(height: 38)
    }

    @ViewBuilder
    private var banners: some View {
        if case let .removed(server)? = model.notice {
            HStack(spacing: 8) {
                IconView(.trash, size: 13).foregroundStyle(Theme.muted)
                Text("Removed “\(server.displayName)”").font(.vibex(size: 12)).lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: model.undoRemove) { Text("Undo").font(.vibex(size: 12, weight: .medium)) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                Button(action: model.dismissNotice) {
                    IconView(.close, size: 10.5).foregroundStyle(Theme.muted)
                        .frame(width: 22, height: 22).contentShape(Rectangle())
                }
                .buttonStyle(PressFeedbackButtonStyle())
                .help("Dismiss")
                .accessibilityLabel("Dismiss")
            }
            .padding(.leading, 10)
            .padding(.vertical, 4)
            .padding(.trailing, 4)
            .background(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).fill(Theme.raised))
            .padding(.horizontal, 12)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
        ForEach(problems, id: \.self) { problem in
            MCPProblemBanner(text: problem.text, tint: problem.tint)
                .padding(.horizontal, 12)
        }
    }

    private struct Problem: Hashable {
        var text: String
        var tint: Color
    }

    private var problems: [Problem] {
        var list: [Problem] = []
        if let text = model.actionProblem { list.append(Problem(text: text, tint: Theme.red)) }
        if let text = model.configProblem { list.append(Problem(text: text, tint: Theme.red)) }
        if let text = model.healthProblem { list.append(Problem(text: text, tint: Theme.orange)) }
        return list
    }

    private func section(_ title: String, empty: String, servers: [InstalledMCPServer]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(title.uppercased())
                    .font(.vibex(size: 10.5, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(Theme.faint)
                Spacer()
                if !servers.isEmpty {
                    Text("\(servers.count)").font(.vibex(size: 10.5, weight: .semibold)).foregroundStyle(Theme.faint).monospacedDigit()
                }
            }
            .padding(.horizontal, 14)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if servers.isEmpty {
                Text(empty)
                    .font(.vibex(size: 11.5))
                    .foregroundStyle(Theme.faint)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 2)
            } else {
                ForEach(servers) { server in
                    InstalledServerRow(server: server, model: model, openClaude: openClaude)
                        .transition(.opacity)
                }
            }
        }
    }
}

/// A one-line problem with its cause, in the panel's own type.
struct MCPProblemBanner: View {
    let text: String
    var tint: Color = Theme.red

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            IconView(.alert, size: 12).foregroundStyle(tint).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
            Text(text)
                .font(.vibex(size: 11.5))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).fill(tint.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).strokeBorder(tint.opacity(0.25)))
        .accessibilityElement(children: .combine)
    }
}

private struct InstalledServerRow: View {
    let server: InstalledMCPServer
    let model: MCPServersModel
    let openClaude: () -> Void
    @State private var isHovering = false

    private var health: MCPHealth? { model.health(of: server) }
    private var shadowedBy: InstalledMCPServer.Scope? { model.shadowedBy[server.id] }
    private var isBusy: Bool { model.activity[server.id] != nil }

    var body: some View {
        HStack(spacing: 10) {
            ServerLogo(name: server.displayName, domain: ServerDomain.root(in: server.detail), size: 26)
                .overlay(alignment: .bottomTrailing) {
                    if let health, !isBusy {
                        Circle().fill(MCPHealthStyle.color(health)).frame(width: 8, height: 8)
                            .overlay(Circle().strokeBorder(Theme.surface, lineWidth: 1.5))
                            .offset(x: 2, y: 2)
                    }
                }
                .opacity(shadowedBy == nil ? 1 : 0.5)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(server.displayName)
                        .font(.vibex(size: 12.5, weight: .medium))
                        .foregroundStyle(shadowedBy == nil ? Theme.text : Theme.muted)
                        .lineLimit(1)
                    ForEach(chips, id: \.self) { MCPChip(text: $0) }
                }
                Text(secondLine)
                    .font(.vibex(size: 11))
                    .foregroundStyle(secondLineColor)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(minHeight: 44)
        .background(
            RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                .fill(Theme.wash(isHovering ? 0.05 : 0))
                .padding(.horizontal, 6)
        )
        .opacity(model.activity[server.id] == .removing ? 0.5 : 1)
        .contentShape(Rectangle())
        .onHover { hovering in withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering } }
        .help(helpText)
        .contextMenu { menu }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityActions { accessibilityActionList }
    }

    @ViewBuilder
    private var trailing: some View {
        if isBusy {
            ProgressView().controlSize(.small).padding(.trailing, 4)
        } else {
            HStack(spacing: 0) {
                if let fix = fixAction {
                    Button(action: fix.action) { Text(fix.title).font(.vibex(size: 11.5, weight: .medium)) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help(fix.help)
                        .padding(.trailing, 2)
                }
                if isHovering, server.canRemove {
                    RowIconButton(icon: .trash, help: String(localized: "Remove from Claude Code (Undo is available)"), action: { model.remove(server) })
                        .transition(.opacity)
                }
            }
        }
    }

    private struct Fix {
        var title: String
        var help: String
        var action: () -> Void
    }

    /// The one thing that gets a broken server working, as a visible button rather than a hover.
    private var fixAction: Fix? {
        switch health {
        case .needsSignIn where model.canRunInTerminal:
            Fix(title: String(localized: "Sign In"), help: String(localized: "Run claude mcp login in a terminal tab; it opens your browser.")) { model.signIn(server) }
        case .waitingForApproval:
            Fix(title: String(localized: "Approve"), help: String(localized: "Open Claude Code here; it asks to approve this project's .mcp.json servers."), action: openClaude)
        default:
            nil
        }
    }

    private var chips: [String] {
        var list: [String] = []
        if server.isVibex { list.append("Vibex") }
        if let origin = server.origin { list.append(origin) }
        if server.scope == .project, server.origin == nil { list.append(".mcp.json") }
        return list
    }

    private var secondLine: String {
        if let shadowedBy { return MCPHealthStyle.overridden(by: shadowedBy) }
        if let inherited = server.inheritedFrom {
            return String(localized: "From \(inherited.deletingLastPathComponent().lastPathComponent)/.mcp.json")
        }
        if let health, let status = MCPHealthStyle.status(health) { return status }
        return server.detail
    }

    private var secondLineColor: Color {
        if shadowedBy != nil || server.inheritedFrom != nil { return Theme.faint }
        guard let health, MCPHealthStyle.status(health) != nil else { return Theme.faint }
        return health.needsAttention ? MCPHealthStyle.color(health) : Theme.faint
    }

    private var helpText: String {
        var lines = [server.detail]
        if server.isVibex { lines.append(String(localized: "Vibex's own server; Vibex registers it.")) }
        if let inherited = server.inheritedFrom { lines.append(String(localized: "From \(inherited.path). Edit that file to change it.")) }
        if case let .failed(reason?)? = health { lines.append(reason) }
        return lines.joined(separator: "\n")
    }

    private var accessibilityText: String {
        var parts = [server.displayName]
        if !chips.isEmpty { parts.append(chips.joined(separator: ", ")) }
        parts.append(secondLine)
        if let health, MCPHealthStyle.status(health) == nil, shadowedBy == nil { parts.append(String(localized: "Connected")) }
        return parts.joined(separator: ", ")
    }

    @ViewBuilder
    private var accessibilityActionList: some View {
        if let fix = fixAction { Button(fix.title, action: fix.action) }
        if server.canRemove { Button("Remove") { model.remove(server) } }
        Button("Copy Command or URL") { copy(server.detail) }
    }

    @ViewBuilder
    private var menu: some View {
        if let fix = fixAction { Button(fix.title, action: fix.action) }
        if server.isRemote, model.canRunInTerminal, health != .needsSignIn {
            Button("Sign In Again") { model.signIn(server) }
        }
        Button(server.isRemote ? "Copy URL" : "Copy Command") { copy(server.detail) }
        Button("Copy Name") { copy(server.name) }
        if server.scope == .project, server.origin == nil {
            Button("Show .mcp.json in Finder") {
                let file = server.inheritedFrom ?? model.folder.appendingPathComponent(".mcp.json")
                NSWorkspace.shared.activateFileViewerSelecting([file])
            }
        }
        if server.canRemove {
            Divider()
            Button("Remove", action: { model.remove(server) })
        }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

/// How each health state reads and looks, shared by the sidebar and the marketplace.
enum MCPHealthStyle {
    /// Said only when it's not simply working; a working server shows its command or URL.
    static func status(_ health: MCPHealth) -> String? {
        switch health {
        case .connected: nil
        case .needsSignIn: String(localized: "Needs sign-in")
        case .waitingForApproval: String(localized: "Waiting for approval")
        case .rejected: String(localized: "Turned down for this project")
        case .disabled: String(localized: "Off for this project")
        case .notChecked: String(localized: "Not checked: this folder isn't trusted yet")
        case .failed: String(localized: "Couldn't connect")
        }
    }

    static func color(_ health: MCPHealth) -> Color {
        switch health {
        case .connected: Theme.green
        case .needsSignIn, .waitingForApproval: Theme.orange
        case .failed: Theme.red
        case .rejected, .disabled, .notChecked: Theme.faint
        }
    }

    /// Why a row with a name that's also in another scope isn't the one Claude Code uses.
    static func overridden(by scope: InstalledMCPServer.Scope) -> String {
        switch scope {
        case .local: String(localized: "Not used here: this project's own install wins")
        case .project: String(localized: "Not used here: the .mcp.json one wins")
        case .user: String(localized: "Not used here: the global one wins")
        }
    }
}

/// A small square tag beside a name.
struct MCPChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.vibex(size: 10, weight: .medium))
            .foregroundStyle(Theme.muted)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).fill(Theme.raised))
    }
}

/// A server's logo: a known brand's, else the favicon of its site, else its initial on a tile.
struct ServerLogo: View {
    let name: String
    /// The site's root domain, when the server has one.
    var domain: String?
    var size: CGFloat = 28

    private var favicon: ServerFavicon? { domain.flatMap { FaviconStore.shared.icons[$0] } }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: max(Theme.controlRadius, size * 0.2), style: .continuous)
        Group {
            if let logo = BrandLogo.forServer(name) {
                BrandLogoView(logo, size: size * 0.6)
            } else if name == "vibex" {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: size, height: size)
            } else if let favicon {
                Image(nsImage: favicon.image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: favicon.fillsTile ? size : size * 0.62, height: favicon.fillsTile ? size : size * 0.62)
                    .transition(.opacity)
            } else {
                Text(name.prefix(1).uppercased()).font(.vibex(size: size * 0.45, weight: .semibold)).foregroundStyle(Theme.muted)
            }
        }
        .frame(width: size, height: size)
        .background(shape.fill(favicon?.isDark == true && BrandLogo.forServer(name) == nil ? Color.white.opacity(0.92) : Theme.raised))
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.line))
        .animation(.easeOut(duration: 0.15), value: favicon)
        .accessibilityHidden(true)
        .onAppear { if let domain, BrandLogo.forServer(name) == nil { FaviconStore.shared.load(domain) } }
        .onChange(of: domain) { _, domain in if let domain, BrandLogo.forServer(name) == nil { FaviconStore.shared.load(domain) } }
    }
}
