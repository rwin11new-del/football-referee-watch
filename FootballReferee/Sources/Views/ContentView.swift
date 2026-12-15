import SwiftUI

/// 入口:赛前设置(队名、半场时长),然后开球
struct ContentView: View {
    @EnvironmentObject var state: MatchState
    @State private var homeName = ""
    @State private var awayName = ""
    @State private var minutes = 45
    @State private var started = false

    var body: some View {
        NavigationStack {
            if started {
                MatchView()
            } else {
                setupScreen
            }
        }
    }

    private var setupScreen: some View {
        ScrollView {
            VStack(spacing: 10) {
                Text("⚽ 足球裁判")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .padding(.top, 4)

                GlassCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("主队")
                            .font(.caption2).foregroundStyle(.secondary)
                        TextField("主队名称", text: $homeName)
                            .font(.system(.body, design: .rounded))
                            .textInputAutocapitalization(.never)
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("客队")
                            .font(.caption2).foregroundStyle(.secondary)
                        TextField("客队名称", text: $awayName)
                            .font(.system(.body, design: .rounded))
                            .textInputAutocapitalization(.never)
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("半场时长(分钟)")
                            .font(.caption2).foregroundStyle(.secondary)
                        Picker("时长", selection: $minutes) {
                            ForEach([15, 20, 30, 45], id: \.self) { m in
                                Text("\(m) 分钟").tag(m)
                            }
                        }
                        .pickerStyle(.wheel)
                        .frame(height: 70)
                    }
                }

                PillButton(title: "开球", systemImage: "play.fill", tint: .green) {
                    state.homeName = homeName.isEmpty ? "主队" : homeName
                    state.awayName = awayName.isEmpty ? "客队" : awayName
                    state.halfDuration = TimeInterval(minutes * 60)
                    withAnimation { started = true }
                }
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("赛前设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}