import SwiftUI

/// 赛后总结:各阶段用时、进球、红黄牌、换人
struct SummaryView: View {
    @EnvironmentObject var state: MatchState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: UIDesign.sectionSpacing) {
                    scoreCard
                    periodCard
                    goalCard
                    cardCard
                    substitutionCard
                    PillButton(title: "关闭", tint: .blue) { dismiss() }
                }
                .padding(.horizontal, UIDesign.pagePadding)
                .padding(.vertical, 8)
            }
            .navigationTitle("比赛总结")
        }
    }

    // MARK: 比分

    private var scoreCard: some View {
        GlassCard {
            VStack(spacing: 4) {
                Text("全场结束")
                    .font(.system(size: 13)).foregroundStyle(.secondary)
                Text("\(state.homeName) \(state.homeScore) : \(state.awayScore) \(state.awayName)")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                if !state.kicks.isEmpty {
                    Text("点球 \(state.shootoutScore(.home)) : \(state.shootoutScore(.away))")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.teal)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: 各阶段用时

    private var periodCard: some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("阶段用时")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                if state.playedPeriods.isEmpty {
                    empty("无记录")
                } else {
                    ForEach(state.playedPeriods, id: \.rawValue) { p in
                        HStack {
                            Text(p.title)
                                .font(.system(size: 15, design: .rounded))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(state.halfTimeLabel(p))
                                .font(.system(size: 17, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: 进球

    private var goalCard: some View {
        let list = state.events(of: .goal)
        return sectionCard(title: "进球", count: list.count) {
            if list.isEmpty {
                empty("无进球")
            } else {
                ForEach(list) { event in
                    HStack(spacing: 8) {
                        Image(systemName: "figure.soccer")
                            .foregroundStyle(.green)
                        Text("\(state.name(of: event.team)) \(numberSuffix(event.playerNumber))")
                            .font(.system(size: 15, design: .rounded))
                        Spacer()
                        Text(event.minuteLabel)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                        periodTag(event.period)
                    }
                }
            }
        }
    }

    // MARK: 红黄牌

    private var cardCard: some View {
        let list = state.events(of: .yellowCard) + state.events(of: .redCard)
        return sectionCard(title: "红黄牌", count: list.count) {
            if list.isEmpty {
                empty("无牌")
            } else {
                ForEach(list) { event in
                    HStack(spacing: 8) {
                        Image(systemName: "rectangle.portrait.fill")
                            .foregroundStyle(event.kind == .yellowCard ? .yellow : .red)
                        Text("\(state.name(of: event.team)) \(numberSuffix(event.playerNumber))")
                            .font(.system(size: 15, design: .rounded))
                        Spacer()
                        Text(event.title)
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        Text(event.minuteLabel)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                        periodTag(event.period)
                    }
                }
            }
        }
    }

    // MARK: 换人

    private var substitutionCard: some View {
        let list = state.events(of: .substitution)
        return sectionCard(title: "换人", count: list.count) {
            if list.isEmpty {
                empty("无换人")
            } else {
                ForEach(list) { event in
                    HStack(spacing: 8) {
                        Text(state.name(of: event.team))
                            .font(.system(size: 15, design: .rounded))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(state.substitutionLabel(event))
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                        Text(event.minuteLabel)
                            .font(.system(size: 13))
                            .foregroundStyle(.tertiary)
                        periodTag(event.period)
                    }
                }
            }
        }
    }

    // MARK: 小组件

    private func sectionCard<Content: View>(title: String,
                                            count: Int,
                                            @ViewBuilder _ content: () -> Content) -> some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                    Spacer()
                    Text("\(count)")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func empty(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(.tertiary)
    }

    private func numberSuffix(_ n: Int?) -> String {
        n.map { "#\($0)" } ?? ""
    }

    /// 非首段的段名标记 —— 分段计时后单看分钟会有歧义
    private func periodTag(_ p: MatchPeriod) -> some View {
        Group {
            if p != .firstHalf {
                Text(p.title)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}