import AppKit
import SwiftUI

/// The Explorer sidebar, like VS Code's: the project's files as a tree. A click on a file opens it
/// in a preview tab (replaced by the next one), a double click keeps it open. Changed files carry
/// git's colour and letter, and folders a dot when something inside changed.
struct ExplorerSidebar: View {
    let model: ExplorerModel
    let open: (URL, _ keep: Bool) -> Void
    /// Opens the file's diff, when Source Control has one for it.
    let openChanges: (URL) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text(model.root.lastPathComponent.uppercased())
                    .font(.vibex(size: 11, weight: .semibold))
                    .tracking(0.4)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                Spacer()
                changesToggle
                ToolbarIconButton(icon: .chevronUp, help: String(localized: "Collapse Folders"), action: model.collapseAll)
                ToolbarIconButton(icon: .folder, help: String(localized: "Show in Finder")) { NSWorkspace.shared.open(model.root) }
            }
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .frame(height: 38)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(model.rows, id: \.node.id) { row in
                            let decoration = model.decoration(for: row.node)
                            ExplorerRow(
                                node: row.node,
                                depth: row.depth,
                                isExpanded: model.isExpanded(row.node),
                                isSelected: model.selection == row.node.url,
                                isIgnored: model.isIgnored(row.node),
                                decoration: decoration,
                                folderDecoration: model.folderDecoration(for: row.node),
                                relativePath: model.relativePath(row.node.url),
                                click: { click(row.node, decoration) },
                                doubleClick: {
                                    guard !row.node.isDirectory else { return }
                                    if decoration == .deleted { openChanges(row.node.url) } else { open(row.node.url, true) }
                                },
                                openChanges: decoration == nil || row.node.isDirectory ? nil : { openChanges(row.node.url) }
                            )
                            .id(row.node.url)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .overlay {
                    if model.showsChangesOnly, model.decorations.isEmpty {
                        Text("No changes")
                            .font(.vibex(size: 12))
                            .foregroundStyle(Theme.faint)
                    }
                }
                .onChange(of: model.selection) { _, url in
                    guard let url else { return }
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(url, anchor: .center) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear(perform: model.start)
        // Another panel in front: stop re-listing folders on every file event nobody sees.
        .onDisappear(perform: model.stop)
    }

    /// Shows only what changed. Tinted while on, so the filtered tree is never mistaken for the whole.
    private var changesToggle: some View {
        let count = model.decorations.count
        let help = model.showsChangesOnly
            ? String(localized: "Show All Files")
            : String(localized: "Show Only Changed Files (\(count))")
        return ToolbarIconButton(icon: .compare, help: help, isActive: model.showsChangesOnly) {
            model.showsChangesOnly.toggle()
        }
        .background(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Theme.wash(model.showsChangesOnly ? 0.1 : 0))
        )
        .accessibilityLabel(Text("Show Only Changed Files"))
        .accessibilityAddTraits(model.showsChangesOnly ? .isSelected : [])
    }

    private func click(_ node: FileNode, _ decoration: FileDecoration?) {
        if node.isDirectory {
            model.toggle(node)
        } else {
            model.selection = node.url
            // A deleted file is only its diff now.
            if decoration == .deleted { openChanges(node.url) } else { open(node.url, false) }
        }
    }
}

extension FileDecoration {
    /// The app's palette, so the tree matches Source Control's colours in Light and Dark.
    var color: Color {
        switch self {
        case .modified: Theme.orange
        case .added, .untracked: Theme.green
        case .deleted: Theme.red
        case .renamed: Theme.link
        case .conflicted: Theme.violet
        }
    }
}

private struct ExplorerRow: View {
    let node: FileNode
    let depth: Int
    let isExpanded: Bool
    let isSelected: Bool
    let isIgnored: Bool
    let decoration: FileDecoration?
    let folderDecoration: FileDecoration?
    let relativePath: String
    let click: () -> Void
    let doubleClick: () -> Void
    let openChanges: (() -> Void)?
    @State private var isHovering = false

    private var nameColor: Color {
        if let decoration { return decoration.color }
        return isSelected ? Theme.text : Theme.text.opacity(0.88)
    }

    var body: some View {
        HStack(spacing: 5) {
            Group {
                if node.isDirectory {
                    IconView(isExpanded ? .chevronDown : .chevronRight, size: 11).foregroundStyle(Theme.faint)
                } else {
                    Color.clear
                }
            }
            .frame(width: 12)
            FileIcon(node: node, isExpanded: isExpanded)
            Text(node.name)
                .font(.vibex(size: 12.5))
                .foregroundStyle(nameColor)
                .strikethrough(decoration == .deleted, color: nameColor)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 4)
            if let decoration {
                Text(decoration.letter)
                    .font(.vibexCode(size: 11.5, weight: .semibold))
                    .foregroundStyle(decoration.color)
                    .frame(width: 12)
            } else if let folderDecoration {
                // Something inside changed: findable even while the folder is closed.
                Circle()
                    .fill(folderDecoration.color.opacity(0.85))
                    .frame(width: 6, height: 6)
                    .frame(width: 12)
            }
        }
        .opacity(isIgnored ? 0.45 : 1)
        .padding(.leading, 10 + CGFloat(depth) * 14)
        .padding(.trailing, 8)
        .frame(height: 24)
        .background(
            Rectangle().fill(isSelected ? Theme.accent.opacity(0.16) : Theme.wash(isHovering ? 0.045 : 0))
        )
        .overlay(alignment: .leading) {
            if isSelected { Rectangle().fill(Theme.accent).frame(width: 2) }
        }
        .contentShape(Rectangle())
        .gesture(TapGesture(count: 2).onEnded(doubleClick).exclusively(before: TapGesture().onEnded(click)))
        .onHover { isHovering = $0 }
        .contextMenu {
            if !node.isDirectory, decoration != .deleted { Button("Open", action: doubleClick) }
            if let openChanges { Button("Open Changes", action: openChanges) }
            if decoration != .deleted {
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([node.url]) }
                Button("Open in Default App") { NSWorkspace.shared.open(node.url) }
            }
            Divider()
            Button("Copy Path") { copy(node.url.path) }
            Button("Copy Relative Path") { copy(relativePath) }
        }
        .help(decoration.map { "\(relativePath) · \($0.label)" } ?? relativePath)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(decoration?.label ?? folderDecoration.map { _ in String(localized: "Contains changes") } ?? ""))
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

/// A folder icon, a tool's logo for files we have one for, or a plain file icon.
struct FileIcon: View {
    let node: FileNode
    var isExpanded = false

    var body: some View {
        Group {
            if node.isDirectory {
                IconView(.folder, size: 14).foregroundStyle(isExpanded ? Theme.accent : Theme.muted)
            } else if let logo = Self.logo(for: node.name) {
                BrandLogoView(logo, size: 13)
            } else {
                IconView(Self.isCode(node.name) ? .fileCode : .file, size: 14).foregroundStyle(Theme.faint)
            }
        }
        .frame(width: 16, height: 16)
    }

    static func logo(for name: String) -> BrandLogo? {
        let lower = name.lowercased()
        switch lower {
        case "package.json", "package-lock.json", ".nvmrc": return .nodejs
        case "dockerfile", "docker-compose.yml", "compose.yaml", ".dockerignore": return .docker
        case ".gitignore", ".gitattributes", ".gitmodules": return .git
        case "claude.md": return .claude
        default: break
        }
        switch (lower as NSString).pathExtension {
        case "swift": return .swift
        case "py": return .python
        case "jsx", "tsx": return .react
        case "js", "mjs", "cjs", "ts": return .nodejs
        case "xcodeproj", "xcworkspace", "xcconfig", "xcassets": return .xcode
        case "sql": return .postgresql
        case "fig": return .figma
        default: return nil
        }
    }

    static func isCode(_ name: String) -> Bool {
        Language.forPath(name) != nil
    }
}
