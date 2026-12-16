import SwiftUI

/// 事件录入:选队伍 + 球员号码,时间自动取当前比赛时钟
struct EventInputSheet: View {
    @EnvironmentObject var state: MatchState
    @Environment(\.dismiss) private var dismiss

    let kind: EventKind

    @State private var team: TeamSide = .home
    @State private var numberText = ""
    /// 换人时的上场号码
    @State private var subNumberText = ""

    private var number: Int? { Int(numberText) }
    private var subNumber: Int? { Int(subNumberText) }

    private var isSubstitution: Bool { kind == .substitution }

    private var tint: Color {
        switch kind {
        case .goal:         return .green
        case .yellowCard:   return .yellow
        case .redCard:      return .red
        case .substitution: return .blue
        }
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: UIDesign.sectionSpacing) {
                    GlassCard {
                        VStack(spacing: 6) {
                            Text(kind.title)
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(tint)
                            Text("\(state.phase.title) · 比赛时间 \(Int(state.matchTime) / 60)'")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }

                    // 队伍选择
                    GlassCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("队伍").font(.system(size: 13)).foregroundStyle(.secondary)
                            Picker("队伍", selection: $team) {
                                ForEach(TeamSide.allCases) { side in
                                    Text(state.name(of: side)).tag(side)
                                }
                            }
                        }
                    }

                    // 号码输入
                    GlassCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(isSubstitution ? "下场球员号码" : "球员号码(可选)")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                            TextField("号码", text: $numberText)
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                                .multilineTextAlignment(.center)

                            if isSubstitution {
                                Divider()
                                Text("上场球员号码")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                                TextField("号码", text: $subNumberText)
                                    .font(.system(size: 26, weight: .bold, design: .rounded))
                                    .multilineTextAlignment(.center)
                            }
                        }
                    }

                    PillButton(title: "取消", tint: .gray, filled: false) {
                        dismiss()
                    }
                    PillButton(title: "记录", systemImage: "checkmark", tint: tint) {
                        state.record(kind,
                                     team: team,
                                     number: number,
                                     substituteNumber: isSubstitution ? subNumber : nil)
                        dismiss()
                    }
                }
                .padding(.horizontal, UIDesign.pagePadding)
                .padding(.vertical, 8)
            }
            .navigationTitle(kind.title)
        }
    }
}