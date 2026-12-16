import SwiftUI

/// 单场归档比赛的回顾:结束时间 + 总结内容(与赛后总结同一套卡片)
struct MatchReviewView: View {
    let match: SavedMatch

    var body: some View {
        ScrollView {
            VStack(spacing: UIDesign.sectionSpacing) {
                GlassCard(padding: 10) {
                    HStack {
                        Image(systemName: "calendar")
                        Text(Self.dateFormatter.string(from: match.endedAt))
                            .font(.system(size: 13, design: .rounded))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(match.phase.title)
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                    }
                }
                SummaryContent(summary: match)
            }
            .padding(.horizontal, UIDesign.pagePadding)
            .padding(.vertical, 8)
        }
        .navigationTitle("赛事回顾")
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy年M月d日 HH:mm"
        return f
    }()
}