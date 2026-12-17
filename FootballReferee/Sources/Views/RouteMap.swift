import SwiftUI
import MapKit

/// 跑动路线地图:折线 = 路线,大头针 = 带位置的事件(进球/红黄牌/换人)。
struct RouteMapCard: View {
    let route: [GeoPoint]
    let markers: [(point: GeoPoint, title: String)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("跑动路线")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
            Map(coordinateRegion: region) {
                MapPolyline(coordinates: route.map {
                    CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon)
                })
                .stroke(.green, lineWidth: 3)
                ForEach(markers.indices, id: \.self) { i in
                    Marker(markers[i].title,
                           coordinate: CLLocationCoordinate2D(latitude: markers[i].point.lat,
                                                              longitude: markers[i].point.lon))
                }
            }
            .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(.white.opacity(0.15), lineWidth: 1)
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 由路线点撑开区域;只有一个点时给个最小跨度
    private var region: MKCoordinateRegion {
        let coords = route.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
        let lats = coords.map(\.latitude)
        let lons = coords.map(\.longitude)
        let center = CLLocationCoordinate2D(latitude: ((lats.min() ?? 0) + (lats.max() ?? 0)) / 2,
                                            longitude: ((lons.min() ?? 0) + (lons.max() ?? 0)) / 2)
        let span = MKCoordinateSpan(
            latitudeDelta: max(0.004, ((lats.max() ?? 0) - (lats.min() ?? 0)) * 1.3),
            longitudeDelta: max(0.004, ((lons.max() ?? 0) - (lons.min() ?? 0)) * 1.3)
        )
        return MKCoordinateRegion(center: center, span: span)
    }
}

/// 总结里的"跑动与心率"卡:距离、心率均值/峰值 + 路线地图
struct TrackingCard: View {
    let distance: Double
    let avgHeartRate: Double?
    let maxHeartRate: Double?
    let route: [GeoPoint]
    let markers: [(point: GeoPoint, title: String)]

    var body: some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("跑动与心率")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                HStack(spacing: 16) {
                    Label(String(format: "%.2f km", distance / 1000),
                          systemImage: "figure.run")
                    if let avg = avgHeartRate {
                        Label(String(format: "均值 %d", Int(avg)), systemImage: "heart.fill")
                    }
                    if let max = maxHeartRate {
                        Label(String(format: "峰值 %d", Int(max)), systemImage: "bolt.heart")
                    }
                }
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                if route.count > 1 {
                    RouteMapCard(route: route, markers: markers)
                } else {
                    Text("无定位记录")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}