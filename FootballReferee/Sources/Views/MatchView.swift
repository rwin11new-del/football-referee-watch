import SwiftUI

/// 比赛主界面:计时 + 比分 + 事件录入
struct MatchView: View {
    @EnvironmentObject var state: MatchState

    @State private var sheet: EventSheet? = nil
    @State private var confirmReset = false
    @State private var confirmHome = false
    @State private var confirmEnd = false
    @State private var confirmRetreat = false
    @State private var showShootout = false
    @State private var showSummary = false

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
                if state.period == .fullTime {
                    fullTimeBanner
                }
                actionButtons
                eventsPreview
            }
            .padding(.horizontal, UIDesign.pagePadding)
            .padding(.vertical, 8)
        }
        .navigationTitle("足球裁判")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    confirmHome = true
                } label: {
                    Label("主页", systemImage: "house")
                }
            }
        }
        .sheet(item: $sheet) { s in
            EventInputSheet(kind: kind(of: s))
                .environmentObject(state)
        }
        .sheet(isPresented: $showShootout) {
            ShootoutView()
                .environmentObject(state)
        }
        .sheet(isPresented: $showSummary) {
            SummaryView(summary: state)
        }
        .alert("确定重置整场比赛?", isPresented: $confirmReset) {
            Button("重置", role: .destructive) { state.reset() }
            Button("取消", role: .cancel) {}
        }
        .alert("返回主页?", isPresented: $confirmHome) {
            Button("返回", role: .destructive) {
                // 只退出比赛界面,不清数据 —— 回来还在
                state.stop()
                state.isStarted = false
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("比分和事件会保留,返回主页不会重置比赛。")
        }
        // 规定时间到:震动提示后由裁判决定补时还是结束
        .alert("半场时间到", isPresented: $state.awaitingHalfTimeCall) {
            Button("+1 分钟") { state.grantStoppage(minutes: 1) }
            Button("+2 分钟") { state.grantStoppage(minutes: 2) }
            Button("+3 分钟") { state.grantStoppage(minutes: 3) }
            Button("结束半场") { state.endHalf() }
            Button("关掉提示", role: .cancel) { state.dismissHalfTimeCall() }
        } message: {
            Text("\(state.period.title)已踢满 \(state.clockString)。补时多久,还是就此结束?")
        }
        .alert("计时是否归零?", isPresented: $confirmRetreat) {
            Button("归零") { state.retreatPeriod(zeroClock: true) }
            Button("续表") { state.retreatPeriod(zeroClock: false) }
            Button("取消", role: .cancel) {}
        } message: {
            Text("归零:该段从 0 重新开始。续表:接着上次中断的时间继续。")
        }
        .alert("吹全场结束?", isPresented: $confirmEnd) {
            Button("结束比赛", role: .destructive) {
                // 归档进赛事回顾,然后清场回主页 —— 下一场直接开球
                state.endMatch()
                state.reset()
                state.isStarted = false
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("结束后返回主页,本场总结存入赛事回顾。")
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
                    KitStripes(colors: state.kitColors(of: .home), height: 8)
                    Text("\(state.homeScore)")
                        .font(.system(size: UIDesign.scoreSize, weight: .bold, design: .rounded))
                        .foregroundStyle(scoreTint(.home))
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
                    KitStripes(colors: state.kitColors(of: .away), height: 8)
                    Text("\(state.awayScore)")
                        .font(.system(size: UIDesign.scoreSize, weight: .bold, design: .rounded))
                        .foregroundStyle(scoreTint(.away))
                }
                .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// 比分用队色(参考 Halfline:队色是视觉身份)。
    /// 深色队色在深色背景上看不见,回退到语义色。
    private func scoreTint(_ team: TeamSide) -> Color {
        guard let hex = state.kitColors(of: team).first,
              KitPalette.isLight(hex) else {
            return team == .home ? .green : .orange
        }
        return KitPalette.color(hex)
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
                    // 裁判给的补时
                    if state.stoppageGranted > 0 {
                        Text("+\(Int(state.stoppageGranted / 60))")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(.orange)
                    }
                }
                // 跑动与心率:心率来自配对 Watch 的健康库,没有就不显示
                HStack(spacing: 14) {
                    if state.routeDistance > 0 {
                        Label(String(format: "%.2f km", state.routeDistance / 1000),
                              systemImage: "figure.run")
                    }
                    if let hr = state.currentHeartRate {
                        Label("\(Int(hr))", systemImage: "heart.fill")
                    }
                }
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)

                Text("点击时钟 \(state.isRunning ? "暂停" : "继续")")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
        }
        .onTapGesture { state.toggleRunning() }
    }

    // MARK: 全场结束横幅

    private var fullTimeBanner: some View {
        GlassCard {
            Button {
                showSummary = true
            } label: {
                bannerContent
            }
            .buttonStyle(PressableStyle())
        }
    }

    private var bannerContent: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "flag.checkered")
                Text("全场结束")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
            }
            Text("\(state.homeName) \(state.homeScore) : \(state.awayScore) \(state.awayName)")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            if !state.kicks.isEmpty {
                Text("点球 \(state.shootoutScore(.home)) : \(state.shootoutScore(.away))")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.teal)
            }
            HStack(spacing: 4) {
                Text("查看重要事件")
                    .font(.system(size: 12))
                Image(systemName: "chevron.right")
                    .font(.system(size: 11))
            }
            .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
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

            // 误触"下一阶段"后用来纠正;已到首段时禁用
            HStack(spacing: 10) {
                PillButton(title: "上一阶段", systemImage: "backwards.fill",
                           tint: .purple, filled: false) {
                    confirmRetreat = true
                }
                .disabled(!state.canRetreatPeriod)
                .opacity(state.canRetreatPeriod ? 1 : 0.4)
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
            // 结束后给一个明确的入口,不指望裁判去点横幅
            if state.period == .fullTime {
                PillButton(title: "重要事件", systemImage: "list.bullet.rectangle",
                           tint: .blue) {
                    showSummary = true
                }
            }

            PillButton(title: "重置比赛", systemImage: "arrow.counterclockwise", tint: .red, filled: false) {
                confirmReset = true
            }

            // 放在屏幕最下方:它是整场比赛的收尾动作,不该和录入按钮挤在一起
            PillButton(title: "结束比赛", systemImage: "flag.checkered",
                       tint: .red, filled: false) {
                confirmEnd = true
            }
            .disabled(state.period == .fullTime)
            .opacity(state.period == .fullTime ? 0.4 : 1)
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