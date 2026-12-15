import Foundation
import Combine

/// 裁判计时与事件统计的核心状态机
@MainActor
final class MatchState: ObservableObject {

    // MARK: 计时

    /// 半场时长(秒),默认 45 分钟
    @Published var halfDuration: TimeInterval = 45 * 60
    /// 当前阶段
    @Published var period: MatchPeriod = .firstHalf
    /// 比赛时钟是否走动
    @Published var isRunning: Bool = false

    /// 已累计的比赛时间(秒)。上半场暂停时冻结;进入下半场后继续累加,
    /// 因此事件时间天然连续(45' 之后的补时/下半场都基于此)。
    @Published private(set) var matchTime: TimeInterval = 0

    private var timerCancellable: AnyCancellable?
    /// 上一次 tick 的本地时间,用于计算真实经过的秒数(避免 Timer 漂移累积误差)
    private var lastTick: Date?

    // MARK: 比分与事件

    @Published var homeScore: Int = 0
    @Published var awayScore: Int = 0
    @Published var events: [MatchEvent] = []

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
        guard !isRunning, period != .fullTime else { return }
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

    private func tick(_ date: Date) {
        guard let last = lastTick else { lastTick = date; return }
        let delta = date.timeIntervalSince(last)
        lastTick = date
        matchTime += max(0, delta)

        // 到达半场时间自动切换
        if period == .firstHalf, matchTime >= halfDuration {
            period = .halftime
        } else if period == .secondHalf, matchTime >= halfDuration * 2 {
            period = .fullTime
            stop()
        }
    }

    /// 手动进入下一阶段(中场休息 → 下半场等)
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
        case .fullTime:
            break
        }
    }

    func reset() {
        stop()
        matchTime = 0
        period = .firstHalf
        homeScore = 0
        awayScore = 0
        events.removeAll()
        lastTick = nil
    }

    // MARK: 事件记录

    func record(_ kind: EventKind, team: TeamSide, number: Int?) {
        let event = MatchEvent(kind: kind, team: team, playerNumber: number, matchTime: matchTime)
        events.insert(event, at: 0) // 最新的排前面

        switch kind {
        case .goal:
            if team == .home { homeScore += 1 } else { awayScore += 1 }
        case .yellowCard, .redCard:
            break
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
}