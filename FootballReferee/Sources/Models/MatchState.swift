import Foundation
import Combine
import UIKit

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

    /// 当前阶段的比赛时间(秒)。**分段独立**:下半场、加时各自从 0 起算,
    /// 不是全场累计。休息时冻结。
    @Published private(set) var matchTime: TimeInterval = 0

    /// 各阶段被中断时的读数。计时分段独立,回退时选"不归零"就靠它续表。
    private var elapsedByPeriod: [MatchPeriod: TimeInterval] = [:]

    // MARK: 半场到点

    /// 规定时间已到、等裁判决定补时还是结束
    @Published var awaitingHalfTimeCall = false
    /// 裁判已给当前段的补时(秒)
    @Published private(set) var stoppageGranted: TimeInterval = 0
    /// 本段是否已经弹过提示。给完补时后 awaitingHalfTimeCall 会变回 false,
    /// 只靠它无法区分"还没到点"和"补时中",否则会立刻重复弹。
    private var halfTimePrompted = false
    /// 裁判关掉了提示但没做选择 —— 别再重复弹
    private var halfTimeDismissed = false
    /// 是否震动提示
    @Published var hapticsEnabled: Bool = true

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

    // MARK: 球服颜色

    /// 两队球服颜色(hex,最多 KitPalette.maxPerTeam 色)。
    /// 存 hex 字符串而不是 Color —— Color 不可 Codable,归档要用。
    @Published var homeKit: [String] = []
    @Published var awayKit: [String] = []
    private static let kitKey = "kitColors.v1"

    func kitColors(of team: TeamSide) -> [String] {
        team == .home ? homeKit : awayKit
    }

    // MARK: 跑动与心率

    /// 跑动追踪与 HealthKit 服务。视图通过 MatchState 的透传属性读,
    /// 时钟 10Hz 的 tick 会带动刷新;心率走 onHeartRate 回调发布。
    let location = LocationTracker()
    let health = HealthKitService()
    /// 最新心率(来自配对 Watch 的健康库样本);没有 Watch 时恒为 nil
    @Published var currentHeartRate: Double? = nil

    var routeDistance: Double { location.distance }
    var route: [GeoPoint] { location.route }
    var avgHeartRate: Double? { health.avgHeartRate }
    var maxHeartRate: Double? { health.maxHeartRate }

    /// 开球时调:请求定位 + 申请健康授权(授权弹窗出现在这个上下文里)
    func beginTracking() {
        health.onHeartRate = { [weak self] bpm in self?.currentHeartRate = bpm }
        location.requestAndStart()
        health.requestAuthorization { [weak self] granted in
            guard let self, granted else { return }
            self.health.startWorkout()
            self.health.startHeartRateMonitoring()
        }
    }

    /// 停表时调:暂停定位更新(路线保留),心率观察继续
    func pauseTracking() {
        location.stop()
    }

    /// 全场结束/重置时调:收尾体能训练
    func endTracking() {
        location.stop()
        health.stopHeartRateMonitoring()
        health.endWorkout(distance: location.distance)
    }

    /// 开球时落盘:下次开球默认带上同一套队色
    func persistKit() {
        UserDefaults.standard.set(["home": homeKit, "away": awayKit],
                                  forKey: Self.kitKey)
    }

    private func loadKit() {
        guard let d = UserDefaults.standard.dictionary(forKey: Self.kitKey) else { return }
        homeKit = d["home"] as? [String] ?? []
        awayKit = d["away"] as? [String] ?? []
    }

    // MARK: 计时控制

    func toggleRunning() {
        isRunning ? stop() : start()
    }

    func start() {
        guard !isRunning, phase != .shootout, period != .fullTime else { return }
        isRunning = true
        location.start()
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
        location.stop()
    }

    /// 某阶段的时长(秒);休息/结束不计时,返回 nil
    private func periodDuration(_ p: MatchPeriod) -> TimeInterval? {
        switch p {
        case .firstHalf, .secondHalf:      return halfDuration
        case .extraFirstHalf, .extraSecondHalf: return extraHalfDuration
        case .halftime, .extraHalfTime, .fullTime:
            return nil
        }
    }

    private func tick(_ date: Date) {
        guard let last = lastTick else { lastTick = date; return }
        let delta = date.timeIntervalSince(last)
        lastTick = date
        matchTime += max(0, delta)

        // 本段踢满自动切入下一阶段。休息必须 stop():时钟若跨过休息继续走,
        // 下一段会从错误的读数起算。
        guard let d = periodDuration(period) else { return }
        if matchTime < d { return }

        // 裁判关掉了提示:不再弹,也不再自动切阶段,由他用"下一阶段"收尾
        if halfTimeDismissed { return }

        // 第一次到规定时间:停表 + 震动,由裁判决定补时还是结束。
        // 不直接切阶段 —— 补时多久只有裁判知道。
        if !halfTimePrompted {
            halfTimePrompted = true
            stop()
            awaitingHalfTimeCall = true
            fireHalfTimeHaptic()
            return
        }

        // 补时也踢满了,自动切下一阶段
        if matchTime >= d + stoppageGranted {
            advanceAfterHalf()
        }
    }

    /// 半场到点的震动提示
    private func fireHalfTimeHaptic() {
        guard hapticsEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    /// 清掉半场到点的待决状态
    private func clearHalfTimeCall() {
        awaitingHalfTimeCall = false
        halfTimePrompted = false
        halfTimeDismissed = false
        stoppageGranted = 0
    }

    /// 规定时间到后,这一段该怎么收尾
    private func advanceAfterHalf() {
        clearHalfTimeCall()
        switch period {
        case .firstHalf:       enterRest(.halftime)
        case .secondHalf:      enterFullTime()
        case .extraFirstHalf:  enterRest(.extraHalfTime)
        case .extraSecondHalf: enterFullTime()
        default: break
        }
    }

    // MARK: 阶段切换的内部原语
    //
    // 计时是**分段**的:每个计时段都从 0 起算,不是全场累计。
    // 因此离开某段时要把它当时的读数记下来,"上一阶段"选"不归零"才能续上。

    /// 记下当前段被中断时的读数
    private func rememberElapsed() {
        elapsedByPeriod[period] = matchTime
    }

    /// 切入休息段:停表,读数冻结(留给"上一阶段"续表用)
    private func enterRest(_ p: MatchPeriod) {
        clearHalfTimeCall()
        rememberElapsed()
        period = p
        stop()
    }

    /// 切入全场结束。自动归档进"赛事回顾" ——
    /// 无论是裁判点"结束比赛"还是时间自然走完,都算一场结束。
    private func enterFullTime() {
        clearHalfTimeCall()
        rememberElapsed()
        period = .fullTime
        stop()
        endTracking()
        archiveCurrentMatch()
    }

    /// 切入一个计时段:计时从 0 开始(裁判要求下半场/加时各自从 0 计)
    private func enterPlaying(_ p: MatchPeriod) {
        clearHalfTimeCall()
        rememberElapsed()
        period = p
        matchTime = 0
        start()
    }

    // MARK: 半场到点后裁判的选择

    /// 给当前段补时 N 分钟,继续踢
    func grantStoppage(minutes: Int) {
        guard awaitingHalfTimeCall else { return }
        stoppageGranted += TimeInterval(minutes * 60)
        awaitingHalfTimeCall = false
        start()
    }

    /// 裁判确认这一段就此结束
    func endHalf() {
        advanceAfterHalf()
    }

    /// 关掉提示但不做选择 —— 时钟停在到点处,裁判自行用"下一阶段"收尾
    func dismissHalfTimeCall() {
        awaitingHalfTimeCall = false
        halfTimeDismissed = true
    }

    /// 手动进入下一阶段。进入计时段时计时从 0 开始。
    func advancePeriod() {
        switch period {
        case .firstHalf:       enterRest(.halftime)
        case .halftime:        enterPlaying(.secondHalf)
        case .secondHalf:      enterFullTime()
        case .extraFirstHalf:  enterRest(.extraHalfTime)
        case .extraHalfTime:   enterPlaying(.extraSecondHalf)
        case .extraSecondHalf: enterFullTime()
        case .fullTime:        break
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

    /// 回到上一阶段。误触"下一阶段"后用来纠正。
    ///
    /// - Parameter zeroClock: true 计时归零;false 接着该段上次中断的读数续表。
    ///   计时是分段独立的,所以这里必须问 —— 只改阶段名而留着当前读数,
    ///   读数就落到了错误的段上。
    ///   已记录的事件不受影响,它们各自存着发生时的时间和阶段。
    func retreatPeriod(zeroClock: Bool) {
        guard let idx = periodSequence.firstIndex(of: period), idx > 0 else { return }
        let target = periodSequence[idx - 1]
        clearHalfTimeCall()
        rememberElapsed()
        stop()
        period = target
        matchTime = zeroClock ? 0 : (elapsedByPeriod[target] ?? 0)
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

    /// 裁判直接吹全场结束,不必逐段点"下一阶段"。
    /// 已经全场结束时不再重复归档。
    func endMatch() {
        guard period != .fullTime else { return }
        enterFullTime()
    }

    // MARK: 阶段切换(裁判自主选择)

    /// 进入加时/点球前的阶段。退出时还原 —— 否则点球把 period 设成
    /// .fullTime 后,退出点球会卡在"全场结束"再也开不了表。
    private var periodBeforePhase: MatchPeriod?

    /// 进入加时赛:加时上下半场各自从 0 计
    func beginExtraTime() {
        guard phase == .regulation else { return }
        periodBeforePhase = period
        phase = .extraTime
        enterPlaying(.extraFirstHalf)
    }

    /// 进入点球大战:停表,改记点球
    func beginShootout() {
        clearHalfTimeCall()
        rememberElapsed()
        periodBeforePhase = period
        phase = .shootout
        period = .fullTime
        stop()
    }

    /// 回到常规阶段(撤销加时/点球)
    func endExtraOrShootout() {
        phase = .regulation
        if let p = periodBeforePhase {
            // 回到原阶段时接着它中断时的读数,不清零
            matchTime = elapsedByPeriod[p] ?? 0
            period = p
        }
        periodBeforePhase = nil
    }

    // MARK: 重置

    func reset() {
        stop()
        matchTime = 0
        elapsedByPeriod.removeAll()
        clearHalfTimeCall()
        phase = .regulation
        period = .firstHalf
        periodBeforePhase = nil
        homeScore = 0
        awayScore = 0
        events.removeAll()
        kicks.removeAll()
        lastTick = nil
        currentArchiveID = nil
        endTracking()
        location.reset()
        health.reset()
        currentHeartRate = nil
    }

    // MARK: 赛事回顾(已归档比赛)

    /// 已结束并归档的比赛,最新在前。持久化到 UserDefaults。
    @Published private(set) var history: [SavedMatch] = []
    private static let historyKey = "savedMatches.v1"
    /// 当前比赛的归档 id。常规时间结束后裁判又进加时、再次全场结束时,
    /// 应该**更新同一条记录**而不是多出一条。
    private var currentArchiveID: UUID?

    init() {
        loadHistory()
        loadKit()
    }

    private func loadHistory() {
        guard let data = UserDefaults.standard.data(forKey: Self.historyKey),
              let list = try? JSONDecoder().decode([SavedMatch].self, from: data) else { return }
        history = list
    }

    private func persistHistory() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: Self.historyKey)
        }
    }

    private func archiveCurrentMatch() {
        let id = currentArchiveID ?? UUID()
        currentArchiveID = id
        let match = SavedMatch(id: id,
                               endedAt: Date(),
                               homeName: homeName,
                               awayName: awayName,
                               homeScore: homeScore,
                               awayScore: awayScore,
                               phase: phase,
                               halfDuration: halfDuration,
                               extraHalfDuration: extraHalfDuration,
                               elapsed: elapsedByPeriod,
                               events: events,
                               kicks: kicks,
                               homeKit: homeKit,
                               awayKit: awayKit,
                               distance: location.distance > 0 ? location.distance : nil,
                               routePoints: location.route.isEmpty ? nil : location.route,
                               avgHeartRate: health.avgHeartRate,
                               maxHeartRate: health.maxHeartRate)
        if let idx = history.firstIndex(where: { $0.id == id }) {
            history[idx] = match
        } else {
            history.insert(match, at: 0)
        }
        persistHistory()
    }

    /// 删除一条归档记录。删的正是当前这场时清掉归档标记,
    /// 免得裁判再"结束比赛"把它又归档回来。
    func deleteHistoryMatch(id: UUID) {
        history.removeAll { $0.id == id }
        if currentArchiveID == id { currentArchiveID = nil }
        persistHistory()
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
                               period: period,
                               phase: phase,
                               location: location.lastPoint)
        events.insert(event, at: 0) // 最新的排前面

        if kind == .goal {
            if team == .home { homeScore += 1 } else { awayScore += 1 }
        }
    }

    /// 取消某条已记录的事件(裁判误判时纠正)。
    /// 进球被取消时比分要同步扣回 —— 否则事件列表和比分对不上。
    func cancelEvent(_ event: MatchEvent) {
        events.removeAll { $0.id == event.id }
        if event.kind == .goal {
            if event.team == .home, homeScore > 0 { homeScore -= 1 }
            if event.team == .away, awayScore > 0 { awayScore -= 1 }
        }
    }

    func undoLast() {
        guard let last = events.first else { return }
        cancelEvent(last)
    }

    // MARK: 格式化

    /// 比赛时钟 mm:ss
    var clockString: String {
        let total = Int(matchTime)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    /// 换人事件的摘要文字
    func substitutionLabel(_ event: MatchEvent) -> String {
        let out = event.playerNumber.map { "#\($0)" } ?? "?"
        let inn = event.substituteNumber.map { "#\($0)" } ?? "?"
        return "\(out) → \(inn)"
    }

    // MARK: 赛后统计

    /// 四个计时段,按比赛顺序
    private static let playingPeriods: [MatchPeriod] =
        [.firstHalf, .secondHalf, .extraFirstHalf, .extraSecondHalf]

    /// 实际踢过、且有读数的计时段(按比赛顺序)
    var playedPeriods: [MatchPeriod] {
        Self.playingPeriods.filter { elapsedByPeriod[$0] != nil }
    }

    /// 某一阶段的最终用时;没踢过返回 nil
    func elapsed(for period: MatchPeriod) -> TimeInterval? {
        elapsedByPeriod[period]
    }

    /// 半场用时展示。超出规定时长时按"规定+补时"记,
    /// 例如 45 分钟的半场踢到 46 分 20 秒记作 45+1。
    /// 没超时就直接给 mm:ss —— 那种情况下补时记法没有意义。
    func halfTimeLabel(_ period: MatchPeriod) -> String {
        guard let t = elapsed(for: period) else { return "—" }
        let d = periodDuration(period) ?? 0
        if d > 0, t > d {
            // 向上取整:46:01 算补 1 分钟,不是补 0
            let extra = Int(ceil((t - d) / 60))
            return "\(Int(d / 60))+\(extra)"
        }
        let total = Int(t)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    /// 按类型筛事件
    func events(of kind: EventKind) -> [MatchEvent] {
        events.filter { $0.kind == kind }
    }
}