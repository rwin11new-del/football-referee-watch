import SwiftUI
import MapKit

/// 跑动路线地图:折线 = 路线,大头针 = 带位置的事件(进球/红黄牌/换人)。
/// 用 MKMapView(UIViewRepresentable)而不是 SwiftUI Map ——
/// iOS 16 的 SwiftUI Map 各重载在 CI 编译期对不上,UIKit 这套是十年老 API。
struct RouteMapCard: View {
    let route: [GeoPoint]
    let markers: [(point: GeoPoint, title: String)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("跑动路线")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
            RouteMapView(route: route, markers: markers)
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(.white.opacity(0.15), lineWidth: 1)
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct RouteMapView: UIViewRepresentable {
    let route: [GeoPoint]
    let markers: [(point: GeoPoint, title: String)]

    func makeUIView(context: Context) -> MKMapView {
        let view = MKMapView()
        // 示意图性质:禁手势,避免裁判场边误触把图拖飞
        view.isZoomEnabled = false
        view.isScrollEnabled = false
        view.isRotateEnabled = false
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: MKMapView, context: Context) {
        view.removeOverlays(view.overlays)
        view.removeAnnotations(view.annotations)

        let coords = route.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
        if coords.count > 1 {
            view.addOverlay(MKPolyline(coordinates: coords, count: coords.count))
        }
        for marker in markers {
            let annotation = MKPointAnnotation()
            annotation.coordinate = CLLocationCoordinate2D(latitude: marker.point.lat,
                                                           longitude: marker.point.lon)
            annotation.title = marker.title
            view.addAnnotation(annotation)
        }

        // 框住整条路线;只有一个点时给个最小区域
        if let line = view.overlays.first as? MKPolyline {
            view.setVisibleMapRect(line.boundingMapRect.insetBy(dx: -line.boundingMapRect.width * 0.2,
                                                                dy: -line.boundingMapRect.height * 0.2),
                                   edgePadding: .init(top: 24, left: 24, bottom: 24, right: 24),
                                   animated: false)
        } else if let first = coords.first {
            view.setRegion(MKCoordinateRegion(center: first,
                                              span: MKCoordinateSpan(latitudeDelta: 0.01,
                                                                     longitudeDelta: 0.01)),
                           animated: false)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, MKMapViewDelegate {
        func mapView(_ mapView: MKMapView,
                     rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let line = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: line)
                renderer.strokeColor = .systemGreen
                renderer.lineWidth = 4
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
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