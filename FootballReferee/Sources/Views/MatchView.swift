import SwiftUI

/// 比赛主界面:计时 + 比分 + 事件录入
struct MatchView: View {
    @EnvironmentObject var state: MatchState

    @State private var sheet: EventSheet? = nil
    @State private var confirmReset = false
    @State private var showShootout = false

    enum EventSheet: Identifiable {
        case goal
        case card(EventKind)
        case substitution
        var id: String {
            switch self {
            case .goal: return "goal"
            case .card(let k): return "card-\(k.rawValue)"
            case .substitution: return "substitution"
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: UIDesign.sectionSpacing) {
                phaseBanner
                scoreBoard
                clockCard
                actionButtons
                eventsPreview
            }
            .padding(.horizontal, UIDesign.pagePadding)
            .padding(.vertical, 8)
        }
        .sheet(item: $sheet) { s in
            EventInputSheet(kind: kind(of: s))
                .environmentObject(state)
        }
        .sheet(isPresented: $showShootout) {
            ShootoutView()
                .environmentObject(state)
        }
        .alert("确定重置整场比赛?", isPresented: $confirmReset) {
            Button("重置", role: .destructive) { state.reset() }
            Button("取消", role: .cancel) {}
        }
    }

    private func kind(of s: EventSheet) -> EventKind {
        switch s {
        case .goal: return .goal
        case .card(let k): return k
        case .substitution: return .substitution
        }
    }

    // MARK: 阶段横幅

    private var phaseBanner: some View {
        Group {
            if state.phase != .regulation {
                GlassCard(padding: 10) {
                    HStack {
                        Image(systemName: state.phase == .extraTime
                              ? "clock.arrow.circlepath" : "target")
                        Text(state.phase.title)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                        Spacer()
                        Button("退出") {
                            if state.phase == .extraTime {
                                state.endExtraOrShootout()
                            } else {
                                showShootout = false
                                state.endExtraOrShootout()
                            }
                        }
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                    }
                    .foregroundStyle(.yellow)
                }
            }
        }
    }

    // MARK: 比分板

    private var scoreBoard: some View {
        GlassCard {
            HStack {
                VStack(spacing: 4) {
                    Text(state.homeName)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text("\(state.homeScore)")
                        .font(.system(size: UIDesign.scoreSize, weight: .bold, design: .rounded))
                        .foregroundStyle(.green)
                }
                .frame(maxWidth: .infinity)
                Text(":")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.tertiary)
                VStack(spacing: 4) {
                    Text(state.awayName)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text("\(state.awayScore)")
                        .font(.system(size: UIDesign.scoreSize, weight: .bold, design: .rounded))
                        .foregroundStyle(.orange)
                }
                .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: 时钟

    private var clockCard: some View {
        GlassCard {
            VStack(spacing: 6) {
                Text(state.clockString)
                    .font(.system(size: UIDesign.clockSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(state.isRunning ? .white : .secondary)

                HStack(spacing: 8) {
                    Circle()
                        .fill(state.isRunning ? .green : .gray)
                        .frame(width: 9, height: 9)
                    Text(state.period.title)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                Text("点击时钟 \(state.isRunning ? "暂停" : "继续")")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
        }
        .onTapGesture { state.toggleRunning() }
    }

    // MARK: 操作按钮

    private var actionButtons: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                PillButton(title: "进球", systemImage: "figure.soccer", tint: .green) {
                    sheet = .goal
                }
                PillButton(title: "黄牌", systemImage: "rectangle.portrait.fill", tint: .yellow) {
                    sheet = .card(.yellowCard)
                }
            }
            HStack(spacing: 10) {
                PillButton(title: "红牌", systemImage: "rectangle.portrait.fill", tint: .red) {
                    sheet = .card(.redCard)
                }
                PillButton(title: "换人", systemImage: "arrow.left.arrow.right", tint: .blue) {
                    sheet = .substitution
                }
            }
            HStack(spacing: 10) {
                PillButton(
                    title: state.isRunning ? "暂停" : "继续",
                    systemImage: state.isRunning ? "pause.fill" : "play.fill",
                    tint: .blue, filled: false
                ) {
                    state.toggleRunning()
                }
                PillButton(title: "下一阶段", systemImage: "forward.fill", tint: .purple, filled: false) {
                    state.advancePeriod()
                }
            }

            // 加时赛 / 点球大战:由裁判自主选择
            if state.phase == .regulation {
                HStack(spacing: 10) {
                    PillButton(title: "加时赛", systemImage: "clock.arrow.circlepath",
                               tint: .orange, filled: false) {
                        state.beginExtraTime()
                    }
                    PillButton(title: "点球大战", systemImage: "target",
                               tint: .teal, filled: false) {
                        state.beginShootout()
                        showShootout = true
                    }
                }
            }

            HStack(spacing: 10) {
                PillButton(title: "点球记录", systemImage: "target",
                           tint: .teal, filled: false) {
                    showShootout = true
                }
                PillButton(title: "撤销", systemImage: "arrow.uturn.backward", tint: .gray, filled: false) {
                    state.undoLast()
                }
            }
            PillButton(title: "重置比赛", systemImage: "arrow.counterclockwise", tint: .red, filled: false) {
                confirmReset = true
            }
        }
    }

    // MARK: 事件预览

    private var eventsPreview: some View {
        Group {
            if state.events.isEmpty {
                GlassCard {
                    Text("暂无事件")
                        .font(.system(size: 14))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
            } else {
                NavigationLink {
                    EventsView()
                } label: {
                    GlassCard(padding: 14) {
                        HStack {
                            Image(systemName: "list.bullet")
                            Text("事件统计(\(state.events.count))")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}