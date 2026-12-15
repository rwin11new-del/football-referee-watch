import SwiftUI

/// 比赛主界面:计时 + 比分 + 事件录入
struct MatchView: View {
    @EnvironmentObject var state: MatchState

    @State private var sheet: EventSheet? = nil
    @State private var confirmReset = false

    enum EventSheet: Identifiable {
        case goal
        case card(EventKind)
        var id: String {
            switch self {
            case .goal: return "goal"
            case .card(let k): return "card-\(k.rawValue)"
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                scoreBoard
                clockCard
                actionButtons
                eventsPreview
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle(state.period.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sheet) { s in
            EventInputSheet(kind: kind(of: s))
                .environmentObject(state)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { confirmReset = true } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
            }
        }
        .confirmationDialog("确定重置整场比赛?", isPresented: $confirmReset) {
            Button("重置", role: .destructive) { state.reset() }
            Button("取消", role: .cancel) {}
        }
    }

    private func kind(of s: EventSheet) -> EventKind {
        switch s {
        case .goal: return .goal
        case .card(let k): return k
        }
    }

    // MARK: 比分板

    private var scoreBoard: some View {
        GlassCard {
            HStack {
                VStack(spacing: 2) {
                    Text(state.homeName)
                        .font(.caption2).foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text("\(state.homeScore)")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(.green)
                        .contentTransition(.numericText())
                }
                Text(":")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.tertiary)
                VStack(spacing: 2) {
                    Text(state.awayName)
                        .font(.caption2).foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text("\(state.awayScore)")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(.orange)
                        .contentTransition(.numericText())
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: 时钟

    private var clockCard: some View {
        GlassCard {
            VStack(spacing: 4) {
                Text(state.clockString)
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(state.isRunning ? .white : .secondary)
                    .contentTransition(.numericText())

                HStack(spacing: 6) {
                    Circle()
                        .fill(state.isRunning ? .green : .gray)
                        .frame(width: 7, height: 7)
                    Text(state.period.title)
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .onTapGesture { state.toggleRunning() }
    }

    // MARK: 操作按钮

    private var actionButtons: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                PillButton(title: "进球", systemImage: "figure.soccer", tint: .green) {
                    sheet = .goal
                }
                PillButton(title: "黄牌", systemImage: "rectangle.portrait.fill", tint: .yellow) {
                    sheet = .card(.yellowCard)
                }
            }
            HStack(spacing: 8) {
                PillButton(title: "红牌", systemImage: "rectangle.portrait.fill", tint: .red) {
                    sheet = .card(.redCard)
                }
                PillButton(
                    title: state.isRunning ? "暂停" : "继续",
                    systemImage: state.isRunning ? "pause.fill" : "play.fill",
                    tint: .blue, filled: false
                ) {
                    state.toggleRunning()
                }
            }
            HStack(spacing: 8) {
                PillButton(title: "下一阶段", systemImage: "forward.fill", tint: .purple, filled: false) {
                    state.advancePeriod()
                }
                PillButton(title: "撤销", systemImage: "arrow.uturn.backward", tint: .gray, filled: false) {
                    state.undoLast()
                }
            }
        }
    }

    // MARK: 事件预览

    private var eventsPreview: some View {
        Group {
            if state.events.isEmpty {
                GlassCard {
                    Text("暂无事件")
                        .font(.caption).foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
            } else {
                NavigationLink {
                    EventsView()
                } label: {
                    GlassCard(padding: 10) {
                        HStack {
                            Image(systemName: "list.bullet")
                            Text("事件统计(\(state.events.count))")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2).foregroundStyle(.tertiary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}