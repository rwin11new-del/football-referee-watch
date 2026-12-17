import SwiftUI

/// 入口:赛前设置(队名、半场时长),然后开球
struct ContentView: View {
    @EnvironmentObject var state: MatchState
    @State private var homeName = ""
    @State private var awayName = ""
    @State private var minutes = 45

    var body: some View {
        NavigationView {
            if state.isStarted {
                MatchView()
            } else {
                setupScreen
            }
        }
    }

    private var setupScreen: some View {
        ScrollView {
            VStack(spacing: UIDesign.sectionSpacing) {
                Text("⚽ 足球裁判")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .padding(.top, 8)

                GlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("主队")
                            .font(.system(size: 13)).foregroundStyle(.secondary)
                        TextField("主队名称", text: $homeName)
                            .font(.system(size: 18, design: .rounded))
                        kitRow(title: "球服颜色", selection: $state.homeKit)
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("客队")
                            .font(.system(size: 13)).foregroundStyle(.secondary)
                        TextField("客队名称", text: $awayName)
                            .font(.system(size: 18, design: .rounded))
                        kitRow(title: "球服颜色", selection: $state.awayKit)
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("半场时长(分钟)")
                            .font(.system(size: 13)).foregroundStyle(.secondary)
                        Picker("时长", selection: $minutes) {
                            ForEach([15, 20, 30, 45], id: \.self) { m in
                                Text("\(m) 分钟").tag(m)
                            }
                        }
                        .pickerStyle(.wheel)
                        .frame(height: 110)
                    }
                }

                GlassCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("加时赛 / 点球大战")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                        Text("开球后由裁判在场上自行决定是否进入,不必赛前确定。")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                }

                GlassCard(padding: 14) {
                    Toggle(isOn: $state.hapticsEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("半场到点震动")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                            Text("踢满规定时间时震动,再由你决定补时或结束。")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(.green)
                }

                // 赛事回顾:每场结束的比赛都归档在这里,可回看、可删除
                NavigationLink {
                    HistoryView()
                } label: {
                    GlassCard(padding: 14) {
                        HStack {
                            Image(systemName: "clock.arrow.circlepath")
                            Text("赛事回顾")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                            Spacer()
                            Text("\(state.history.count) 场")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
                .buttonStyle(.plain)

                if inProgress {
                    // 比赛中途返回主页:别用设置页的默认值覆盖已有数据
                    PillButton(title: "返回比赛", systemImage: "arrow.left", tint: .blue) {
                        withAnimation { state.isStarted = true }
                    }
                } else {
                    PillButton(title: "开球", systemImage: "play.fill", tint: .green) {
                        state.homeName = homeName.isEmpty ? "主队" : homeName
                        state.awayName = awayName.isEmpty ? "客队" : awayName
                        state.halfDuration = TimeInterval(minutes * 60)
                        state.persistKit()
                        // 定位/健康授权弹窗放在开球这个上下文里
                        state.beginTracking()
                        withAnimation { state.isStarted = true }
                    }
                }
            }
            .padding(.horizontal, UIDesign.pagePadding)
            .padding(.vertical, 8)
        }
        .onAppear {
            // 只在"比赛中途返回"时回填,免得 app 切回前台就把还没开球时
            // 已经输入的队伍名清掉
            guard inProgress else { return }
            homeName = state.homeName == "主队" ? "" : state.homeName
            awayName = state.awayName == "客队" ? "" : state.awayName
            minutes = max(1, Int(state.halfDuration / 60))
        }
    }

    /// 队伍卡里的球服颜色选择行
    private func kitRow(title: String, selection: Binding<[String]>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                Text("最多 \(KitPalette.maxPerTeam) 色")
                    .font(.system(size: 11)).foregroundStyle(.tertiary)
            }
            KitPicker(selection: selection)
        }
    }

    /// 是否已有比赛在进行(用于区分"开球"和"返回比赛")
    private var inProgress: Bool {
        state.period != .firstHalf
            || !state.events.isEmpty
            || state.homeScore != 0
            || state.awayScore != 0
    }
}