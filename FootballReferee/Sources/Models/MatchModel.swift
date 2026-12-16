import Foundation

// MARK: - 队伍

enum TeamSide: String, Codable, CaseIterable, Identifiable {
    case home = "主队"
    case away = "客队"
    var id: String { rawValue }
}

// MARK: - 比赛大阶段(裁判自主选择是否进入加时/点球)

enum MatchPhase: String, Codable, CaseIterable, Identifiable {
    case regulation  // 常规时间
    case extraTime   // 加时赛
    case shootout    // 点球大战

    var id: String { rawValue }

    var title: String {
        switch self {
        case .regulation: return "常规"
        case .extraTime:  return "加时赛"
        case .shootout:   return "点球大战"
        }
    }
}

// MARK: - 比赛阶段(半场结构)

enum MatchPeriod: Int, Codable {
    case firstHalf       // 上半场
    case halftime        // 中场休息
    case secondHalf      // 下半场
    case extraFirstHalf  // 加时上半场
    case extraHalfTime   // 加时中场
    case extraSecondHalf // 加时下半场
    case fullTime        // 全场结束

    var title: String {
        switch self {
        case .firstHalf:       return "上半场"
        case .halftime:        return "中场"
        case .secondHalf:      return "下半场"
        case .extraFirstHalf:  return "加时上"
        case .extraHalfTime:   return "加时中场"
        case .extraSecondHalf: return "加时下"
        case .fullTime:        return "全场结束"
        }
    }

    /// 该阶段是否是一段正在计时的比赛时间(休息/结束不算)
    var isPlaying: Bool {
        switch self {
        case .firstHalf, .secondHalf, .extraFirstHalf, .extraSecondHalf:
            return true
        case .halftime, .extraHalfTime, .fullTime:
            return false
        }
    }
}

// MARK: - 事件类型

enum EventKind: String, Codable {
    case goal         // 进球
    case yellowCard   // 黄牌
    case redCard      // 红牌
    case substitution // 换人

    var title: String {
        switch self {
        case .goal:         return "进球"
        case .yellowCard:   return "黄牌"
        case .redCard:      return "红牌"
        case .substitution: return "换人"
        }
    }

    var symbolName: String {
        switch self {
        case .goal:         return "figure.soccer"
        case .yellowCard:   return "rectangle.portrait.fill"
        case .redCard:      return "rectangle.portrait.fill"
        case .substitution: return "arrow.left.arrow.right"
        }
    }
}

// MARK: - 单条比赛事件

struct MatchEvent: Identifiable, Codable, Equatable {
    let id: UUID
    let kind: EventKind
    let team: TeamSide
    /// 进球者/吃牌者号码;换人时为**下场**球员号码
    let playerNumber: Int?
    /// 仅换人使用:**上场**球员号码
    let substituteNumber: Int?
    /// 事件发生时的比赛时间(秒)。**分段独立**,与 MatchState.matchTime 同一口径
    let matchTime: TimeInterval
    /// 事件发生在哪一段。计时分段后单看分钟会有歧义(上下半场都可能有 12'),
    /// 必须带上段名才能读。
    let period: MatchPeriod
    /// 事件发生的阶段,用于区分常规与加时
    let phase: MatchPhase

    init(id: UUID = UUID(),
         kind: EventKind,
         team: TeamSide,
         playerNumber: Int?,
         substituteNumber: Int? = nil,
         matchTime: TimeInterval,
         period: MatchPeriod = .firstHalf,
         phase: MatchPhase = .regulation) {
        self.id = id
        self.kind = kind
        self.team = team
        self.playerNumber = playerNumber
        self.substituteNumber = substituteNumber
        self.matchTime = matchTime
        self.period = period
        self.phase = phase
    }

    /// 形如 37' / 45+2' 的分钟展示。
    /// 只有 m >= 45 时才把秒数显示成补时,否则开场几秒会变成 "0+5"。
    /// 加时段只有 15 分钟,够不到 45,所以补时按 15 判。
    var minuteLabel: String {
        let m = Int(matchTime) / 60
        let s = Int(matchTime) % 60
        let threshold = (period == .extraFirstHalf || period == .extraSecondHalf) ? 15 : 45
        if m >= threshold && s > 0 { return "\(m)+\(s)" }
        return "\(m)"
    }

    /// 转发到 EventKind,避免两处各写一份 switch 而走样
    var title: String { kind.title }
    var symbolName: String { kind.symbolName }
}

// MARK: - 点球(点球大战中的一脚)

struct PenaltyKick: Identifiable, Codable, Equatable {
    let id: UUID
    let team: TeamSide
    /// 第几轮(1 起)
    let round: Int
    /// 罚进 / 扑出 / 打飞
    let result: PenaltyResult

    init(id: UUID = UUID(), team: TeamSide, round: Int, result: PenaltyResult) {
        self.id = id
        self.team = team
        self.round = round
        self.result = result
    }
}

enum PenaltyResult: String, Codable, CaseIterable, Identifiable {
    case scored  // 罚进
    case missed  // 未进(扑出/打飞/偏出)

    var id: String { rawValue }
    var title: String { self == .scored ? "进" : "失" }
}