import SwiftUI

/// 点球大战记分:每队逐轮记录罚进/未进
struct ShootoutView: View {
    @EnvironmentObject var state: MatchState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: UIDesign.sectionSpacing) {
                    header
                    teamColumn(.home)
                    teamColumn(.away)
                    PillButton(title: "撤销最后一脚", systemImage: "arrow.uturn.backward",
                               tint: .gray, filled: false) {
                        state.undoLastKick()
                    }
                    PillButton(title: "关闭", tint: .blue) {
                        dismiss()
                    }
                }
                .padding(.horizontal, UIDesign.pagePadding)
                .padding(.vertical, 8)
            }
            .navigationTitle("点球大战")
        }
    }

    private var header: some View {
        GlassCard {
            HStack {
                Text("常规比分 \(state.homeScore) : \(state.awayScore)")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("点球 \(state.shootoutScore(.home)) : \(state.shootoutScore(.away))")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
    }

    private func teamColumn(_ team: TeamSide) -> some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(state.name(of: team))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                    Spacer()
                    Text("已罚 \(state.kicksTaken(team))")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }

                // 已罚的轮次
                kickDots(team)

                HStack(spacing: 10) {
                    PillButton(title: "进", tint: .green) {
                        state.recordKick(team, result: .scored)
                    }
                    PillButton(title: "失", tint: .red) {
                        state.recordKick(team, result: .missed)
                    }
                }
            }
        }
    }

    private func kickDots(_ team: TeamSide) -> some View {
        let list = state.kicks.filter { $0.team == team }
        return Group {
            if list.isEmpty {
                Text("尚未开罚")
                    .font(.system(size: 13))
                    .foregroundStyle(.tertiary)
            } else {
                HStack(spacing: 8) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { idx, kick in
                        VStack(spacing: 2) {
                            Image(systemName: kick.result == .scored
                                  ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(kick.result == .scored ? .green : .red)
                            Text("\(kick.round)")
                                .font(.system(size: 11))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        }
    }
}