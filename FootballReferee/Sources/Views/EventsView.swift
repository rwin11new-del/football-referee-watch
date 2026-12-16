import SwiftUI

/// 事件统计列表:按时间倒序展示进球/红黄牌/换人。
/// 左滑可取消误判的事件 —— 取消前弹窗确认,进球取消会同步扣分。
struct EventsView: View {
    @EnvironmentObject var state: MatchState
    /// 等裁判确认要取消的事件
    @State private var pendingCancel: MatchEvent?

    var body: some View {
        List {
            ForEach(state.events) { event in
                EventRow(event: event)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            pendingCancel = event
                        } label: {
                            Label("取消", systemImage: "xmark.circle")
                        }
                    }
            }
        }
        .navigationTitle("事件统计")
        .alert("取消这条记录?", isPresented: Binding(
            get: { pendingCancel != nil },
            set: { if !$0 { pendingCancel = nil } }
        )) {
            Button("取消事件", role: .destructive) {
                if let event = pendingCancel { state.cancelEvent(event) }
                pendingCancel = nil
            }
            Button("保留", role: .cancel) { pendingCancel = nil }
        } message: {
            Text(pendingCancel.map { "撤销\($0.title)记录;若是进球,比分同步扣回。" }
                ?? "撤销这条记录")
        }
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