import Foundation
import HealthKit

/// HealthKit 接入:把一场球写进健康 App(距离样本 + 体能训练记录),
/// 并观察心率样本。
///
/// 现实约束:
/// - iPhone 单机没有心率传感器。心率数据只可能来自配对的 Apple Watch
///   写进健康库的样本;没有 Watch 时本服务静默降级,界面不显示心率。
/// - HKWorkoutSession 在 iOS 是 17.0 才有的,部署目标 16 用不了,
///   所以走 HKWorkoutBuilder(iOS 9 起就有)compose 训练记录。
/// - 卡路里不写:没有体重/MET 依据,宁可少写也不往健康库里塞估的数。
///
/// 所有调用都包在 guard / try? 里:免费账号侧载的签名不一定带
/// HealthKit entitlement,缺了也不该崩,只是健康相关功能不生效。
@MainActor
final class HealthKitService {
    private let store = HKHealthStore()
    private var builder: HKWorkoutBuilder?
    private var workoutStart: Date?
    private var observer: HKObserverQuery?

    /// 本场收到的心率样本(上限 2000 条)
    private var samples: [HeartRateSample] = []

    /// 新心率样本回调(主线程)
    var onHeartRate: ((Double) -> Void)?

    static var available: Bool { HKHealthStore.isHealthDataAvailable() }

    private static var heartRateType: HKQuantityType? {
        HKQuantityType.quantityType(forIdentifier: .heartRate)
    }

    private static var bpmUnit: HKUnit {
        HKUnit.count().unitDivided(by: .minute())
    }

    /// 申请读写授权。完成回调只在主线程触发。
    func requestAuthorization(_ completion: @escaping (Bool) -> Void) {
        guard Self.available,
              let hr = Self.heartRateType,
              let distance = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning) else {
            completion(false)
            return
        }
        store.requestAuthorization(toShare: [distance, HKObjectType.workoutType()],
                                   read: [hr]) { success, _ in
            Task { @MainActor in completion(success) }
        }
    }

    /// 开球时调:起一个采集 collection,结束时往里塞距离样本并落盘成训练记录
    func startWorkout() {
        guard Self.available, builder == nil else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .americanFootball
        configuration.locationType = .outdoor

        let newBuilder = HKWorkoutBuilder(healthStore: store,
                                          configuration: configuration,
                                          device: .local())
        builder = newBuilder
        let start = Date()
        workoutStart = start
        // collection 起好了;样本等 endWorkout 时一起加(距离那时才知道)
        newBuilder.beginCollection(withStart: start) { _, _ in }
    }

    /// 全场结束/重置时调:塞距离样本 → 收尾 collection → 存成训练记录
    func endWorkout(distance: Double) {
        guard let builder, let start = workoutStart else { return }
        self.builder = nil
        self.workoutStart = nil
        observer = nil
        let end = Date()

        var quantitySamples: [HKQuantitySample] = []
        if distance > 0,
           let type = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning) {
            let quantity = HKQuantity(unit: HKUnit.meter(), doubleValue: distance)
            quantitySamples.append(HKQuantitySample(type: type,
                                                    quantity: quantity,
                                                    start: start, end: end))
        }

        builder.addSamples(quantitySamples) { [weak self] _, _ in
            guard let self else { return }
            builder.endCollection(withEnd: end) { _, _ in
                builder.fetchWorkoutSamples { workouts, _ in
                    guard let workout = workouts?.first else { return }
                    Task { @MainActor in
                        try? self.store.save(workout)
                    }
                }
            }
        }
    }

    // MARK: 心率

    /// 开球时调:先取一条最新样本,再挂观察查询等新样本
    func startHeartRateMonitoring() {
        guard Self.available, Self.heartRateType != nil else { return }
        fetchLatestHeartRate()
        let query = HKObserverQuery(sampleType: Self.heartRateType!, predicate: nil) {
            [weak self] _, _, error in
            guard error == nil else { return }
            Task { @MainActor [weak self] in self?.fetchLatestHeartRate() }
        }
        store.execute(query)
        observer = query
    }

    func stopHeartRateMonitoring() {
        if let observer { store.stop(observer) }
        observer = nil
    }

    /// 取最新一条心率样本。观察查询每次触发都重跑一遍 ——
    /// 比维护 HKQueryAnchor 简单,心率样本量小,代价可忽略。
    private func fetchLatestHeartRate() {
        guard let type = Self.heartRateType else { return }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        let query = HKSampleQuery(sampleType: type, predicate: nil, limit: 1,
                                  sortDescriptors: [sort]) { [weak self] _, result, _ in
            guard let sample = (result?.first as? HKQuantitySample) else { return }
            let bpm = sample.quantity.doubleValue(for: Self.bpmUnit)
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.push(sample: HeartRateSample(date: sample.endDate, bpm: bpm))
            }
        }
        store.execute(query)
    }

    private func push(sample: HeartRateSample) {
        samples.append(sample)
        if samples.count > 2000 { samples.removeFirst(samples.count - 2000) }
        onHeartRate?(sample.bpm)
    }

    var avgHeartRate: Double? {
        guard !samples.isEmpty else { return nil }
        return samples.map(\.bpm).reduce(0, +) / Double(samples.count)
    }

    var maxHeartRate: Double? { samples.map(\.bpm).max() }

    func reset() {
        samples.removeAll()
    }
}