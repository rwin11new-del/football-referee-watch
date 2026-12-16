import Foundation
import Combine

/// 裁判计时与事件统计的核心状态机
@MainActor
final class MatchState: ObservableObject {

    // MARK: 计时

    /// 常规半场时长(秒),默认 45 分钟
    @Published var halfDuration: TimeInterval = 45 * 60
    /// 加时赛单个半场时长(秒),默认 15 分钟
    @Published var extraHalfDuration: TimeInterval = 15 * 60
    /// 当前阶段(常规 / 加时 / 点球)——由裁判自主选择
    @Published var phase: MatchPhase = .regulation
    /// 当前半场结构
    @Published var period: MatchPeriod = .firstHalf
    /// 比赛时钟是否走动
    @Published var isRunning: Bool = false
    /// 是否已开球。放在状态里而不是视图的 @State,
    /// 否则比赛中途无法"返回主页"再回来(视图状态会随导航丢失)。
    @Published var isStarted: Bool = false

    /// 已累计的比赛时间(秒)。休息时冻结;进入下一阶段后继续累加,
    /// 因此事件时间天然连续(90' 之后的加时都基于此)。
    @Published private(set) var matchTime: TimeInterval = 0

    private var timerCancellable: AnyCancellable?
    /// 上一次 tick 的本地时间,用于计算真实经过的秒数(避免 Timer 漂移累积误差)
    private var lastTick: Date?

    // MARK: 比分与事件

    @Published var homeScore: Int = 0
    @Published var awayScore: Int = 0
    @Published var events: [MatchEvent] = []

    // MARK: 点球大战

    @Published var kicks: [PenaltyKick] = []

    /// 某队点球命中数
    func shootoutScore(_ team: TeamSide) -> Int {
        kicks.filter { $0.team == team && $0.result == .scored }.count
    }

    /// 某队已罚轮数
    func kicksTaken(_ team: TeamSide) -> Int {
        kicks.filter { $0.team == team }.count
    }

    /// 下一轮序号(以罚得少的一方为准)
    var nextRound: Int {
        max(1, min(kicksTaken(.home), kicksTaken(.away)) + 1)
    }

    func recordKick(_ team: TeamSide, result: PenaltyResult) {
        kicks.append(PenaltyKick(team: team, round: nextRound, result: result))
    }

    func undoLastKick() {
        guard !kicks.isEmpty else { return }
        kicks.removeLast()
    }

    // MARK: 队伍名称(可自定义)

    @Published var homeName: String = "主队"
    @Published var awayName: String = "客队"

    func name(of team: TeamSide) -> String {
        team == .home ? homeName : awayName
    }

    // MARK: 计时控制

    func toggleRunning() {
        isRunning ? stop() : start()
    }

    func start() {
        guard !isRunning, phase != .shootout, period != .fullTime else { return }
        isRunning = true
        lastTick = Date()
        timerCancellable = Timer.publish(every: 0.1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] date in
                Task { @MainActor in self?.tick(date) }
            }
    }

    func stop() {
        isRunning = false
        timerCancellable = nil
        lastTick = nil
    }

    /// 当前阶段对应的截止比赛时间(秒);nil 表示该阶段不计时
    var periodTarget: TimeInterval? {
        switch period {
        case .firstHalf:       return halfDuration
        case .secondHalf:      return halfDuration * 2
        case .extraFirstHalf:  return halfDuration * 2 + extraHalfDuration
        case .extraSecondHalf: return halfDuration * 2 + extraHalfDuration * 2
        case .halftime, .extraHalfTime, .fullTime:
            return nil
        }
    }

    private func tick(_ date: Date) {
        guard let last = lastTick else { lastTick = date; return }
        let delta = date.timeIntervalSince(last)
        lastTick = date
        matchTime += max(0, delta)

        // 到达本半场时间自动切入休息。休息必须 stop():
        // 时钟若跨过中场继续走,下半场会提前结束(上半场补时 3 分钟,
        // 下半场就只剩 42 分钟),而且"上一阶段"回退到的时间点也对不上。
        if let target = periodTarget, matchTime >= target {
            switch period {
            case .firstHalf:       period = .halftime; stop()
            case .secondHalf:      period = .fullTime; stop()
            case .extraFirstHalf:  period = .extraHalfTime; stop()
            case .extraSecondHalf: period = .fullTime; stop()
            default: break
            }
        }
    }

    /// 手动进入下一阶段
    func advancePeriod() {
        switch period {
        case .firstHalf:
            period = .halftime
            stop()
        case .halftime:
            period = .secondHalf
            start()
        case .secondHalf:
            period = .fullTime
            stop()
        case .extraFirstHalf:
            period = .extraHalfTime
            stop()
        case .extraHalfTime:
            period = .extraSecondHalf
            start()
        case .extraSecondHalf:
            period = .fullTime
            stop()
        case .fullTime:
            break
        }
    }

    // MARK: 阶段推进 / 回退

    /// 当前阶段序列(不含全场结束)。加时与否决定序列长度,
    /// "下一阶段/上一阶段"都沿它线性走。
    private var periodSequence: [MatchPeriod] {
        if phase == .extraTime {
            return [.firstHalf, .halftime, .secondHalf,
                    .extraFirstHalf, .extraHalfTime, .extraSecondHalf]
        }
        return [.firstHalf, .halftime, .secondHalf]
    }

    /// 某阶段的起始比赛时间(秒)。中场停表后时钟冻在该阶段起点,
    /// 因此回退只要把时钟拨回这个点即可,不需要额外的偏移量。
    private func periodStartTime(_ p: MatchPeriod) -> TimeInterval {
        switch p {
        case .firstHalf:       return 0
        case .halftime:        return halfDuration
        case .secondHalf:      return halfDuration
        case .extraFirstHalf:  return halfDuration * 2
        case .extraHalfTime:   return halfDuration * 2
        case .extraSecondHalf: return halfDuration * 2 + extraHalfDuration
        case .fullTime:        return matchTime
        }
    }

    /// 回到上一阶段。误触"下一阶段"后用来纠正。
    ///
    /// 时钟会一并拨回该阶段的起点 —— 这是刻意的:只改阶段名而留着时钟,
    /// 会立刻被 tick 的自动推进弹回下一阶段(时钟已越过该阶段终点)。
    /// 已记录的事件不受影响,它们各自存着发生时的时间。
    func retreatPeriod() {
        guard let idx = periodSequence.firstIndex(of: period), idx > 0 else { return }
        let target = periodSequence[idx - 1]
        stop()
        period = target
        matchTime = periodStartTime(target)
    }

    /// 能否回退(用于禁用按钮)。
    /// 全场结束不在 periodSequence 里,因此结束时不可回退 ——
    /// 从全场结束退回下半场必然要把时钟从 90' 倒拨回 45',
    /// 那是不可接受的破坏;要重来请用"重置比赛"。
    /// "结束比赛"本身有确认弹窗,不会误触。
    var canRetreatPeriod: Bool {
        guard let idx = periodSequence.firstIndex(of: period) else { return false }
        return idx > 0
    }

    /// 裁判直接吹全场结束,不必逐段点"下一阶段"
    func endMatch() {
        period = .fullTime
        stop()
    }

    // MARK: 阶段切换(裁判自主选择)

    /// 进入加时/点球前的阶段。退出时还原 —— 否则点球把 period 设成
    /// .fullTime 后,退出点球会卡在"全场结束"再也开不了表。
    private var periodBeforePhase: MatchPeriod?

    /// 进入加时赛:从 90' 继续,加时上下半场各 15 分钟
    func beginExtraTime() {
        guard phase == .regulation else { return }
        periodBeforePhase = period
        phase = .extraTime
        period = .extraFirstHalf
        start()
    }

    /// 进入点球大战:停表,改记点球
    func beginShootout() {
        periodBeforePhase = period
        phase = .shootout
        period = .fullTime
        stop()
    }

    /// 回到常规阶段(撤销加时/点球)
    func endExtraOrShootout() {
        phase = .regulation
        if let p = periodBeforePhase { period = p }
        periodBeforePhase = nil
    }

    // MARK: 重置

    func reset() {
        stop()
        matchTime = 0
        phase = .regulation
        period = .firstHalf
        periodBeforePhase = nil
        homeScore = 0
        awayScore = 0
        events.removeAll()
        kicks.removeAll()
        lastTick = nil
    }

    // MARK: 事件记录

    func record(_ kind: EventKind,
                team: TeamSide,
                number: Int?,
                substituteNumber: Int? = nil) {
        let event = MatchEvent(kind: kind,
                               team: team,
                               playerNumber: number,
                               substituteNumber: substituteNumber,
                               matchTime: matchTime,
                               phase: phase)
        events.insert(event, at: 0) // 最新的排前面

        if kind == .goal {
            if team == .home { homeScore += 1 } else { awayScore += 1 }
        }
    }

    func undoLast() {
        guard let last = events.first else { return }
        events.removeFirst()
        if last.kind == .goal {
            if last.team == .home, homeScore > 0 { homeScore -= 1 }
            if last.team == .away, awayScore > 0 { awayScore -= 1 }
        }
    }

    // MARK: 格式化

    /// 比赛时钟 mm:ss
    var clockString: String {
        let total = Int(matchTime)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    /// 事件列表里的分钟标记,如 37'
    func minuteLabel(for event: MatchEvent) -> String {
        let m = Int(event.matchTime) / 60
        return "\(m)'"
    }

    /// 换人事件的摘要文字
    func substitutionLabel(_ event: MatchEvent) -> String {
        let out = event.playerNumber.map { "#\($0)" } ?? "?"
        let inn = event.substituteNumber.map { "#\($0)" } ?? "?"
        return "\(out) → \(inn)"
    }
}