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

        // 到达本半场时间自动切入休息
        if let target = periodTarget, matchTime >= target {
            switch period {
            case .firstHalf:       period = .halftime
            case .secondHalf:      period = .fullTime; stop()
            case .extraFirstHalf:  period = .extraHalfTime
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
        case .halftime:
            period = .secondHalf
            start()
        case .secondHalf:
            period = .fullTime
            stop()
        case .extraFirstHalf:
            period = .extraHalfTime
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

    // MARK: 阶段切换(裁判自主选择)

    /// 进入加时赛:从 90' 继续,加时上下半场各 15 分钟
    func beginExtraTime() {
        guard phase == .regulation else { return }
        phase = .extraTime
        period = .extraFirstHalf
        start()
    }

    /// 进入点球大战:停表,改记点球
    func beginShootout() {
        phase = .shootout
        period = .fullTime
        stop()
    }

    /// 回到常规阶段(撤销加时/点球)
    func endExtraOrShootout() {
        phase = .regulation
    }

    // MARK: 重置

    func reset() {
        stop()
        matchTime = 0
        phase = .regulation
        period = .firstHalf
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