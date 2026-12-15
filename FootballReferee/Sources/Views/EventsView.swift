import SwiftUI

/// 事件统计列表:按时间倒序展示进球/红黄牌
struct EventsView: View {
    @EnvironmentObject var state: MatchState

    var body: some View {
        List {
            ForEach(state.events) { event in
                EventRow(event: event)
            }
        }
        .navigationTitle("事件统计")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct EventRow: View {
    @EnvironmentObject var state: MatchState
    let event: MatchEvent

    var body: some View {
        HStack(spacing: 8) {
            // 类型图标
            Image(systemName: symbolName)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(state.name(of: event.team))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                    if let n = event.playerNumber {
                        Text("#\(n)")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
                Text(event.minuteLabel)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .padding(.vertical, 2)
    }

    private var symbolName: String {
        switch event.kind {
        case .goal:       return "figure.soccer"
        case .yellowCard: return "rectangle.portrait.fill"
        case .redCard:    return "rectangle.portrait.fill"
        }
    }

    private var tint: Color {
        switch event.kind {
        case .goal:       return .green
        case .yellowCard: return .yellow
        case .redCard:    return .red
        }
    }
}