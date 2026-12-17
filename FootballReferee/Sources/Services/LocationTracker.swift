import CoreLocation
import Foundation

/// 跑动追踪:只记"使用期间"的定位,累积距离与路线。
/// 数据只存本机(归档进 SavedMatch),不上传。
@MainActor
final class LocationTracker: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()

    /// 路线点(按时间序)。上限 5000 点 —— 一场球足够,防失控。
    @Published private(set) var route: [GeoPoint] = []
    /// 累计跑动距离(米),相邻有效点之间求和
    @Published private(set) var distance: CLLocationDistance = 0
    /// 最后一个有效定位,记录事件时贴到事件上
    @Published private(set) var lastPoint: GeoPoint?

    private var last: CLLocation?
    private var started = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        // 3 米过滤:少收抖动点,距离误差可接受
        manager.distanceFilter = 3
    }

    var isAuthorized: Bool {
        manager.authorizationStatus == .authorizedWhenInUse
            || manager.authorizationStatus == .authorizedAlways
    }

    /// 开球时调:请求权限 + 开始更新。授权是异步的,
    /// 批下来后由 delegate 回调补 start()。
    func requestAndStart() {
        manager.requestWhenInUseAuthorization()
        start()
    }

    func start() {
        guard isAuthorized else { return }
        started = true
        manager.allowsBackgroundLocationUpdates = true
        manager.startUpdatingLocation()
    }

    /// 停表时调(中场、全场结束):停止更新但保留已记路线
    func stop() {
        started = false
        manager.stopUpdatingLocation()
    }

    func reset() {
        route.removeAll()
        distance = 0
        lastPoint = nil
        last = nil
    }

    // MARK: delegate

    nonisolated func locationManager(_ manager: CLLocationManager,
                                     didUpdateLocations locations: [CLLocation]) {
        let task = Task { @MainActor [weak self] in
            self?.ingest(locations)
        }
        _ = task
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            if (status == .authorizedWhenInUse || status == .authorizedAlways), self.started {
                self.manager.allowsBackgroundLocationUpdates = true
                self.manager.startUpdatingLocation()
            }
        }
    }

    private func ingest(_ locations: [CLLocation]) {
        for loc in locations {
            // 负精度=无效;>50 米的点在天桥/楼缝里常见,直接丢
            guard loc.horizontalAccuracy >= 0, loc.horizontalAccuracy < 50 else { continue }
            if let last { distance += loc.distance(from: last) }
            last = loc
            let point = GeoPoint(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude)
            route.append(point)
            lastPoint = point
        }
        if route.count > 5000 { route.removeFirst(route.count - 5000) }
    }
}