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

// MARK: - 地理位置点 / 心率样本

/// GPS 坐标点。存成自有的 Codable 结构而不是 CLLocationCoordinate2D ——
/// 后者不直接 Codable,归档与持久化都要绕一层。
struct GeoPoint: Codable, Equatable {
    let lat: Double
    let lon: Double
}

/// 一条心率读数。iPhone 单机没有心率传感器:数据来自配对的
/// Apple Watch 写进健康库的样本,没有 Watch 时界面就不显示心率。
struct HeartRateSample: Codable {
    let date: Date
    let bpm: Double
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
    /// 事件发生时的 GPS 位置(轨迹图上的标记)。没开定位则为 nil;
    /// 可选字段,v1 旧归档解码不受影响。
    let location: GeoPoint?

    init(id: UUID = UUID(),
         kind: EventKind,
         team: TeamSide,
         playerNumber: Int?,
         substituteNumber: Int? = nil,
         matchTime: TimeInterval,
         period: MatchPeriod = .firstHalf,
         phase: MatchPhase = .regulation,
         location: GeoPoint? = nil) {
        self.id = id
        self.kind = kind
        self.team = team
        self.playerNumber = playerNumber
        self.substituteNumber = substituteNumber
        self.matchTime = matchTime
        self.period = period
        self.phase = phase
        self.location = location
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

// MARK: - 赛后总结的数据源

/// 总结界面按这个协议渲染:MatchState(实时比赛)与 SavedMatch(已归档比赛)
/// 都满足它,同一套卡片两处复用。
protocol MatchSummary {
    var homeName: String { get }
    var awayName: String { get }
    var homeScore: Int { get }
    var awayScore: Int { get }
    var phase: MatchPhase { get }
    var kicks: [PenaltyKick] { get }
    var events: [MatchEvent] { get }
    /// 实际踢过、且有读数的计时段(按比赛顺序)
    var playedPeriods: [MatchPeriod] { get }
    func name(of team: TeamSide) -> String
    func shootoutScore(_ team: TeamSide) -> Int
    func substitutionLabel(_ event: MatchEvent) -> String
    func halfTimeLabel(_ period: MatchPeriod) -> String
    func events(of kind: EventKind) -> [MatchEvent]
    /// 该队球服颜色(hex),没选过为空
    func kitColors(of team: TeamSide) -> [String]
    /// 跑动距离(米)
    var routeDistance: Double { get }
    /// 跑动路线
    var route: [GeoPoint] { get }
    var avgHeartRate: Double? { get }
    var maxHeartRate: Double? { get }
}

extension MatchState: MatchSummary {}

// MARK: - 已归档的比赛(赛事回顾)

/// 全场结束时存档的快照。存的是当时的读数与时长 ——
/// halfDuration 等赛后不可再改,补时记法(45+1)要靠存档时的时长算。
struct SavedMatch: Identifiable, Codable, MatchSummary {
    let id: UUID
    let endedAt: Date
    let homeName: String
    let awayName: String
    let homeScore: Int
    let awayScore: Int
    let phase: MatchPhase
    let halfDuration: TimeInterval
    let extraHalfDuration: TimeInterval
    /// 各计时段被中断时的读数
    let elapsed: [MatchPeriod: TimeInterval]
    let events: [MatchEvent]
    let kicks: [PenaltyKick]
    /// 球服颜色。做成可选 —— v1 归档里没有这两个键,
    /// 可选才能让旧记录解码不失败。
    let homeKit: [String]?
    let awayKit: [String]?
    /// 跑动与心率。同样可选,兼容旧归档。
    let distance: Double?
    let routePoints: [GeoPoint]?
    let avgHeartRate: Double?
    let maxHeartRate: Double?

    var routeDistance: Double { distance ?? 0 }
    var route: [GeoPoint] { routePoints ?? [] }

    func name(of team: TeamSide) -> String { team == .home ? homeName : awayName }

    func kitColors(of team: TeamSide) -> [String] {
        team == .home ? (homeKit ?? []) : (awayKit ?? [])
    }

    func shootoutScore(_ team: TeamSide) -> Int {
        kicks.filter { $0.team == team && $0.result == .scored }.count
    }

    func substitutionLabel(_ event: MatchEvent) -> String {
        let out = event.playerNumber.map { "#\($0)" } ?? "?"
        let inn = event.substituteNumber.map { "#\($0)" } ?? "?"
        return "\(out) → \(inn)"
    }

    private static let playingPeriods: [MatchPeriod] =
        [.firstHalf, .secondHalf, .extraFirstHalf, .extraSecondHalf]

    var playedPeriods: [MatchPeriod] {
        Self.playingPeriods.filter { elapsed[$0] != nil }
    }

    /// 与 MatchState.halfTimeLabel 同口径:超时按"规定+补时"记
    func halfTimeLabel(_ period: MatchPeriod) -> String {
        guard let t = elapsed[period] else { return "—" }
        let d: TimeInterval
        switch period {
        case .firstHalf, .secondHalf:            d = halfDuration
        case .extraFirstHalf, .extraSecondHalf:  d = extraHalfDuration
        default:                                 return "—"
        }
        if d > 0, t > d {
            let extra = Int(ceil((t - d) / 60))
            return "\(Int(d / 60))+\(extra)"
        }
        let total = Int(t)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    func events(of kind: EventKind) -> [MatchEvent] {
        events.filter { $0.kind == kind }
    }
}