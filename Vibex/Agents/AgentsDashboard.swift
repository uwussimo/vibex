import SwiftUI

/// Claude Code and Codex at a glance: plan windows, spending, what is running now, and the trends
/// behind them. Shown in the AI Usage editor tab.
struct AgentsDashboard: View {
    let store: AgentUsageStore
    /// Off only for rendering to an image, which can't see inside a scroll view.
    var scrolls = true

    var body: some View {
        VStack(spacing: 0) {
            header
            if let summary = store.summary {
                let page = content(summary)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 18)
                    .frame(maxWidth: 980)
                    .frame(maxWidth: .infinity)
                if scrolls {
                    ScrollView { page }.scrollIndicators(.automatic)
                } else {
                    page
                }
            } else {
                VStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("Reading Claude Code logs…")
                        .font(.vibex(size: 12.5))
                        .foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Theme.background)
        .onAppear { store.appear() }
        .onDisappear { store.disappear() }
    }

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Usage")
                    .font(.vibex(size: 20, weight: .semibold))
                Text("Claude Code and Codex on this Mac, read from their own logs.")
                    .font(.vibex(size: 12))
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            Circle()
                .fill(Theme.green)
                .frame(width: 7, height: 7)
                .opacity(store.isRefreshing ? 1 : 0.35)
                .animation(.easeInOut(duration: 0.3), value: store.isRefreshing)
                .help(store.lastUpdated.map { String(localized: "Updated \($0.formatted(.relative(presentation: .named)))") } ?? String(localized: "Updating…"))
            ToolbarIconButton(icon: .refresh, help: String(localized: "Refresh"), action: store.refresh)
        }
        .padding(.leading, 22)
        .padding(.trailing, 10)
        .frame(height: 64)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }

    private func content(_ summary: AgentUsageSummary) -> some View {
        VStack(spacing: 12) {
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    ClaudeCard(summary: summary, plan: store.plan, store: store)
                    CodexCard(limits: store.codex, installed: store.codexInstalled)
                }
                GridRow {
                    SpendingCard(summary: summary, plan: store.plan, periodDays: Binding(get: { store.periodDays }, set: { store.periodDays = $0 }))
                    NowCard(sessions: summary.active)
                }
            }
            TrendCard(days: summary.trend, total: summary.periodCost)
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    SharesCard(title: String(localized: "Models"), icon: .cpu, shares: summary.models, tint: AgentColors.claude)
                    SharesCard(title: String(localized: "Projects"), icon: .folder, shares: summary.projects, tint: Theme.text)
                }
            }
            ActivityCard(summary: summary)
        }
    }
}

/// Each tool keeps its own colour, the only colour on the page besides warnings.
enum AgentColors {
    static let claude = Color(nsColor: .vibex(0xC8643F, 0xDE7A52))
    static let codex = Color(nsColor: .vibex(0x4A63D9, 0x7F92FF))
}

// MARK: - Card chrome

private struct Card<Content: View, Accessory: View>: View {
    let title: String
    let icon: Icon
    var tint: Color = Theme.muted
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                IconView(icon, size: 13)
                    .foregroundStyle(tint)
                    .frame(width: 15)
                Text(title.uppercased())
                    .font(.vibex(size: 11, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(Theme.muted)
                Spacer(minLength: 6)
                accessory
            }
            .frame(minHeight: 22)
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card(radius: Theme.cardRadius)
    }
}

extension Card where Accessory == EmptyView {
    init(title: String, icon: Icon, tint: Color = Theme.muted, @ViewBuilder content: () -> Content) {
        self.init(title: title, icon: icon, tint: tint, accessory: { EmptyView() }, content: content)
    }
}

private struct Badge: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.vibex(size: 11.5, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).fill(tint.opacity(0.14)))
    }
}

private struct Meter: View {
    let value: Double
    let tint: Color
    var marker: Double?

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2, style: .continuous).fill(Theme.raised)
                RoundedRectangle(cornerRadius: 2, style: .continuous).fill(tint).frame(width: max(4, geometry.size.width * min(1, max(0, value))))
                if let marker {
                    Rectangle().fill(Theme.text).frame(width: 2).offset(x: geometry.size.width * min(1, marker) - 1)
                }
            }
        }
        .frame(height: 6)
        .animation(.spring(response: 0.4, dampingFraction: 1), value: value)
    }
}

enum UsageFormat {
    /// "$9.34", "$588", "$1 980": dollars always (the locale's "US$" is noise here), no cents from $100.
    static func money(_ value: Double) -> String {
        "$" + value.formatted(.number.precision(.fractionLength(value >= 100 ? 0 : 2)))
    }

    static func tokens(_ value: Int) -> String {
        value.formatted(.number.notation(.compactName).precision(.significantDigits(2)))
    }

    /// "1h 3m", "19d 2h", "42m".
    static func countdown(to date: Date, from now: Date = Date()) -> String {
        let minutes = max(0, Int(date.timeIntervalSince(now) / 60))
        if minutes >= 24 * 60 { return "\(minutes / 1440)d \(minutes % 1440 / 60)h" }
        if minutes >= 60 { return "\(minutes / 60)h \(minutes % 60)m" }
        return "\(minutes)m"
    }

    static func window(_ minutes: Int) -> String {
        if minutes >= 1440 { return "\(minutes / 1440)d" }
        if minutes >= 60 { return "\(minutes / 60)h" }
        return "\(minutes)m"
    }
}

private struct ResetLabel: View {
    let title: String
    let resetsAt: Date?

    var body: some View {
        HStack(spacing: 5) {
            Text(title).font(.vibex(size: 13, weight: .semibold))
            if let resetsAt {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Label(UsageFormat.countdown(to: resetsAt, from: context.date), systemImage: "arrow.clockwise")
                        .labelStyle(.titleAndIcon)
                        .font(.vibex(size: 12))
                        .foregroundStyle(Theme.muted)
                        .help("Resets \(resetsAt.formatted(date: .omitted, time: .shortened))")
                }
            }
        }
    }
}

// MARK: - Cards

private struct ClaudeCard: View {
    let summary: AgentUsageSummary
    let plan: ClaudePlan?
    @Bindable var store: AgentUsageStore

    var body: some View {
        Card(title: "Claude", icon: .sparkles, tint: AgentColors.claude) {
            HStack(spacing: 6) {
                if let plan { Badge(text: plan.name, tint: AgentColors.claude) }
                if !summary.active.isEmpty {
                    Circle().fill(AgentColors.claude).frame(width: 8, height: 8).help("Claude Code is running")
                }
            }
        } content: {
            if let block = summary.currentBlock {
                let limit = store.budget.limit(for: summary)
                let share = limit.map { block.cost / $0 } ?? 0
                HStack(alignment: .firstTextBaseline) {
                    ResetLabel(title: String(localized: "Session"), resetsAt: block.resetsAt)
                    Spacer()
                    Text(UsageFormat.money(block.cost)).font(.vibex(size: 15, weight: .semibold)).monospacedDigit()
                }
                Meter(value: share, tint: share >= 1 ? Theme.red : (share >= 0.8 ? Theme.orange : AgentColors.claude.opacity(0.75)))
                LimitMenu(store: store, summary: summary, limit: limit, share: share)
            } else {
                Text("No session running")
                    .font(.vibex(size: 13, weight: .semibold))
                Text("A 5-hour window starts with your next message.")
                    .font(.vibex(size: 11.5))
                    .foregroundStyle(Theme.muted)
                LimitMenu(store: store, summary: summary, limit: store.budget.limit(for: summary), share: 0)
            }
        }
    }
}

/// "62% of your $160 limit ⌄": what the bar measures against, and the menu that changes it.
private struct LimitMenu: View {
    @Bindable var store: AgentUsageStore
    let summary: AgentUsageSummary
    let limit: Double?
    let share: Double
    @State private var isEditing = false
    @State private var draft = ""

    var body: some View {
        Menu {
            Section("Session limit") {
                Toggle(automaticTitle, isOn: Binding(get: { store.budget.custom == nil }, set: { if $0 { store.budget.custom = nil } }))
                ForEach(SessionBudget.presets, id: \.self) { amount in
                    Toggle(UsageFormat.money(amount), isOn: Binding(get: { store.budget.custom == amount }, set: { if $0 { store.budget.custom = amount } }))
                }
                Button("Custom…") {
                    draft = store.budget.custom.map { String(Int($0)) } ?? ""
                    isEditing = true
                }
            }
            Divider()
            Toggle("Alert at 80% and 100%", isOn: $store.budgetAlerts)
        } label: {
            HStack(spacing: 4) {
                Text(caption)
                IconView(.chevronDown, size: 11)
            }
            .font(.vibex(size: 11.5))
            .foregroundStyle(share >= 0.8 ? Theme.orange : Theme.muted)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("What the session bar measures against. Claude doesn't publish its limits in dollars.")
        .popover(isPresented: $isEditing, arrowEdge: .bottom) {
            HStack(spacing: 8) {
                Text("$").foregroundStyle(Theme.muted)
                TextField("Limit", text: $draft)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                    .onSubmit(applyDraft)
                Button("Set", action: applyDraft).keyboardShortcut(.defaultAction)
            }
            .font(.vibex(size: 13))
            .padding(14)
        }
    }

    private var automaticTitle: String {
        summary.largestPastBlockCost > 0 ? String(localized: "Automatic: largest session (\(UsageFormat.money(summary.largestPastBlockCost)))") : String(localized: "Automatic: largest session")
    }

    private var caption: String {
        guard let limit else { return String(localized: "Set a session limit") }
        let name = store.budget.custom == nil ? String(localized: "your largest session") : String(localized: "your limit")
        return summary.currentBlock == nil ? String(localized: "Limit: \(UsageFormat.money(limit))") : String(localized: "\(Int((share * 100).rounded()))% of \(name), \(UsageFormat.money(limit))")
    }

    /// Accepts "160", "$160" or "160.50"; anything else leaves the limit as it was.
    private func applyDraft() {
        let digits = draft.filter { $0.isNumber || $0 == "." || $0 == "," }.replacingOccurrences(of: ",", with: ".")
        if let value = Double(digits), value > 0 { store.budget.custom = value }
        isEditing = false
    }
}

private struct CodexCard: View {
    let limits: CodexLimits?
    let installed: Bool

    var body: some View {
        Card(title: "Codex", icon: .codeBrowser, tint: AgentColors.codex) {
            if let plan = limits?.plan { Badge(text: plan, tint: AgentColors.codex) }
        } content: {
            if let limits, let window = limits.primary {
                // Codex only reports usage when it runs; once the window has reset with nothing newer, it's 0%.
                let hasReset = window.resetsAt.map { $0 < Date() } ?? false
                let used = hasReset ? 0 : window.usedPercent
                HStack(alignment: .firstTextBaseline) {
                    ResetLabel(title: UsageFormat.window(window.minutes), resetsAt: hasReset ? nil : window.resetsAt)
                    Spacer()
                    Text("\(Int(used.rounded()))%").font(.vibex(size: 15, weight: .semibold)).monospacedDigit()
                }
                Meter(value: used / 100, tint: AgentColors.codex)
                Text(hasReset
                    ? String(localized: "Reset \(window.resetsAt!.formatted(.dateTime.month(.abbreviated).day())); not used since")
                    : String(localized: "Updated \(limits.updated.formatted(.relative(presentation: .named)))"))
                    .font(.vibex(size: 11.5))
                    .foregroundStyle(Theme.muted)
            } else {
                Text(installed ? "No usage reported yet" : "Needs the Codex app or CLI")
                    .font(.vibex(size: 12.5))
                    .foregroundStyle(Theme.muted)
                if !installed {
                    Link("Get Codex", destination: URL(string: "https://openai.com/codex")!)
                        .font(.vibex(size: 12, weight: .medium))
                }
            }
        }
    }
}

private struct SpendingCard: View {
    let summary: AgentUsageSummary
    let plan: ClaudePlan?
    @Binding var periodDays: Int

    var body: some View {
        Card(title: String(localized: "Spending"), icon: .dollar) {
            Menu {
                Picker("Period", selection: $periodDays) {
                    Text("7 days").tag(7)
                    Text("30 days").tag(30)
                    Text("90 days").tag(90)
                }
                .pickerStyle(.inline)
            } label: {
                Text("\(periodDays) days").font(.vibex(size: 12.5))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .foregroundStyle(Theme.muted)
        } content: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(UsageFormat.money(summary.periodCost))
                    .font(.vibex(size: 30, weight: .semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .layoutPriority(1)
                    .contentTransition(.numericText())
                Text("API value").font(.vibex(size: 12)).foregroundStyle(Theme.muted)
                Spacer(minLength: 4)
                if let multiple {
                    Badge(text: "\(multiple)×", tint: AgentColors.claude)
                        .help(String(localized: "What these tokens would cost at API prices, against \(plan?.name ?? String(localized: "your plan"))'s price for \(periodDays) days"))
                }
            }
            Text("\(UsageFormat.tokens(summary.periodTokens)) tokens · \(Int((summary.cacheShare * 100).rounded()))% from cache")
                .font(.vibex(size: 12))
                .foregroundStyle(Theme.muted)
        }
    }

    private var multiple: Int? {
        guard let plan, plan.price > 0 else { return nil }
        let value = summary.periodCost / (plan.price * Double(periodDays) / 30)
        return value >= 1.5 ? Int(value.rounded()) : nil
    }
}

private struct NowCard: View {
    let sessions: [AgentUsageSummary.Session]

    var body: some View {
        Card(title: String(localized: "Now"), icon: .activity, tint: AgentColors.claude) {
            if !sessions.isEmpty {
                Circle().fill(AgentColors.claude).frame(width: 8, height: 8)
            }
        } content: {
            if sessions.isEmpty {
                Text("Nothing running")
                    .font(.vibex(size: 12.5))
                    .foregroundStyle(Theme.muted)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(sessions.prefix(3)) { session in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                IconView(.sparkles, size: 12.5).foregroundStyle(AgentColors.claude)
                                Text(session.project).font(.vibex(size: 13.5, weight: .semibold)).lineLimit(1)
                                Spacer()
                                TimelineView(.periodic(from: .now, by: 1)) { context in
                                    Text(Self.elapsed(from: session.started, to: context.date))
                                        .font(.vibex(size: 13.5, weight: .medium))
                                        .monospacedDigit()
                                        .foregroundStyle(AgentColors.claude)
                                }
                            }
                            Text("\(session.model) · \(UsageFormat.tokens(session.output)) written · \(UsageFormat.money(session.cost))")
                                .font(.vibex(size: 12))
                                .foregroundStyle(Theme.muted)
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
    }

    static func elapsed(from start: Date, to now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(start)))
        let hours = seconds / 3600, minutes = seconds % 3600 / 60, rest = seconds % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
    }
}

private struct TrendCard: View {
    let days: [AgentUsageSummary.Day]
    let total: Double
    @State private var hovered: Date?

    var body: some View {
        Card(title: String(localized: "Trend"), icon: .barChart) {
            Text(caption)
                .font(.vibex(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.muted)
                .monospacedDigit()
                .contentTransition(.numericText())
        } content: {
            let peak = max(days.map(\.cost).max() ?? 0, 0.01)
            HStack(alignment: .bottom, spacing: days.count > 45 ? 2 : 4) {
                ForEach(days) { day in
                    let isToday = day.id == days.last?.id
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(fill(day, isToday: isToday))
                        .frame(height: max(3, 104 * day.cost / peak))
                        .frame(maxWidth: .infinity, maxHeight: 104, alignment: .bottom)
                        .contentShape(Rectangle())
                        .onHover { inside in hovered = inside ? day.id : (hovered == day.id ? nil : hovered) }
                }
            }
            .frame(height: 104)
            .animation(.spring(response: 0.4, dampingFraction: 1), value: days)
            HStack {
                Text(label(days.first))
                Spacer()
                Text(label(days.count > 2 ? days[days.count / 2] : nil))
                Spacer()
                Text(label(days.last))
            }
            .font(.vibex(size: 11, weight: .medium))
            .foregroundStyle(Theme.faint)
        }
    }

    private func fill(_ day: AgentUsageSummary.Day, isToday: Bool) -> Color {
        if day.cost == 0 { return Theme.raised }
        if day.id == hovered || isToday { return AgentColors.claude }
        return AgentColors.claude.opacity(0.55)
    }

    private var caption: String {
        if let hovered, let day = days.first(where: { $0.id == hovered }) {
            return String(localized: "\(day.date.formatted(.dateTime.month(.abbreviated).day())) · \(UsageFormat.money(day.cost)) · \(UsageFormat.tokens(day.tokens)) tokens")
        }
        return String(localized: "\(days.count) days · \(UsageFormat.money(total))")
    }

    private func label(_ day: AgentUsageSummary.Day?) -> String {
        day?.date.formatted(.dateTime.month(.abbreviated).day()) ?? ""
    }
}

private struct SharesCard: View {
    let title: String
    let icon: Icon
    let shares: [AgentUsageSummary.Share]
    let tint: Color

    var body: some View {
        Card(title: title, icon: icon) {
            if shares.isEmpty {
                Text("No usage in this period").font(.vibex(size: 12.5)).foregroundStyle(Theme.muted)
            } else {
                let top = shares.first?.cost ?? 1
                VStack(spacing: 9) {
                    ForEach(shares.prefix(3)) { share in
                        HStack(spacing: 10) {
                            Text(share.name)
                                .font(.vibex(size: 13.5, weight: .medium))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Capsule()
                                .fill(tint)
                                .frame(width: max(6, 64 * share.cost / top), height: 6)
                                .frame(width: 64, alignment: .leading)
                            Text(UsageFormat.money(share.cost))
                                .font(.vibex(size: 13, weight: .medium))
                                .foregroundStyle(Theme.muted)
                                .monospacedDigit()
                                .lineLimit(1)
                                .fixedSize()
                                .frame(minWidth: 44, alignment: .trailing)
                        }
                    }
                }
            }
        }
    }
}

private struct ActivityCard: View {
    let summary: AgentUsageSummary

    var body: some View {
        Card(title: String(localized: "Activity"), icon: .grid) {
            if summary.streak > 0 {
                Label("\(summary.streak)", systemImage: "flame.fill")
                    .font(.vibex(size: 12.5, weight: .semibold))
                    .foregroundStyle(Theme.orange)
                    .help("\(summary.streak)-day streak")
            }
        } content: {
            HStack(alignment: .top, spacing: 22) {
                heatmap
                VStack(alignment: .leading, spacing: 4) {
                    Text(UsageFormat.money(summary.activityCost))
                        .font(.vibex(size: 22, weight: .semibold))
                        .monospacedDigit()
                    Text("13 weeks").font(.vibex(size: 12)).foregroundStyle(Theme.muted)
                    Spacer().frame(height: 10)
                    stat(String(localized: "Active days"), "\(summary.activeDays)")
                    if let busiest = summary.busiestDay {
                        stat(String(localized: "Busiest day"), "\(busiest.date.formatted(.dateTime.month(.abbreviated).day())) · \(UsageFormat.money(busiest.cost))")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var heatmap: some View {
        let weeks = stride(from: 0, to: summary.activity.count, by: 7).map { Array(summary.activity[$0..<min($0 + 7, summary.activity.count)]) }
        let levels = Self.thresholds(summary.activity.map(\.cost).filter { $0 > 0 })
        return HStack(alignment: .top, spacing: 3) {
            ForEach(weeks.indices, id: \.self) { column in
                VStack(spacing: 3) {
                    ForEach(weeks[column]) { day in
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(day.cost == 0 ? Theme.raised : AgentColors.claude.opacity(Self.opacity(day.cost, levels)))
                            .frame(width: 12, height: 12)
                            .help("\(day.date.formatted(date: .abbreviated, time: .omitted)): \(UsageFormat.money(day.cost))")
                    }
                }
            }
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(Theme.muted)
            Spacer()
            Text(value).monospacedDigit()
        }
        .font(.vibex(size: 12.5, weight: .medium))
    }

    /// Quartiles of the active days, so one huge day doesn't wash out the rest.
    static func thresholds(_ costs: [Double]) -> [Double] {
        let sorted = costs.sorted()
        guard !sorted.isEmpty else { return [] }
        return [0.25, 0.5, 0.75].map { sorted[min(sorted.count - 1, Int(Double(sorted.count) * $0))] }
    }

    static func opacity(_ cost: Double, _ levels: [Double]) -> Double {
        guard cost > 0 else { return 0.08 }
        let level = levels.filter { cost >= $0 }.count
        return [0.25, 0.45, 0.68, 0.92][min(level, 3)]
    }
}
