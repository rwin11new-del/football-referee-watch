import SwiftUI

/// 赛事回顾:已归档的已结束比赛,最新在前;左滑可删除不想要的记录
struct HistoryView: View {
    @EnvironmentObject var state: MatchState
    /// 等裁判确认要删除的归档
    @State private var pendingDelete: SavedMatch?

    var body: some View {
        List {
            ForEach(state.history) { match in
                NavigationLink {
                    MatchReviewView(match: match)
                } label: {
                    row(match)
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        pendingDelete = match
                    } label: {
                        Label("删除", systemImage: "trash")
                    }
                }
            }
        }
        .navigationTitle("赛事回顾")
        .alert("删除这场记录?", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )) {
            Button("删除", role: .destructive) {
                if let match = pendingDelete { state.deleteHistoryMatch(id: match.id) }
                pendingDelete = nil
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("删除后无法恢复。")
        }
    }

    private func row(_ match: SavedMatch) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(match.homeName) \(match.homeScore) : \(match.awayScore) \(match.awayName)")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Text(Self.dateFormatter.string(from: match.endedAt))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            // 上下两行条纹对应主/客队色
            VStack(spacing: 3) {
                KitStripes(colors: match.kitColors(of: .home), height: 6)
                KitStripes(colors: match.kitColors(of: .away), height: 6)
            }
            if match.phase != .regulation {
                Text(match.phase.title)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()
}