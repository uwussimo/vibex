import SwiftUI

/// The marketplace tab: featured servers, and the official MCP registry's search, each one or two
/// clicks from installing for this project or globally.
struct MCPMarketplaceView: View {
    @Bindable var model: MCPServersModel
    @FocusState private var searchFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 18) {
                    sectionTab(String(localized: "MCP Servers"), section: .servers)
                    sectionTab(String(localized: "Plugins"), section: .plugins)
                    Spacer()
                    if model.section == .servers {
                        externalLink(String(localized: "MCP Registry"), "https://registry.modelcontextprotocol.io")
                    } else {
                        externalLink(String(localized: "Claude's directory"), "https://claude.ai/plugins/all")
                    }
                }
                if model.section == .servers { searchField }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, model.section == .servers ? 12 : 10)
            Rectangle().fill(Theme.line).frame(height: 1)
            if model.section == .plugins {
                PluginsBrowserView(model: model.plugins)
            } else {
                servers
            }
        }
        .background(Theme.background)
        .onAppear {
            model.refresh()
            model.plugins.refresh()
            if model.section == .servers { searchFocused = true }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: model.isSearching)
        .sheet(item: Binding(get: { model.pendingInstall.map(PendingSheet.init) }, set: { if $0 == nil { model.pendingInstall = nil } })) { sheet in
            InstallFieldsSheet(spec: sheet.pending.spec, scope: sheet.pending.scope, model: model)
        }
    }

    /// A large text tab: the marketplace's two halves.
    private func sectionTab(_ title: String, section: MarketplaceSection) -> some View {
        let isSelected = model.section == section
        return Button {
            model.section = section
            if section == .servers { searchFocused = true }
        } label: {
            Text(title)
                .font(.vibex(size: 20, weight: .semibold))
                .foregroundStyle(isSelected ? Theme.text : Theme.faint)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .accessibilityAddTraits(isSelected ? [.isSelected, .isHeader] : [])
    }

    private func externalLink(_ title: String, _ address: String) -> some View {
        Link(destination: URL(string: address)!) {
            HStack(spacing: 4) { Text(title); IconView(.arrowUpRight, size: 11) }
                .font(.vibex(size: 12, weight: .medium))
                .foregroundStyle(Theme.link)
        }
    }

    private var servers: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let problem = model.actionProblem {
                    MCPProblemBanner(text: problem)
                }
                content
            }
            .padding(20)
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.automatic)
    }

    private struct PendingSheet: Identifiable {
        var pending: MCPServersModel.PendingInstall
        var id: String { pending.spec.name + "|" + pending.scope.rawValue }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            IconView(.search, size: 14).foregroundStyle(Theme.muted)
            TextField("Search the MCP registry, e.g. postgres, slack, browser", text: $model.query)
                .textFieldStyle(.plain)
                .font(.vibex(size: 13.5))
                .focused($searchFocused)
                .onExitCommand { model.query = "" }
            if model.isSearching {
                ProgressView().controlSize(.small).accessibilityLabel("Searching")
            } else if !model.query.isEmpty {
                Button { model.query = "" } label: {
                    IconView(.close, size: 11).foregroundStyle(Theme.muted).frame(width: 20, height: 20).contentShape(Rectangle())
                }
                .buttonStyle(PressFeedbackButtonStyle())
                .help("Clear")
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
        .background(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).strokeBorder(searchFocused ? Theme.lineStrong : Theme.line))
    }

    @ViewBuilder
    private var content: some View {
        let featured = model.featuredMatches
        if let text = model.searchText {
            if !featured.isEmpty {
                group(String(localized: "Featured"), servers: featured)
            }
            pluginsWithServers(matching: text)
            registrySection(hasFeatured: !featured.isEmpty)
        } else {
            group(String(localized: "Featured"), servers: featured)
            pluginsPromo
        }
    }

    /// Plugins that bundle MCP servers and match the search: a plugin brings its servers along.
    @ViewBuilder
    private func pluginsWithServers(matching text: String) -> some View {
        let plugins = model.plugins.pluginsWithMCPServers(matching: text)
        if !plugins.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    sectionHeading(String(localized: "Plugins with MCP servers"))
                    Spacer()
                    Button {
                        model.plugins.query.text = text
                        model.section = .plugins
                    } label: {
                        Text("See all plugins").font(.vibex(size: 11.5, weight: .medium)).foregroundStyle(Theme.link)
                    }
                    .buttonStyle(.plain)
                }
                VStack(spacing: 0) {
                    ForEach(Array(plugins.enumerated()), id: \.element.id) { index, listing in
                        MarketplacePluginRow(listing: listing, plugins: model.plugins) {
                            model.plugins.selectedID = listing.id
                            model.section = .plugins
                        }
                        if index < plugins.count - 1 {
                            Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 62)
                        }
                    }
                }
                .card()
            }
        }
    }

    /// Below the featured servers: the other half of the tab.
    private var pluginsPromo: some View {
        Button {
            model.section = .plugins
        } label: {
            HStack(spacing: 14) {
                IconView(.puzzle, size: 18)
                    .foregroundStyle(Theme.muted)
                    .frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).fill(Theme.raised))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Plugins").font(.vibex(size: 13.5, weight: .semibold)).foregroundStyle(Theme.text)
                    Text("Claude's plugin directory: bundles of skills, commands, agents, hooks and MCP servers, installed in one step.")
                        .font(.vibex(size: 12))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                IconView(.chevronRight, size: 12).foregroundStyle(Theme.faint)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .card()
    }

    @ViewBuilder
    private func registrySection(hasFeatured: Bool) -> some View {
        let results = model.registryResults
        if let problem = model.searchProblem {
            VStack(spacing: 10) {
                IconView(.alert, size: 22).foregroundStyle(Theme.faint)
                Text(problem).font(.vibex(size: 12.5)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                Button("Try Again", action: model.retrySearch).buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 36)
        } else if model.isSearching, results.isEmpty {
            sectionHeading(String(localized: "From the MCP Registry"))
            VStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { index in
                    PlaceholderRow()
                    if index < 2 { Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 62) }
                }
            }
            .card()
            .accessibilityLabel("Searching the MCP registry")
        } else if results.isEmpty {
            VStack(spacing: 6) {
                Text(hasFeatured ? "Nothing else in the MCP registry matches “\(model.query)”." : "No servers match “\(model.query)”.")
                    .font(.vibex(size: 12.5)).foregroundStyle(Theme.muted)
                Text("Try a product name, like postgres or slack.").font(.vibex(size: 11.5)).foregroundStyle(Theme.faint)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 36)
        } else {
            group(String(localized: "From the MCP Registry"), servers: results)
        }
    }

    private func group(_ title: String, servers: [MCPServerSpec]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionHeading(title)
            LazyVStack(spacing: 0) {
                ForEach(Array(servers.enumerated()), id: \.element.id) { index, spec in
                    MarketplaceServerRow(spec: spec, model: model)
                    if index < servers.count - 1 {
                        Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 62)
                    }
                }
            }
            .card()
        }
    }

    private func sectionHeading(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.vibex(size: 10.5, weight: .semibold))
            .tracking(0.5)
            .foregroundStyle(Theme.faint)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A plugin in the MCP marketplace's results; choosing it opens it in the Plugins half.
private struct MarketplacePluginRow: View {
    let listing: PluginListing
    let plugins: PluginsModel
    let open: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: open) {
            HStack(alignment: .top, spacing: 14) {
                PluginLogo(listing: listing, size: 32)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(listing.title).font(.vibex(size: 13.5, weight: .semibold)).foregroundStyle(Theme.text).lineLimit(1)
                        MCPChip(text: String(localized: "Plugin"))
                        PluginReviewBadge(review: listing.review)
                    }
                    if !listing.summary.isEmpty {
                        Text(listing.summary)
                            .font(.vibex(size: 12))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if plugins.isInstalled(listing) {
                    HStack(spacing: 4) {
                        IconView(.check, size: 12)
                        Text("Installed")
                    }
                    .font(.vibex(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.green)
                    .padding(.top, 2)
                } else {
                    IconView(.chevronRight, size: 12).foregroundStyle(Theme.faint).padding(.top, 4)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Theme.wash(isHovering ? 0.025 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .combine)
    }
}

/// A row-shaped hint that results are on the way.
private struct PlaceholderRow: View {
    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).fill(Theme.raised).frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 2).fill(Theme.raised).frame(width: 140, height: 10)
                RoundedRectangle(cornerRadius: 2).fill(Theme.raised.opacity(0.7)).frame(maxWidth: 360).frame(height: 8)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .accessibilityHidden(true)
    }
}

private struct MarketplaceServerRow: View {
    let spec: MCPServerSpec
    let model: MCPServersModel
    @State private var isHovering = false

    private var scopes: Set<InstalledMCPServer.Scope> { model.installedScopes(of: spec) }
    private var needsKey: Bool { spec.inputs.contains(where: \.isRequired) }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ServerLogo(name: spec.name, domain: ServerDomain.root(for: spec), size: 32)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(spec.title).font(.vibex(size: 13.5, weight: .semibold)).foregroundStyle(Theme.text).lineLimit(1)
                    MCPChip(text: spec.kindLabel)
                    if needsKey { MCPChip(text: String(localized: "Needs a key")) }
                }
                if !spec.summary.isEmpty {
                    Text(spec.summary)
                        .font(.vibex(size: 12))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let homepage = spec.homepage {
                    Link(destination: homepage) {
                        HStack(spacing: 3) { Text("More info"); IconView(.arrowUpRight, size: 10) }
                            .font(.vibex(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.link)
                    }
                    .padding(.top, 2)
                    .help(homepage.absoluteString)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            actions.padding(.top, 2)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Theme.wash(isHovering ? 0.025 : 0))
        .onHover { hovering in withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering } }
    }

    @ViewBuilder
    private var actions: some View {
        if model.isInstalling(spec) {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Installing…").font(.vibex(size: 12)).foregroundStyle(Theme.muted)
            }
            .frame(minHeight: 24)
        } else if let server = model.installedServer(for: spec), model.health(of: server) == .needsSignIn, model.canRunInTerminal {
            HStack(spacing: 8) {
                installedLabel
                Button("Sign In") { model.signIn(server) }
                    .buttonStyle(.primary)
                    .controlSize(.small)
                    .help("Run claude mcp login in a terminal tab; it opens your browser.")
            }
        } else {
            // Two plain buttons rather than a menu: each scope is one click, and an installed one says so.
            HStack(spacing: 6) {
                scopeButton(.local, title: String(localized: "Project install"), help: String(localized: "Install for \(model.projectName) only, on this Mac"))
                scopeButton(.user, title: String(localized: "Global install"), help: String(localized: "Install for every project"))
            }
            .controlSize(.small)
            .fixedSize()
        }
    }

    private var installedLabel: some View {
        HStack(spacing: 4) {
            IconView(.check, size: 12)
            Text(scopes.contains(.user) ? "Global" : "Project")
        }
        .font(.vibex(size: 11.5, weight: .medium))
        .foregroundStyle(Theme.green)
    }

    @ViewBuilder
    private func scopeButton(_ scope: InstalledMCPServer.Scope, title: String, help: String) -> some View {
        let installedHere = scope == .user ? scopes.contains(.user) : !scopes.isDisjoint(with: [.local, .project])
        if installedHere {
            HStack(spacing: 4) {
                IconView(.check, size: 12)
                Text(scope == .user ? "Global" : "Project")
            }
            .font(.vibex(size: 11.5, weight: .medium))
            .foregroundStyle(Theme.green)
            .frame(minWidth: 92, minHeight: 24)
            .help(scope == .user ? String(localized: "Installed for every project") : String(localized: "Installed for \(model.projectName)"))
            .accessibilityElement(children: .combine)
        } else if scope == .user {
            Button { model.install(spec, scope: scope) } label: { Text(title).font(.vibex(size: 12, weight: .medium)) }
                .buttonStyle(.primary)
                .help(help)
        } else {
            Button { model.install(spec, scope: scope) } label: { Text(title).font(.vibex(size: 12, weight: .medium)) }
                .buttonStyle(.bordered)
                .help(help)
        }
    }
}

/// API keys and tokens a server needs before it can start.
private struct InstallFieldsSheet: View {
    let spec: MCPServerSpec
    let scope: InstalledMCPServer.Scope
    let model: MCPServersModel
    @State private var values: [String: String] = [:]
    @FocusState private var focused: String?
    @Environment(\.dismiss) private var dismiss

    private var isComplete: Bool {
        !spec.inputs.contains { $0.isRequired && (values[$0.name] ?? "").trimmingCharacters(in: .whitespaces).isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                ServerLogo(name: spec.name, domain: ServerDomain.root(for: spec), size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Install \(spec.title)").font(.vibex(size: 15, weight: .semibold)).foregroundStyle(Theme.text)
                    Text(scope == .user ? "For every project. Claude Code keeps these in its own config." : "For \(model.projectName) only. Claude Code keeps these in its own config.")
                        .font(.vibex(size: 12))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(20)
            Rectangle().fill(Theme.line).frame(height: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(spec.inputs, id: \.self) { field in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Text(field.name).font(.vibex(size: 12, weight: .medium)).foregroundStyle(Theme.text)
                                if !field.isRequired { Text("Optional").font(.vibex(size: 11)).foregroundStyle(Theme.faint) }
                            }
                            Group {
                                if field.isSecret {
                                    SecureField(field.name, text: binding(field.name))
                                } else {
                                    TextField(field.name, text: binding(field.name))
                                }
                            }
                            .textFieldStyle(.roundedBorder)
                            .focused($focused, equals: field.name)
                            .accessibilityLabel(field.name)
                            if let summary = field.summary, !summary.isEmpty {
                                Text(summary).font(.vibex(size: 11)).foregroundStyle(Theme.faint).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .frame(maxHeight: 360)
            .fixedSize(horizontal: false, vertical: true)
            Rectangle().fill(Theme.line).frame(height: 1)
            HStack {
                Spacer()
                Button("Cancel") {
                    model.pendingInstall = nil
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("Install") {
                    let trimmed = values.mapValues { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    model.install(spec, scope: scope, values: trimmed)
                    dismiss()
                }
                .buttonStyle(.primary)
                .keyboardShortcut(.defaultAction)
                .disabled(!isComplete)
            }
            .padding(16)
        }
        .frame(width: 440)
        .background(Theme.background)
        .onAppear { focused = spec.inputs.first?.name }
    }

    private func binding(_ key: String) -> Binding<String> {
        Binding(get: { values[key] ?? "" }, set: { values[key] = $0 })
    }
}
