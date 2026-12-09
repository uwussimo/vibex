import SwiftUI

/// The branch menu under the branch button: search, switch to a local branch (most recent first),
/// create one from here, or check out a remote branch. Return picks the highlighted row.
struct BranchPicker: View {
    let model: SourceControlModel
    let dismiss: () -> Void

    @State private var query = ""
    @State private var highlighted = 0
    @State private var showsRemotes = false
    @FocusState private var searchFocused: Bool

    private enum Row: Identifiable, Equatable {
        case create(String)
        case branch(GitBranch)

        var id: String {
            switch self {
            case let .create(name): "create/\(name)"
            case let .branch(branch): branch.id
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            searchField
            Divider()
            content
        }
        .frame(width: 300)
        .frame(maxHeight: 380)
        .onAppear {
            model.loadBranches()
            searchFocused = true
        }
        .onChange(of: query) { highlighted = 0 }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            IconView(.search, size: 12)
                .foregroundStyle(Theme.muted)
            TextField(String(localized: "Switch to or create a branch"), text: $query)
                .textFieldStyle(.plain)
                .font(.vibex(size: 12.5))
                .focused($searchFocused)
                .onSubmit(chooseHighlighted)
                .onKeyPress(.downArrow) { move(1) }
                .onKeyPress(.upArrow) { move(-1) }
                .onExitCommand(perform: dismiss)
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
    }

    @ViewBuilder
    private var content: some View {
        if model.isLoadingBranches {
            ProgressView().controlSize(.small).frame(maxWidth: .infinity).padding(16)
        } else {
            let rows = self.rows
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                            if index == firstRemoteIndex(in: rows) {
                                sectionTitle(String(localized: "Remote"))
                            } else if index == firstLocalIndex(in: rows) {
                                sectionTitle(String(localized: "Local"))
                            }
                            rowView(row, isHighlighted: index == highlighted)
                                .id(row.id)
                                .onTapGesture { choose(row) }
                                .onHover { if $0 { highlighted = index } }
                        }
                        if rows.isEmpty {
                            Text("No branches match")
                                .font(.vibex(size: 12))
                                .foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity)
                                .padding(16)
                        }
                        if query.isEmpty, !showsRemotes, model.branches.contains(where: \.isRemote) {
                            Button {
                                showsRemotes = true
                            } label: {
                                Text("Show Remote Branches")
                                    .font(.vibex(size: 12))
                                    .foregroundStyle(Theme.link)
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onChange(of: highlighted) {
                    if rows.indices.contains(highlighted) { proxy.scrollTo(rows[highlighted].id) }
                }
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.vibex(size: 11, weight: .semibold))
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 3)
    }

    @ViewBuilder
    private func rowView(_ row: Row, isHighlighted: Bool) -> some View {
        HStack(spacing: 8) {
            switch row {
            case let .create(name):
                IconView(.plus, size: 12.5)
                    .foregroundStyle(Theme.text)
                    .frame(width: 14)
                Text("Create branch \(Text(name).font(.vibex(size: 12.5, weight: .semibold)))")
                    .font(.vibex(size: 12.5))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 4)
                Text("from \(model.headTitle)")
                    .font(.vibex(size: 11))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            case let .branch(branch):
                Group {
                    if branch.isCurrent {
                        IconView(.check, size: 12)
                    } else {
                        IconView(branch.isRemote ? .globe : .branch, size: 12)
                    }
                }
                .foregroundStyle(branch.isCurrent ? Theme.text : Theme.muted)
                .frame(width: 14)
                Text(branch.name)
                    .font(.vibex(size: 12.5, weight: branch.isCurrent ? .semibold : .regular))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 4)
                if let date = branch.date {
                    Text(date.formatted(.relative(presentation: .named)))
                        .font(.vibex(size: 11))
                        .foregroundStyle(Theme.faint)
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                .fill(isHighlighted ? Theme.wash(0.1) : .clear)
                .padding(.horizontal, 4)
        )
        .contentShape(Rectangle())
        .help(help(for: row))
    }

    private func help(for row: Row) -> String {
        switch row {
        case .create: return String(localized: "Create a branch here and switch to it. Uncommitted changes come along.")
        case let .branch(branch):
            if branch.isCurrent { return String(localized: "The current branch") }
            if branch.isRemote { return String(localized: "Check out \(branch.localName), tracking \(branch.name)") }
            return branch.upstream.map { String(localized: "Switch to \(branch.name) (tracks \($0))") } ?? String(localized: "Switch to \(branch.name)")
        }
    }

    // MARK: - Rows

    private var rows: [Row] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        let matches = model.branches.filter { needle.isEmpty || $0.name.lowercased().contains(needle) }
        let locals = matches.filter { !$0.isRemote }
        // Remote branches show when searching, or when asked for; a remote whose local copy exists is noise.
        let localNames = Set(model.branches.filter { !$0.isRemote }.map(\.name))
        let remotes = (needle.isEmpty && !showsRemotes) ? [] : matches.filter { $0.isRemote && !localNames.contains($0.localName) }
        var rows: [Row] = []
        let name = GitBranch.sanitize(query)
        if !name.isEmpty, !model.branches.contains(where: { $0.name == name || $0.localName == name }) {
            rows.append(.create(name))
        }
        rows += locals.map(Row.branch)
        rows += remotes.map(Row.branch)
        return rows
    }

    private func firstLocalIndex(in rows: [Row]) -> Int? {
        guard rows.contains(where: { if case let .branch(branch) = $0 { branch.isRemote } else { false } }) else { return nil }
        return rows.firstIndex { if case let .branch(branch) = $0 { !branch.isRemote } else { false } }
    }

    private func firstRemoteIndex(in rows: [Row]) -> Int? {
        rows.firstIndex { if case let .branch(branch) = $0 { branch.isRemote } else { false } }
    }

    private func move(_ offset: Int) -> KeyPress.Result {
        let count = rows.count
        guard count > 0 else { return .handled }
        highlighted = min(max(highlighted + offset, 0), count - 1)
        return .handled
    }

    private func chooseHighlighted() {
        let rows = self.rows
        guard rows.indices.contains(highlighted) else { return }
        choose(rows[highlighted])
    }

    private func choose(_ row: Row) {
        switch row {
        case let .create(name): model.createBranch(name)
        case let .branch(branch): model.switchBranch(branch)
        }
        dismiss()
    }
}
