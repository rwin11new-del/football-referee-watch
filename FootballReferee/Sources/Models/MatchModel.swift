import Foundation

// MARK: - 队伍

enum TeamSide: String, Codable, CaseIterable, Identifiable {
    case home = "主队"
    case away = "客队"
    var id: String { rawValue }
}

// MARK: - 比赛阶段

enum MatchPeriod: Int, Codable {
    case firstHalf   // 上半场
    case halftime    // 中场休息
    case secondHalf  // 下半场
    case fullTime    // 全场结束

    var title: String {
        switch self {
        case .firstHalf:  return "上半场"
        case .halftime:   return "中场"
        case .secondHalf: return "下半场"
        case .fullTime:   return "全场结束"
        }
    }
}

// MARK: - 事件类型

enum EventKind: String, Codable {
    case goal       // 进球
    case yellowCard // 黄牌
    case redCard    // 红牌
}

// MARK: - 单条比赛事件

struct MatchEvent: Identifiable, Codable, Equatable {
    let id: UUID
    let kind: EventKind
    let team: TeamSide
    let playerNumber: Int?
    /// 事件发生时的比赛时间(秒,从开球算起,跨半场累加)
    let matchTime: TimeInterval

    init(id: UUID = UUID(), kind: EventKind, team: TeamSide, playerNumber: Int?, matchTime: TimeInterval) {
        self.id = id
        self.kind = kind
        self.team = team
        self.playerNumber = playerNumber
        self.matchTime = matchTime
    }

    /// 形如 37' / 45+2' 的分钟展示
    var minuteLabel: String {
        let m = Int(matchTime) / 60
        let s = Int(matchTime) % 60
        if m >= 45 && s > 0 { return "\(m)+\(s)" }
        return "\(m)"
    }

    var title: String {
        switch kind {
        case .goal:       return "进球"
        case .yellowCard: return "黄牌"
        case .redCard:    return "红牌"
        }
    }
}