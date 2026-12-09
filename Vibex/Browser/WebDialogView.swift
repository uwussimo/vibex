import SwiftUI
import WebKit

/// A page's alert, confirm, prompt or permission request, drawn over that tab's page only: the
/// terminal and the rest of the window keep working while a page waits. Return answers OK,
/// Escape answers Cancel.
struct WebDialogView: View {
    let dialog: WebDialog?
    /// The browser had the keyboard, so the dialog takes it. Otherwise typing elsewhere (the
    /// terminal) carries on, and a click on the dialog gives it the keyboard.
    var takesFocus = false

    var body: some View {
        if let dialog {
            ZStack(alignment: .top) {
                // Holds the page still: clicks don't reach it while it waits.
                Color.black.opacity(0.18)
                    .contentShape(Rectangle())
                    .onTapGesture {}
                WebDialogCard(dialog: dialog, takesFocus: takesFocus)
                    .padding(.top, 28)
                    .padding(.horizontal, 20)
            }
        }
    }
}

private struct WebDialogCard: View {
    @Bindable var dialog: WebDialog
    let takesFocus: Bool
    @FocusState private var focus: Field?

    private enum Field { case card, text }

    private var isPermission: Bool { if case .permission = dialog.kind { true } else { false } }
    private var isPrompt: Bool { if case .prompt = dialog.kind { true } else { false } }
    private var hasCancel: Bool { dialog.kind != .alert }

    private func cancel() {
        if hasCancel { dialog.respond(.dismiss) } else { dialog.accept() }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(dialog.title)
                .font(.vibex(size: 13, weight: .semibold))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)

            if !dialog.message.isEmpty {
                ScrollView {
                    Text(dialog.message)
                        .font(.vibex(size: 12.5))
                        .foregroundStyle(Theme.text)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxHeight: 220)
                .fixedSize(horizontal: false, vertical: true)
            }

            if isPrompt {
                TextField(dialog.message, text: $dialog.text)
                    .textFieldStyle(.roundedBorder)
                    .font(.vibex(size: 12.5))
                    .focused($focus, equals: .text)
                    .onSubmit { dialog.accept() }
            }

            if dialog.offersSuppression {
                Toggle(isOn: $dialog.suppressesMore) {
                    Text("Don't allow more dialogs from this page")
                        .font(.vibex(size: 12))
                        .foregroundStyle(Theme.muted)
                }
                .toggleStyle(.checkbox)
            }

            HStack(spacing: 8) {
                Spacer()
                if hasCancel {
                    Button(isPermission ? String(localized: "Don't Allow") : String(localized: "Cancel")) {
                        dialog.respond(.dismiss)
                    }
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
                }
                Button(isPermission ? String(localized: "Allow") : String(localized: "OK")) {
                    dialog.accept()
                }
                .buttonStyle(.primary)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .frame(maxWidth: 440, alignment: .leading)
        .card()
        .shadow(color: .black.opacity(0.18), radius: 18, y: 6)
        // The card itself holds the keyboard for alerts and confirms, so Return and Escape answer
        // the dialog instead of reaching the paused page.
        .focusable(!isPrompt)
        .focusEffectDisabled()
        .focused($focus, equals: .card)
        .onKeyPress(.return) {
            dialog.accept()
            return .handled
        }
        .onExitCommand { cancel() }
        .onAppear {
            if takesFocus { focus = isPrompt ? .text : .card }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}
