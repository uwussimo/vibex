import AppKit
import SwiftUI

/// One plugin: what it is, who made and reviewed it, what it adds to Claude Code and what that costs,
/// and installing, turning it off and on, and uninstalling.
struct PluginDetailView: View {
    let listing: PluginListing
    let model: PluginsModel
    @State private var confirmingUninstall: InstalledPlugin?

    private var records: [InstalledPlugin] { model.records(for: listing) }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    actions
                    if model.justInstalled == listing.id { loadNotice }
                    if let problem = model.problem { MCPProblemBanner(text: problem) }
                    if !listing.summary.isEmpty {
                        Text(listing.summary)
                            .font(.vibex(size: 12.5))
                            .foregroundStyle(Theme.text)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                    contentsSection
                    if let tokens = listing.tokens { costSection(tokens) }
                    detailsSection
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.automatic)
        }
        .background(Theme.background)
        .confirmationDialog(
            Text("Uninstall \(listing.title)?"),
            isPresented: Binding(get: { confirmingUninstall != nil }, set: { if !$0 { confirmingUninstall = nil } }),
            presenting: confirmingUninstall
        ) { record in
            Button("Uninstall", role: .destructive) { model.uninstall(record, of: listing) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Claude Code removes it and the data it saved. Install it again any time.")
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            PluginLogo(listing: listing, size: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(listing.title)
                    .font(.vibex(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                if let byline = listing.byline {
                    Text("by \(byline)").font(.vibex(size: 12)).foregroundStyle(Theme.muted)
                }
                HStack(spacing: 6) {
                    PluginReviewBadge(review: listing.review, long: true)
                    if let version = listing.version { MCPChip(text: "v\(version)") }
                    if let category = listing.category { MCPChip(text: PluginCategory.title(category)) }
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            ToolbarIconButton(icon: .close, help: String(localized: "Close")) { model.selectedID = nil }
                .keyboardShortcut(.cancelAction)
        }
    }

    // MARK: Actions

    @ViewBuilder
    private var actions: some View {
        if let activity = model.activity[listing.id] {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(activity.title).font(.vibex(size: 12.5)).foregroundStyle(Theme.muted)
            }
            .frame(minHeight: 28)
        } else if !records.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                    installRow(record)
                    if index < records.count - 1 { Rectangle().fill(Theme.line).frame(height: 1) }
                }
            }
            .card()
            if !records.contains(where: { $0.scope == .user }) {
                Button { model.install(listing, scope: .user) } label: { Text("Also install globally").font(.vibex(size: 12, weight: .medium)) }
                    .buttonStyle(.link)
                    .help("Install for every project")
            }
        } else if !listing.worksInClaudeCode {
            Text("Claude Code can't install this plugin. It's listed for Cowork and claude.ai.")
                .font(.vibex(size: 12))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Button { model.install(listing, scope: .user) } label: { Text("Global install").font(.vibex(size: 12.5, weight: .medium)) }
                        .buttonStyle(.primary)
                        .help("Install for every project")
                    Button { model.install(listing, scope: .local) } label: { Text("Project install").font(.vibex(size: 12.5, weight: .medium)) }
                        .buttonStyle(.bordered)
                        .help("Install for \(model.projectName) only, on this Mac")
                }
                Text("Global loads it in every project; Project, only in \(model.projectName) on this Mac.")
                    .font(.vibex(size: 11))
                    .foregroundStyle(Theme.faint)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func installRow(_ record: InstalledPlugin) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Circle().fill(record.isEnabled ? Theme.green : Theme.faint).frame(width: 7, height: 7)
                    Text(record.isEnabled ? "On" : "Off").font(.vibex(size: 12.5, weight: .semibold)).foregroundStyle(Theme.text)
                    MCPChip(text: record.scope == .user ? String(localized: "Global") : String(localized: "Project"))
                }
                Text(scopeLine(record))
                    .font(.vibex(size: 11))
                    .foregroundStyle(Theme.faint)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle("", isOn: Binding(get: { record.isEnabled }, set: { model.setEnabled($0, record, of: listing) }))
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .help(record.isEnabled ? String(localized: "Turn off: Claude Code stops loading it") : String(localized: "Turn on: Claude Code loads it again"))
                .accessibilityLabel(record.isEnabled ? "Turn off \(listing.title)" : "Turn on \(listing.title)")
            Button { confirmingUninstall = record } label: { Text("Uninstall").font(.vibex(size: 12, weight: .medium)) }
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private func scopeLine(_ record: InstalledPlugin) -> String {
        let place = record.scope == .user ? String(localized: "Every project") : String(localized: "Only \(model.projectName)")
        if let version = record.version { return "\(place) · v\(version)" }
        return place
    }

    /// Plugins load when a session starts; `/reload-plugins` picks them up in one that's running.
    private var loadNotice: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            IconView(.checkCircle, size: 12).foregroundStyle(Theme.green).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
            VStack(alignment: .leading, spacing: 3) {
                Text("Installed").font(.vibex(size: 12, weight: .semibold)).foregroundStyle(Theme.text)
                Text("New Claude Code sessions load it. In a session that's already running, type /reload-plugins.")
                    .font(.vibex(size: 11.5))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: model.dismissInstalledNotice) {
                IconView(.close, size: 10).foregroundStyle(Theme.muted).frame(width: 18, height: 18).contentShape(Rectangle())
            }
            .buttonStyle(PressFeedbackButtonStyle())
            .help("Dismiss")
            .accessibilityLabel("Dismiss")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).fill(Theme.green.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).strokeBorder(Theme.green.opacity(0.25)))
    }

    // MARK: Contents

    @ViewBuilder
    private var contentsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            heading(String(localized: "What it adds"))
            if let contents = listing.contents, !contents.isEmpty {
                VStack(spacing: 0) {
                    let groups = componentGroups(contents)
                    ForEach(Array(groups.enumerated()), id: \.element.title) { index, group in
                        componentRow(group)
                        if index < groups.count - 1 { Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 38) }
                    }
                }
                .card()
            } else if listing.contents != nil {
                Text("Nothing Vibex can list: no skills, commands, agents, hooks or servers in the usual places.")
                    .font(.vibex(size: 12)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Claude's directory doesn't publish a plugin's contents. Its source shows them, and Vibex lists them once it's installed.")
                    .font(.vibex(size: 12)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private struct ComponentGroup {
        var title: String
        var icon: Icon
        var names: [String]
        var isServer = false
    }

    /// MCP servers first: they run code and connect to services, so they matter most.
    private func componentGroups(_ contents: PluginContents) -> [ComponentGroup] {
        [
            ComponentGroup(title: String(localized: "MCP servers"), icon: .server, names: contents.mcpServers, isServer: true),
            ComponentGroup(title: String(localized: "Skills"), icon: .skills, names: contents.skills),
            ComponentGroup(title: String(localized: "Commands"), icon: .command, names: contents.commands.map { "/\($0)" }),
            ComponentGroup(title: String(localized: "Agents"), icon: .agents, names: contents.agents),
            ComponentGroup(title: String(localized: "Hooks"), icon: .zap, names: contents.hooks),
            ComponentGroup(title: String(localized: "LSP servers"), icon: .codeBrowser, names: contents.lspServers),
        ]
        .filter { !$0.names.isEmpty }
    }

    private func componentRow(_ group: ComponentGroup) -> some View {
        HStack(alignment: .top, spacing: 10) {
            IconView(group.icon, size: 14)
                .foregroundStyle(group.isServer ? Theme.text : Theme.muted)
                .frame(width: 16)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(group.title).font(.vibex(size: 12.5, weight: .medium)).foregroundStyle(Theme.text)
                    Text("\(group.names.count)").font(.vibex(size: 11.5)).foregroundStyle(Theme.faint).monospacedDigit()
                }
                FlowLayout(spacing: 4) {
                    ForEach(group.names.prefix(24), id: \.self) { name in
                        Text(name)
                            .font(.vibexCode(size: 10.5))
                            .foregroundStyle(group.isServer ? Theme.text : Theme.muted)
                            .lineLimit(1)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).fill(Theme.raised))
                    }
                    if group.names.count > 24 {
                        Text("+\(group.names.count - 24) more").font(.vibex(size: 10.5)).foregroundStyle(Theme.faint).padding(.vertical, 2)
                    }
                }
                if group.isServer {
                    Text("Starts with Claude Code and appears in the MCP sidebar as plugin:\(listing.name):….")
                        .font(.vibex(size: 11)).foregroundStyle(Theme.faint).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    // MARK: Cost

    private func costSection(_ tokens: PluginTokens) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            heading(String(localized: "Context cost"))
            HStack(spacing: 0) {
                costCell(String(localized: "Always loaded"), value: tokens.alwaysOn, note: String(localized: "every session"))
                Rectangle().fill(Theme.line).frame(width: 1)
                costCell(String(localized: "When used"), value: tokens.onInvoke, note: String(localized: "each time a skill or agent runs"))
            }
            .fixedSize(horizontal: false, vertical: true)
            .card()
        }
    }

    private func costCell(_ title: String, value: Int, note: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased()).font(.vibex(size: 10, weight: .semibold)).tracking(0.4).foregroundStyle(Theme.faint)
            Text("~\(Self.tokens(value)) tokens").font(.vibex(size: 14, weight: .semibold)).foregroundStyle(Theme.text).monospacedDigit()
            Text(note).font(.vibex(size: 11)).foregroundStyle(Theme.faint).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .accessibilityElement(children: .combine)
    }

    /// 980 → "980", 16786 → "16.8k"
    static func tokens(_ value: Int) -> String {
        value < 1000 ? "\(value)" : (Double(value) / 1000).formatted(.number.precision(.fractionLength(0...1))) + "k"
    }

    // MARK: Details

    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            heading(String(localized: "Details"))
            VStack(alignment: .leading, spacing: 7) {
                if let installs = listing.installs {
                    detailRow(String(localized: "Installs"), installs.formatted())
                }
                if let updated = listing.updated {
                    detailRow(String(localized: "Updated"), updated.formatted(date: .abbreviated, time: .omitted))
                }
                if !listing.surfaces.isEmpty {
                    detailRow(String(localized: "Works in"), listing.surfaces.map(Self.surfaceTitle).joined(separator: ", "))
                }
                detailRow(String(localized: "From"), listing.marketplaceLabel)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("Install").font(.vibex(size: 11.5)).foregroundStyle(Theme.faint).frame(width: 74, alignment: .leading)
                    Text(listing.installCommand)
                        .font(.vibexCode(size: 11))
                        .foregroundStyle(Theme.text)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    RowIconButton(icon: .copy, help: String(localized: "Copy the install command")) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(listing.installCommand, forType: .string)
                    }
                    .foregroundStyle(Theme.muted)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
                }
            }
            HStack(spacing: 14) {
                if let repository = listing.repository { linkButton(String(localized: "Source"), repository) }
                if let homepage = listing.homepage, homepage != listing.repository { linkButton(String(localized: "Website"), homepage) }
            }
            .padding(.top, 4)
        }
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title).font(.vibex(size: 11.5)).foregroundStyle(Theme.faint).frame(width: 74, alignment: .leading)
            Text(value).font(.vibex(size: 12)).foregroundStyle(Theme.text).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private func linkButton(_ title: String, _ url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 3) { Text(title); IconView(.arrowUpRight, size: 10) }
                .font(.vibex(size: 12, weight: .medium))
                .foregroundStyle(Theme.link)
        }
        .help(url.absoluteString)
    }

    private func heading(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.vibex(size: 10.5, weight: .semibold))
            .tracking(0.5)
            .foregroundStyle(Theme.faint)
            .accessibilityAddTraits(.isHeader)
    }

    static func surfaceTitle(_ surface: String) -> String {
        switch surface {
        case "claude_code": "Claude Code"
        case "cowork": "Cowork"
        case "claude_ai": "claude.ai"
        default: surface
        }
    }
}
