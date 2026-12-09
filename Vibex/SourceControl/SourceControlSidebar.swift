import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The Source Control sidebar: branch, commit box, and the changed files grouped the way VS Code
/// groups them (merge conflicts, staged, changes). Selecting a file opens its diff beside the terminal.
struct SourceControlSidebar: View {
    @Bindable var model: SourceControlModel
    let window: () -> NSWindow?

    @State private var collapsed: Set<GitChange.Area> = []
    @State private var isPickingBranch = false
    @FocusState private var messageFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            if let agent = model.reviewingAgent { reviewingBar(agent) }
            switch model.state {
            case .loading:
                placeholder { ProgressView().controlSize(.small) }
            case .notRepository:
                notRepository
            case let .failed(message):
                placeholder {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.vibex(size: 12))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            case .ready:
                commitBox
                changeList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.spring(response: 0.3, dampingFraction: 1), value: model.status)
        .animation(.spring(response: 0.25, dampingFraction: 1), value: model.busy)
        .animation(.spring(response: 0.25, dampingFraction: 1), value: model.notice)
        .animation(.spring(response: 0.25, dampingFraction: 1), value: model.problem)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 6) {
            Text("Source Control")
                .font(.vibex(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer()
            if model.state == .ready {
                ToolbarIconButton(icon: .refresh, help: String(localized: "Refresh")) { model.refresh() }
                Menu {
                    Button("Stage All Changes") { model.stageAll() }
                        .disabled(model.status.unstaged.isEmpty && model.status.conflicted.isEmpty)
                    Button("Unstage All Changes") { model.unstageAll() }
                        .disabled(model.status.staged.isEmpty)
                    Button("Discard All Changes…") { model.discard(model.status.unstaged, in: window()) }
                        .disabled(model.status.unstaged.isEmpty)
                    Divider()
                    if model.status.upstream != nil {
                        Button("Pull") { model.pull() }
                        Button("Push") { model.push() }
                    } else if model.canPublish {
                        Button("Publish Branch") { model.publish() }
                    } else {
                        Button("No Remote to Push To") {}.disabled(true)
                    }
                    Divider()
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([model.folder]) }
                } label: {
                    IconView(.dots, size: 15)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("More Actions")
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(height: 38)
    }

    /// Shown while Source Control shows a parallel agent's worktree instead of the project.
    private func reviewingBar(_ agent: String) -> some View {
        HStack(spacing: 8) {
            IconView(.users, size: 14).foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 0) {
                Text("Reviewing \(agent)").font(.vibex(size: 12, weight: .semibold)).foregroundStyle(Theme.text)
                Text("Its own branch and folder").font(.vibex(size: 11)).foregroundStyle(Theme.muted)
            }
            Spacer()
            Button("Back") { model.show(checkout: nil) }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Show this project's own changes")
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.accent.opacity(0.12)))
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    // MARK: - Commit

    private var commitBox: some View {
        VStack(alignment: .leading, spacing: 8) {
            branchRow
            if let operation = model.status.operation {
                OperationBanner(
                    operation: operation,
                    hasConflicts: !model.status.conflicted.isEmpty,
                    isBusy: model.busy != nil,
                    proceed: model.continueOperation,
                    abort: model.abortOperation
                )
                .transition(.opacity)
            }
            TextField(model.isWritingMessage ? String(localized: "Writing a message…") : commitPlaceholder, text: $model.commitMessage, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.vibex(size: 12.5))
                .lineLimit(1...6)
                .focused($messageFocused)
                .disabled(model.isWritingMessage)
                .opacity(model.isWritingMessage ? 0.55 : 1)
                .padding(.leading, 9)
                .padding(.trailing, 30)
                .padding(.vertical, 7)
                .overlay(alignment: .topTrailing) {
                    WriteMessageButton(
                        isWriting: model.isWritingMessage,
                        isEnabled: model.canWriteMessage,
                        stagedOnly: !model.status.staged.isEmpty,
                        action: model.writeMessage
                    )
                    .padding(.top, 3)
                    .padding(.trailing, 3)
                }
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(messageFocused ? Color.accentColor.opacity(0.7) : Color.primary.opacity(0.08), lineWidth: messageFocused ? 1.5 : 1)
                )
                .onKeyPress(.return, phases: .down) { press in
                    guard press.modifiers.contains(.command) else { return .ignored }
                    model.commit()
                    return .handled
                }
                .onKeyPress(.escape) {
                    guard model.isWritingMessage else { return .ignored }
                    model.cancelMessage()
                    return .handled
                }
            if let error = model.messageError {
                HStack(alignment: .top, spacing: 6) {
                    IconView(.alert, size: 12)
                        .foregroundStyle(Theme.red)
                        .padding(.top, 1)
                    Text(error)
                        .font(.vibex(size: 11.5))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button { model.messageError = nil } label: {
                        IconView(.close, size: 9.5)
                            .foregroundStyle(.secondary)
                            .frame(width: 16, height: 16)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressFeedbackButtonStyle())
                    .help("Dismiss")
                }
                .transition(.opacity)
            }
            Button(action: model.commit) {
                HStack(spacing: 6) {
                    if model.busy == String(localized: "Committing…") {
                        ProgressView().controlSize(.mini)
                    } else {
                        IconView(.check, size: 12.5)
                    }
                    Text(commitTitle)
                        .font(.vibex(size: 12.5, weight: .medium))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .controlSize(.regular)
            .disabled(!model.canCommit)

            if let busy = model.busy, busy != String(localized: "Committing…") {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text(busy).font(.vibex(size: 11.5)).foregroundStyle(.secondary)
                }
                .transition(.opacity)
            }
            if let problem = model.problem {
                ProblemRow(problem: problem, fix: model.fix, dismiss: { model.problem = nil })
                    .transition(.opacity)
            } else if let notice = model.notice {
                NoticeRow(notice: notice, model: model)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    private var branchRow: some View {
        HStack(spacing: 6) {
            Button {
                isPickingBranch.toggle()
            } label: {
                HStack(spacing: 8) {
                    IconView(model.status.branch == nil ? .commit : .branch, size: 14)
                        .foregroundStyle(model.status.branch == nil ? Theme.orange : Theme.text)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 4) {
                            Text(model.headTitle)
                                .font(.vibex(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.text)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            IconView(.chevronDown, size: 9)
                                .foregroundStyle(Theme.muted)
                        }
                        Text(model.headDetail)
                            .font(.vibex(size: 11))
                            .foregroundStyle(model.status.branch == nil ? Theme.orange : Theme.muted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .padding(.vertical, 3)
                .padding(.horizontal, 5)
                .background(
                    RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                        .fill(isPickingBranch ? Theme.wash(0.1) : .clear)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(PressFeedbackButtonStyle())
            .padding(.leading, -5)
            .help(String(localized: "Switch or create a branch"))
            .popover(isPresented: $isPickingBranch, arrowEdge: .bottom) {
                BranchPicker(model: model) { isPickingBranch = false }
            }
            Spacer(minLength: 4)
            if model.status.behind > 0 {
                SyncChip(icon: .arrowDown, count: model.status.behind, help: String(localized: "Pull \(model.status.behind) from \(model.status.upstream ?? String(localized: "upstream"))")) { model.pull() }
            }
            if model.status.ahead > 0 {
                SyncChip(icon: .arrowUp, count: model.status.ahead, help: String(localized: "Push \(model.status.ahead) to \(model.status.upstream ?? String(localized: "upstream"))")) { model.push() }
            }
            // While the commit notice offers Publish, one button for it is enough.
            if model.canPublish, !isCommitNotice {
                SyncChip(icon: .upload, label: String(localized: "Publish"), help: String(localized: "Push \(model.branchLabel) to the remote and track it")) { model.publish() }
            }
        }
    }

    private var isCommitNotice: Bool {
        if case .committed = model.notice { return true }
        return false
    }

    private var commitPlaceholder: String {
        String(localized: "Message (⌘↩ to commit on \(model.branchLabel))")
    }

    private var commitTitle: String {
        if model.status.staged.isEmpty, !model.status.isClean { return String(localized: "Commit All") }
        return String(localized: "Commit")
    }

    // MARK: - Changes

    @ViewBuilder
    private var changeList: some View {
        Divider()
        if model.status.isClean {
            placeholder {
                VStack(spacing: 6) {
                    IconView(.checkCircle, size: 25.5)
                        .foregroundStyle(.secondary)
                    Text("No changes")
                        .font(.vibex(size: 12.5, weight: .medium))
                    Text("The working tree matches \(model.branchLabel).")
                        .font(.vibex(size: 11.5))
                        .foregroundStyle(.secondary)
                }
            }
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                    group(.conflicted, title: String(localized: "Merge Changes"), changes: model.status.conflicted)
                    group(.staged, title: String(localized: "Staged Changes"), changes: model.status.staged)
                    group(.unstaged, title: String(localized: "Changes"), changes: model.status.unstaged)
                }
                .padding(.bottom, 8)
            }
            .scrollIndicators(.automatic)
        }
    }

    @ViewBuilder
    private func group(_ area: GitChange.Area, title: String, changes: [GitChange]) -> some View {
        if !changes.isEmpty {
            Section {
                if !collapsed.contains(area) {
                    ForEach(changes) { change in
                        ChangeRow(
                            change: change,
                            isSelected: model.selection?.id == change.id,
                            select: { model.select(change) },
                            stage: { model.stage([change]) },
                            unstage: { model.unstage([change]) },
                            discard: { model.discard([change], in: window()) },
                            open: { NSWorkspace.shared.open(model.folder.appendingPathComponent(change.path)) },
                            reveal: { NSWorkspace.shared.activateFileViewerSelecting([model.folder.appendingPathComponent(change.path)]) }
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            } header: {
                GroupHeader(
                    title: title,
                    count: changes.count,
                    isCollapsed: collapsed.contains(area),
                    toggle: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 1)) {
                            if collapsed.contains(area) { collapsed.remove(area) } else { collapsed.insert(area) }
                        }
                    },
                    actions: groupActions(area, changes)
                )
            }
        }
    }

    private func groupActions(_ area: GitChange.Area, _ changes: [GitChange]) -> [RowAction] {
        switch area {
        case .staged:
            [RowAction(icon: .minus, help: String(localized: "Unstage All")) { model.unstage(changes) }]
        case .unstaged:
            [
                RowAction(icon: .undo, help: String(localized: "Discard All…")) { model.discard(changes, in: window()) },
                RowAction(icon: .plus, help: String(localized: "Stage All")) { model.stage(changes) },
            ]
        case .conflicted:
            [RowAction(icon: .plus, help: String(localized: "Mark All Resolved")) { model.stage(changes) }]
        }
    }

    // MARK: - Empty states

    private var notRepository: some View {
        placeholder {
            VStack(spacing: 10) {
                IconView(.branch, size: 27.5)
                    .foregroundStyle(.secondary)
                Text("Not a Git repository")
                    .font(.vibex(size: 13, weight: .medium))
                Text("Start tracking changes in this folder.")
                    .font(.vibex(size: 11.5))
                    .foregroundStyle(.secondary)
                Button {
                    model.initializeRepository()
                } label: {
                    Text("Initialize Repository").font(.vibex(size: 12.5, weight: .medium))
                }
                .buttonStyle(.primary)
                .disabled(model.busy != nil)
            }
        }
    }

    private func placeholder(@ViewBuilder _ content: () -> some View) -> some View {
        content()
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Rows

struct RowAction: Identifiable {
    let icon: Icon
    let help: String
    let action: () -> Void
    var id: String { icon.rawValue }
}

private struct GroupHeader: View {
    let title: String
    let count: Int
    let isCollapsed: Bool
    let toggle: () -> Void
    let actions: [RowAction]
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 4) {
            IconView(.chevronRight, size: 10.5)
                .foregroundStyle(.secondary)
                .rotationEffect(.degrees(isCollapsed ? 0 : 90))
                .frame(width: 14)
            Text(title)
                .font(.vibex(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer()
            if isHovering {
                ForEach(actions) { action in
                    HoverIconButton(icon: action.icon, help: action.help, action: action.action)
                }
                .transition(.opacity)
            }
            Text("\(count)")
                .font(.vibex(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(Capsule().fill(Color.primary.opacity(0.08)))
                .contentTransition(.numericText())
        }
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .frame(height: 28)
        .background(Theme.surface)
        .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
        .onHover { hovering in withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering } }
    }
}

private struct ChangeRow: View {
    let change: GitChange
    let isSelected: Bool
    let select: () -> Void
    let stage: () -> Void
    let unstage: () -> Void
    let discard: () -> Void
    let open: () -> Void
    let reveal: () -> Void
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 7) {
            Image(nsImage: Self.icon(for: change.path))
                .resizable()
                .frame(width: 16, height: 16)
            HStack(spacing: 5) {
                Text(change.fileName)
                    .font(.vibex(size: 12.5))
                    .strikethrough(change.kind == .deleted, color: .secondary)
                    .lineLimit(1)
                    .layoutPriority(1)
                if !change.directory.isEmpty {
                    Text(change.directory)
                        .font(.vibex(size: 11))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
            }
            Spacer(minLength: 4)
            // The selected row keeps its actions, so they don't depend on where the pointer is.
            if isHovering || isSelected {
                HStack(spacing: 0) {
                    HoverIconButton(icon: .file, help: String(localized: "Open File"), action: open)
                    switch change.area {
                    case .unstaged:
                        HoverIconButton(icon: .undo, help: change.kind == .untracked ? String(localized: "Delete File…") : String(localized: "Discard Changes…"), action: discard)
                        HoverIconButton(icon: .plus, help: String(localized: "Stage Changes"), action: stage)
                    case .staged:
                        HoverIconButton(icon: .minus, help: String(localized: "Unstage Changes"), action: unstage)
                    case .conflicted:
                        HoverIconButton(icon: .plus, help: String(localized: "Mark Resolved"), action: stage)
                    }
                }
                .transition(.opacity)
            }
            Text(change.kind.letter)
                .font(.vibexCode(size: 11.5, weight: .semibold))
                .foregroundStyle(change.kind.color)
                .frame(width: 12)
                .help(change.kind.label)
        }
        .padding(.leading, 22)
        .padding(.trailing, 12)
        .frame(height: 26)
        .background(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.22) : (isHovering ? Color.primary.opacity(0.06) : .clear))
                .padding(.horizontal, 6)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: select)
        .onHover { hovering in withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering } }
        .contextMenu {
            Button("Open Changes", action: select)
            Button("Open File", action: open)
            Button("Show in Finder", action: reveal)
            Button("Copy Path") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(change.path, forType: .string)
            }
            Divider()
            switch change.area {
            case .unstaged:
                Button("Stage Changes", action: stage)
                Button(change.kind == .untracked ? "Delete File…" : "Discard Changes…", action: discard)
            case .staged:
                Button("Unstage Changes", action: unstage)
            case .conflicted:
                Button("Mark Resolved", action: stage)
            }
        }
        .help(change.originalPath.map { "\($0) → \(change.path)" } ?? change.path)
    }

    private static func icon(for path: String) -> NSImage {
        let ext = (path as NSString).pathExtension
        return NSWorkspace.shared.icon(for: ext.isEmpty ? .data : (UTType(filenameExtension: ext) ?? .data))
    }
}

private struct HoverIconButton: View {
    let icon: Icon
    let help: String
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            IconView(icon, size: 12.5)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color.primary.opacity(isHovering ? 0.1 : 0))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .help(help)
        .onHover { isHovering = $0 }
    }
}

private struct SyncChip: View {
    let icon: Icon
    let label: String
    let help: String
    let action: () -> Void

    init(icon: Icon, count: Int, help: String, action: @escaping () -> Void) {
        self.init(icon: icon, label: "\(count)", help: help, action: action)
    }

    init(icon: Icon, label: String, help: String, action: @escaping () -> Void) {
        self.icon = icon
        self.label = label
        self.help = help
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 2) {
                IconView(icon, size: 11)
                Text(label).font(.vibex(size: 11, weight: .semibold))
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(Color.accentColor.opacity(0.15)))
            .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .help(help)
    }
}

/// What just happened, with the next step: Push after a commit, Undo after a discard.
private struct NoticeRow: View {
    let notice: SourceControlModel.Notice
    let model: SourceControlModel

    var body: some View {
        HStack(spacing: 8) {
            IconView(icon, size: 15)
                .foregroundStyle(tint)
            text
                .font(.vibex(size: 12))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            action
            Button(action: model.dismissNotice) {
                IconView(.close, size: 10.5)
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressFeedbackButtonStyle())
            .help("Dismiss")
        }
        .padding(.leading, 10)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(tint.opacity(0.1)))
    }

    private var icon: Icon {
        switch notice {
        case .committed: .checkCircle
        case .pushed: .upload
        case .discarded: .undo
        }
    }

    private var tint: Color {
        switch notice {
        case .committed, .pushed: Theme.green
        case .discarded: Theme.muted
        }
    }

    private var text: Text {
        switch notice {
        case let .committed(hash, branch):
            hash.isEmpty ? Text("Committed to \(branch)") : Text("Committed \(Text(hash).font(.vibexCode(size: 11.5, weight: .semibold))) to \(branch)")
        case let .pushed(destination):
            Text("Pushed to \(destination)")
        case let .discarded(summary):
            Text(summary)
        }
    }

    @ViewBuilder
    private var action: some View {
        switch notice {
        case .committed where model.canPublish:
            noticeButton(String(localized: "Publish"), prominent: true, action: model.publish)
        case .committed where model.hasPushWork:
            noticeButton(String(localized: "Push"), prominent: true, action: model.push)
        case .discarded where model.canUndoDiscard:
            noticeButton(String(localized: "Undo"), prominent: false, action: model.undoDiscard)
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private func noticeButton(_ title: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        let label = Text(title).font(.vibex(size: 12, weight: .medium))
        if prominent {
            Button(action: action) { label }.buttonStyle(.primary).controlSize(.small).disabled(model.busy != nil)
        } else {
            Button(action: action) { label }.buttonStyle(.bordered).controlSize(.small).disabled(model.busy != nil)
        }
    }
}

/// A git failure in plain words, the button that usually fixes it, and git's own text on hover.
private struct ProblemRow: View {
    let problem: GitProblem
    let fix: (GitProblem.Fix) -> Void
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            IconView(.alert, size: 14)
                .foregroundStyle(Color(nsColor: .systemRed))
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 6) {
                Text(problem.message)
                    .font(.vibex(size: 12))
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .help(problem.detail ?? problem.message)
                if let action = problem.fix {
                    Button {
                        fix(action)
                    } label: {
                        Text(action == .pull ? "Pull" : "Publish Branch").font(.vibex(size: 12, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: dismiss) {
                IconView(.close, size: 10.5)
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressFeedbackButtonStyle())
            .help("Dismiss")
        }
        .padding(.leading, 10)
        .padding(.vertical, 2)
        .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color(nsColor: .systemRed).opacity(0.1)))
    }
}

/// The sparkle in the message field: asks Claude for a message, and stops it while it writes.
private struct WriteMessageButton: View {
    let isWriting: Bool
    let isEnabled: Bool
    let stagedOnly: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            ZStack {
                if isWriting {
                    ProgressView().controlSize(.mini)
                        .transition(.opacity)
                } else {
                    IconView(.sparkles, size: 13)
                        .transition(.opacity)
                }
            }
            .frame(width: 24, height: 24)
            .background(
                RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                    .fill(Theme.wash(isHovering && (isEnabled || isWriting) ? 0.1 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .foregroundStyle(isEnabled || isWriting ? Theme.text : Theme.faint)
        .disabled(!isEnabled && !isWriting)
        .keyboardShortcut("g", modifiers: [.command, .option])
        .help(help)
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.15), value: isWriting)
    }

    private var help: String {
        if isWriting { return String(localized: "Stop writing (Esc)") }
        if !isEnabled { return String(localized: "Nothing to describe yet") }
        return stagedOnly
            ? String(localized: "Write a message for the staged changes with Claude (⌥⌘G)")
            : String(localized: "Write a message for all changes with Claude (⌥⌘G)")
    }
}

/// A rebase, merge or cherry-pick left half done, with the two ways out.
private struct OperationBanner: View {
    let operation: GitOperation
    let hasConflicts: Bool
    let isBusy: Bool
    let proceed: () -> Void
    let abort: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                IconView(.merge, size: 13)
                    .foregroundStyle(Theme.orange)
                Text(operation.title)
                    .font(.vibex(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Text(hasConflicts ? String(localized: "Resolve the conflicts below and stage them, then continue.") : String(localized: "Ready to continue."))
                .font(.vibex(size: 11.5))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Button(action: proceed) { Text("Continue").font(.vibex(size: 12, weight: .medium)) }
                    .buttonStyle(.primary)
                    .controlSize(.small)
                    .disabled(hasConflicts || isBusy)
                    .help(Text(verbatim: "git \(operation.verb) --continue"))
                Button(action: abort) { Text("Abort").font(.vibex(size: 12, weight: .medium)) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(isBusy)
                    .help(Text(verbatim: "git \(operation.verb) --abort"))
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).fill(Theme.orange.opacity(0.12)))
    }
}

extension GitChange.Kind {
    var color: Color {
        switch self {
        case .modified, .typeChanged: Color(nsColor: .systemOrange)
        case .added, .untracked, .copied: Color(nsColor: .systemGreen)
        case .deleted, .conflicted: Color(nsColor: .systemRed)
        case .renamed: Color(nsColor: .systemBlue)
        }
    }
}
