import AppKit
import SwiftUI

/// Claude's plugin directory and the user's marketplaces: a searchable list with installed plugins on
/// top, and the selected plugin's details beside it.
struct PluginsBrowserView: View {
    @Bindable var model: PluginsModel
    @FocusState private var searchFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                toolbar
                Rectangle().fill(Theme.line).frame(height: 1)
                list
            }
            .frame(minWidth: 340, maxWidth: .infinity)
            if let selected = model.selected {
                Rectangle().fill(Theme.line).frame(width: 1)
                PluginDetailView(listing: selected, model: model)
                    .frame(minWidth: 320, idealWidth: 400, maxWidth: 440)
                    .id(selected.id)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(x: 16)))
            }
        }
        .background(Theme.background)
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 1), value: model.selectedID == nil)
        .onAppear {
            model.refresh()
            searchFocused = true
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in model.refresh() }
    }

    // MARK: Toolbar

    private var toolbar: some View {
        VStack(alignment: .leading, spacing: 10) {
            searchField
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(PluginFilter.allCases, id: \.self) { filter in
                        PluginFilterChip(title: filter.title, help: filter.help, isOn: model.query.filters.contains(filter)) {
                            model.toggle(filter)
                        }
                    }
                }
            }
            .scrollIndicators(.never)
            HStack(spacing: 10) {
                statusLine
                Spacer(minLength: 8)
                categoryMenu
                sortMenu
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            IconView(.search, size: 14).foregroundStyle(Theme.muted)
            TextField("Search plugins by name, publisher or what they do", text: $model.query.text)
                .textFieldStyle(.plain)
                .font(.vibex(size: 13.5))
                .focused($searchFocused)
                .onExitCommand {
                    if !model.query.text.isEmpty { model.query.text = "" } else { model.selectedID = nil }
                }
                .onKeyPress(.downArrow) {
                    model.moveSelection(by: 1)
                    return .handled
                }
                .onKeyPress(.upArrow) {
                    model.moveSelection(by: -1)
                    return .handled
                }
            if !model.query.text.isEmpty {
                Button { model.query.text = "" } label: {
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

    /// "4,035 plugins · updated 2 hours ago ↻"
    private var statusLine: some View {
        HStack(spacing: 6) {
            if model.catalog != nil {
                Text("\(model.totalCount) plugins")
                    .font(.vibex(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .monospacedDigit()
            }
            if let fetched = model.catalog?.fetchedAt {
                Text("·").font(.vibex(size: 11.5)).foregroundStyle(Theme.faint)
                Text("updated \(fetched.formatted(.relative(presentation: .named)))")
                    .font(.vibex(size: 11.5))
                    .foregroundStyle(Date().timeIntervalSince(fetched) > 7 * 86_400 ? Theme.orange : Theme.faint)
                    .lineLimit(1)
                    .help("When Claude Code last downloaded Claude's plugin directory")
            }
            if model.isRefreshing {
                ProgressView().controlSize(.mini).accessibilityLabel("Refreshing the plugin directory")
            } else if model.catalog != nil {
                RowIconButton(icon: .refresh, help: String(localized: "Download the plugin directory again"), action: model.refreshDirectory)
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    private var categoryMenu: some View {
        Menu {
            Picker("Category", selection: $model.query.category) {
                Text("Any Category").tag(String?.none)
                Divider()
                ForEach(model.catalog?.categories ?? [], id: \.self) { category in
                    Text(PluginCategory.title(category)).tag(String?.some(category))
                }
            }
            .pickerStyle(.inline)
        } label: {
            menuLabel(model.query.category.map(PluginCategory.title) ?? String(localized: "Any Category"))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Only plugins in your marketplaces have a category")
    }

    private var sortMenu: some View {
        Menu {
            Picker("Sort", selection: $model.query.sort) {
                ForEach(PluginSort.allCases, id: \.self) { sort in
                    Text(sort.title).tag(sort)
                }
            }
            .pickerStyle(.inline)
        } label: {
            menuLabel(model.query.sort.title)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Sort")
    }

    private func menuLabel(_ text: String) -> some View {
        HStack(spacing: 4) {
            Text(text).font(.vibex(size: 11.5, weight: .medium))
            IconView(.chevronDown, size: 9)
        }
        .foregroundStyle(Theme.muted)
        .padding(.horizontal, 7)
        .frame(height: 22)
        .background(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).fill(Theme.raised))
    }

    // MARK: List

    @ViewBuilder
    private var list: some View {
        if model.catalog == nil {
            VStack(spacing: 0) {
                ForEach(0..<6, id: \.self) { _ in PluginPlaceholderRow() }
                Spacer()
            }
            .accessibilityLabel("Reading Claude Code's plugin directory")
        } else if model.listings.isEmpty {
            EmptyDirectoryView(model: model)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                        banners
                        if !model.installedResults.isEmpty {
                            Section {
                                rows(model.installedResults)
                            } header: {
                                PluginSectionHeader(title: String(localized: "Installed"), count: model.installedResults.count)
                            }
                        }
                        Section {
                            rows(model.results)
                            if model.totalCount == 0 { noMatches }
                        } header: {
                            PluginSectionHeader(
                                title: model.installedResults.isEmpty ? String(localized: "Plugins") : String(localized: "More Plugins"),
                                count: model.results.count
                            )
                        }
                    }
                    .padding(.bottom, 16)
                }
                .scrollIndicators(.automatic)
                .onChange(of: model.selectedID) { _, id in
                    guard let id else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { proxy.scrollTo(id) }
                }
            }
        }
    }

    private func rows(_ listings: [PluginListing]) -> some View {
        ForEach(listings) { listing in
            PluginRow(listing: listing, model: model, isSelected: model.selectedID == listing.id)
                .id(listing.id)
        }
    }

    @ViewBuilder
    private var banners: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let problem = model.problem, model.selected == nil {
                MCPProblemBanner(text: problem)
            }
            switch model.catalog?.directory {
            case .missing?:
                DirectoryBanner(
                    text: String(localized: "Showing plugins from your marketplaces only. Claude Code hasn't downloaded Claude's plugin directory on this Mac yet."),
                    action: String(localized: "Download Directory"),
                    model: model
                )
            case .unreadable?:
                DirectoryBanner(
                    text: String(localized: "Vibex couldn't read Claude Code's copy of the plugin directory. It may be from a newer Claude Code, or still being written."),
                    action: String(localized: "Download Again"),
                    model: model
                )
            default:
                EmptyView()
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, model.problem != nil || model.catalog?.directory != .loaded ? 12 : 0)
    }

    private var noMatches: some View {
        VStack(spacing: 8) {
            Text(model.query.text.isEmpty ? "No plugins match these filters." : "No plugins match “\(model.query.text)”.")
                .font(.vibex(size: 12.5))
                .foregroundStyle(Theme.muted)
            if model.query.filters != PluginQuery().filters || model.query.category != nil {
                Button("Clear Filters") {
                    model.query.filters = PluginQuery().filters
                    model.query.category = nil
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }
}

// MARK: - Pieces

private struct PluginSectionHeader: View {
    let title: String
    let count: Int

    var body: some View {
        HStack(spacing: 6) {
            Text(title.uppercased())
                .font(.vibex(size: 10.5, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(Theme.faint)
            Text("\(count)").font(.vibex(size: 10.5, weight: .semibold)).foregroundStyle(Theme.faint).monospacedDigit()
            Spacer()
        }
        .padding(.horizontal, 16)
        .frame(height: 30)
        .background(Theme.background)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A square-ish toggle chip for one filter.
private struct PluginFilterChip: View {
    let title: String
    let help: String
    let isOn: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if isOn { IconView(.check, size: 10) }
                Text(title)
            }
            .font(.vibex(size: 11.5, weight: .medium))
            .foregroundStyle(isOn ? Theme.onAccent : (isHovering ? Theme.text : Theme.muted))
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).fill(isOn ? Theme.accent : Theme.card))
            .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).strokeBorder(isOn ? Color.clear : Theme.line))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .help(help)
        .onHover { isHovering = $0 }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct PluginRow: View {
    let listing: PluginListing
    let model: PluginsModel
    let isSelected: Bool
    @State private var isHovering = false

    var body: some View {
        Button { model.selectedID = listing.id } label: {
            HStack(alignment: .top, spacing: 12) {
                PluginLogo(listing: listing, size: 30)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(listing.title).font(.vibex(size: 13, weight: .semibold)).foregroundStyle(Theme.text).lineLimit(1)
                        PluginReviewBadge(review: listing.review)
                        if listing.contents?.mcpServers.isEmpty == false { MCPChip(text: "MCP") }
                    }
                    if !listing.summary.isEmpty {
                        Text(listing.summary)
                            .font(.vibex(size: 12))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let meta {
                        Text(meta).font(.vibex(size: 11)).foregroundStyle(Theme.faint).lineLimit(1).padding(.top, 1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                PluginStatus(listing: listing, model: model).padding(.top, 1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(isSelected ? Theme.raised : Theme.wash(isHovering ? 0.03 : 0))
            .overlay(alignment: .leading) {
                if isSelected { Rectangle().fill(Theme.accent).frame(width: 2) }
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 58)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// "obra · 1.1M installs · v7.0.2"
    private var meta: String? {
        var parts: [String] = []
        if let byline = listing.byline { parts.append(byline) }
        if let installs = listing.installs { parts.append(String(localized: "\(installs.formatted(.number.notation(.compactName))) installs")) }
        if listing.marketplace != PluginDirectory.marketplace { parts.append(listing.marketplace) }
        if !listing.worksInClaudeCode { parts.append(String(localized: "Not for Claude Code")) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// Installed and on, off, or busy, at the end of a row.
private struct PluginStatus: View {
    let listing: PluginListing
    let model: PluginsModel

    var body: some View {
        if let activity = model.activity[listing.id] {
            HStack(spacing: 5) {
                ProgressView().controlSize(.mini)
                Text(activity.title).font(.vibex(size: 11)).foregroundStyle(Theme.muted)
            }
        } else if model.isInstalled(listing) {
            let isOn = model.isEnabled(listing)
            HStack(spacing: 5) {
                Circle().fill(isOn ? Theme.green : Theme.faint).frame(width: 6, height: 6)
                Text(isOn ? "On" : "Off").font(.vibex(size: 11, weight: .medium)).foregroundStyle(isOn ? Theme.green : Theme.muted)
            }
            .help(isOn ? String(localized: "Installed, and Claude Code loads it here") : String(localized: "Installed but turned off here"))
        }
    }
}

/// Who reviewed it, as a small chip: Anthropic, or a partner.
struct PluginReviewBadge: View {
    let review: PluginReview
    var long = false

    var body: some View {
        switch review {
        case .anthropic:
            chip(long ? String(localized: "Verified by Anthropic") : String(localized: "Anthropic"), color: Theme.link)
                .help("Reviewed by Anthropic before it was listed")
        case .partner:
            chip(long ? String(localized: "Partner reviewed") : String(localized: "Reviewed"), color: Theme.muted)
                .help("Reviewed by a partner before it was listed")
        case .none:
            EmptyView()
        }
    }

    private func chip(_ text: String, color: Color) -> some View {
        HStack(spacing: 3) {
            IconView(.checkCircle, size: 10)
            Text(text)
        }
        .font(.vibex(size: 10, weight: .medium))
        .foregroundStyle(color)
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 5)
        .padding(.vertical, 1)
        .background(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).fill(Theme.raised))
    }
}

/// A plugin's mark: a known brand's logo, its website's icon, else its initial on a tile.
struct PluginLogo: View {
    let listing: PluginListing
    var size: CGFloat = 30

    /// Only an exact name: plugin titles are prose, and "Claude Code Setup" isn't Claude's.
    private var brand: BrandLogo? { BrandLogo(rawValue: listing.name.lowercased()) ?? BrandLogo(rawValue: listing.title.lowercased()) }
    private var domain: String? { brand == nil ? PluginLogo.domain(of: listing) : nil }
    private var favicon: ServerFavicon? { domain.flatMap { FaviconStore.shared.icons[$0] } }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: max(Theme.controlRadius, size * 0.2), style: .continuous)
        Group {
            if let brand {
                BrandLogoView(brand, size: size * 0.6)
            } else if let favicon {
                Image(nsImage: favicon.image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: favicon.fillsTile ? size : size * 0.62, height: favicon.fillsTile ? size : size * 0.62)
                    .transition(.opacity)
            } else {
                Text(listing.title.prefix(1).uppercased()).font(.vibex(size: size * 0.45, weight: .semibold)).foregroundStyle(Theme.muted)
            }
        }
        .frame(width: size, height: size)
        .background(shape.fill(favicon?.isDark == true ? Color.white.opacity(0.92) : Theme.raised))
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.line))
        .animation(.easeOut(duration: 0.15), value: favicon)
        .accessibilityHidden(true)
        .onAppear { if let domain { FaviconStore.shared.load(domain) } }
    }

    /// The website's root domain, unless the website is just a code host.
    static func domain(of listing: PluginListing) -> String? {
        guard let homepage = listing.homepage?.absoluteString, let root = ServerDomain.root(in: homepage) else { return nil }
        return ["github.com", "gitlab.com", "bitbucket.org", "npmjs.com", "pypi.org"].contains(root) ? nil : root
    }
}

private struct PluginPlaceholderRow: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).fill(Theme.raised).frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 2).fill(Theme.raised).frame(width: 140, height: 10)
                RoundedRectangle(cornerRadius: 2).fill(Theme.raised.opacity(0.7)).frame(maxWidth: 360).frame(height: 8)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityHidden(true)
    }
}

/// The directory is missing or unreadable, with the way to fix it.
private struct DirectoryBanner: View {
    let text: String
    let action: String
    let model: PluginsModel

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            IconView(.info, size: 13).foregroundStyle(Theme.muted)
            Text(text)
                .font(.vibex(size: 11.5))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if model.isRefreshing {
                ProgressView().controlSize(.small)
            } else {
                Button(action, action: model.refreshDirectory).buttonStyle(.bordered).controlSize(.small)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).fill(Theme.raised))
    }
}

/// Nothing to show at all: no directory and no marketplaces.
private struct EmptyDirectoryView: View {
    let model: PluginsModel

    var body: some View {
        VStack(spacing: 12) {
            IconView(.puzzle, size: 26).foregroundStyle(Theme.faint)
            Text("No plugin directory yet").font(.vibex(size: 14, weight: .semibold)).foregroundStyle(Theme.text)
            Text(model.catalog?.directory == .unreadable
                ? "Vibex couldn't read Claude Code's copy of the plugin directory. Download it again to browse plugins."
                : "Claude Code keeps a copy of Claude's plugin directory on this Mac once it has looked at plugins. Vibex can ask it to download one now.")
                .font(.vibex(size: 12.5))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
            if model.isRefreshing {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("Downloading…").font(.vibex(size: 12)).foregroundStyle(Theme.muted)
                }
                .frame(height: 28)
            } else {
                Button("Download Directory", action: model.refreshDirectory).buttonStyle(.primary)
            }
            if let problem = model.problem {
                MCPProblemBanner(text: problem).frame(maxWidth: 420)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Labels

extension PluginFilter {
    var title: String {
        switch self {
        case .reviewed: String(localized: "Reviewed")
        case .anthropic: String(localized: "By Anthropic")
        case .mcpServers: String(localized: "MCP servers")
        case .skills: String(localized: "Skills")
        case .commands: String(localized: "Commands")
        case .claudeCode: "Claude Code"
        }
    }

    var help: String {
        switch self {
        case .reviewed: String(localized: "Reviewed by Anthropic or a partner before it was listed")
        case .anthropic: String(localized: "Reviewed by Anthropic")
        case .mcpServers: String(localized: "Ships MCP servers. Where the contents aren't published, its description says so.")
        case .skills: String(localized: "Ships skills. Where the contents aren't published, its description says so.")
        case .commands: String(localized: "Ships slash commands. Where the contents aren't published, its description says so.")
        case .claudeCode: String(localized: "Only plugins Claude Code can install; some are for Cowork and claude.ai only")
        }
    }
}

extension PluginSort {
    var title: String {
        switch self {
        case .popular: String(localized: "Popular")
        case .installs: String(localized: "Most Installed")
        case .updated: String(localized: "Recently Updated")
        case .name: String(localized: "Name")
        }
    }
}

extension PluginsModel.Activity {
    var title: String {
        switch self {
        case .installing: String(localized: "Installing…")
        case .uninstalling: String(localized: "Uninstalling…")
        case .enabling: String(localized: "Turning on…")
        case .disabling: String(localized: "Turning off…")
        }
    }
}

/// Marketplace categories are lowercase slugs: "development" → "Development".
enum PluginCategory {
    static func title(_ slug: String) -> String {
        slug.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }
}
