import SwiftUI

/// 事件统计列表:按时间倒序展示进球/红黄牌/换人
struct EventsView: View {
    @EnvironmentObject var state: MatchState

    var body: some View {
        List {
            ForEach(state.events) { event in
                EventRow(event: event)
            }
        }
        .navigationTitle("事件统计")
    }
}

private struct EventRow: View {
    @EnvironmentObject var state: MatchState
    let event: MatchEvent

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: event.symbolName)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(event.title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                    Text(state.name(of: event.team))
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(event.minuteLabel)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                // 计时分段后,下半场的 12' 和上下半场各自的 12' 必须能区分
                if event.period != .firstHalf {
                    Text(event.period.title)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                if event.phase != .regulation {
                    Text(event.phase.title)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var detail: String {
        switch event.kind {
        case .substitution:
            return state.substitutionLabel(event)
        default:
            if let n = event.playerNumber { return "#\(n)" }
            return "—"
        }
    }

    private var tint: Color {
        switch event.kind {
        case .goal:         return .green
        case .yellowCard:   return .yellow
        case .redCard:      return .red
        case .substitution: return .blue
        }
    }
}