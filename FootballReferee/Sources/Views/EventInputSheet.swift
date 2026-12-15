import SwiftUI

/// 事件录入:选队伍 + 球员号码,时间自动取当前比赛时钟
struct EventInputSheet: View {
    @EnvironmentObject var state: MatchState
    @Environment(\.dismiss) private var dismiss

    let kind: EventKind

    @State private var team: TeamSide = .home
    @State private var numberText = ""
    @FocusState private var numberFocused: Bool

    private var number: Int? { Int(numberText) }

    private var tint: Color {
        switch kind {
        case .goal:       return .green
        case .yellowCard: return .yellow
        case .redCard:    return .red
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    GlassCard {
                        VStack(spacing: 4) {
                            Text(kind == .goal ? "进球" : (kind == .yellowCard ? "黄牌" : "红牌"))
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(tint)
                            Text("比赛时间 \(Int(state.matchTime) / 60)'")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }

                    // 队伍选择
                    GlassCard(padding: 10) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("队伍").font(.caption2).foregroundStyle(.secondary)
                            Picker("队伍", selection: $team) {
                                ForEach(TeamSide.allCases) { side in
                                    Text(state.name(of: side)).tag(side)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                    }

                    // 号码输入
                    GlassCard(padding: 10) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("球员号码(可选)").font(.caption2).foregroundStyle(.secondary)
                            TextField("号码", text: $numberText)
                                .keyboardType(.numberPad)
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .focused($numberFocused)
                                .multilineTextAlignment(.center)
                        }
                    }

                    PillButton(title: "记录", systemImage: "checkmark", tint: tint) {
                        state.record(kind, team: team, number: number)
                        dismiss()
                    }
                }
                .padding(.horizontal, 4)
            }
            .navigationTitle("记录事件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}