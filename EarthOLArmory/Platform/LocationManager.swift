import Foundation
import CoreLocation

/// 位置与城市名获取服务（CoreLocation + CLGeocoder async/await 封装）
@MainActor
final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var locationContinuation: CheckedContinuation<(coordinate: CLLocationCoordinate2D, cityName: String), Error>?
    private var authContinuation: CheckedContinuation<CLAuthorizationStatus, Never>?

    enum LocationError: LocalizedError {
        case permissionDenied
        case unavailable

        var errorDescription: String? {
            switch self {
            case .permissionDenied:
                return "未授予位置权限，可在系统设置中开启，或直接搜索切换城市。"
            case .unavailable:
                return "暂时无法获取 GPS 位置，请尝试手动选择城市。"
            }
        }
    }

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func requestCurrentCity() async throws -> (coordinate: CLLocationCoordinate2D, cityName: String) {
        var status = manager.authorizationStatus
        if status == .notDetermined {
            status = await withCheckedContinuation { continuation in
                self.authContinuation = continuation
                manager.requestWhenInUseAuthorization()
            }
        }
        if status == .denied || status == .restricted {
            throw LocationError.permissionDenied
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.locationContinuation?.resume(throwing: LocationError.unavailable)
            self.locationContinuation = continuation
            manager.requestLocation()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        guard status != .notDetermined else { return }
        Task { @MainActor in
            self.authContinuation?.resume(returning: status)
            self.authContinuation = nil
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else {
            Task { @MainActor in
                self.locationContinuation?.resume(throwing: LocationError.unavailable)
                self.locationContinuation = nil
            }
            return
        }

        Task { @MainActor in
            let city = await Self.reverseGeocodeCity(for: latest)
            self.locationContinuation?.resume(returning: (latest.coordinate, city))
            self.locationContinuation = nil
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.locationContinuation?.resume(throwing: error)
            self.locationContinuation = nil
        }
    }

    private static func reverseGeocodeCity(for location: CLLocation) async -> String {
        let geocoder = CLGeocoder()
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "zh_CN"))
            if let place = placemarks.first {
                let parts = [place.locality, place.subLocality].compactMap { $0 }
                if !parts.isEmpty {
                    return parts.joined(separator: " · ")
                }
                if let admin = place.administrativeArea { return admin }
            }
        } catch {
            // 忽略逆地理编码失败，使用坐标兜底文案
        }
        return String(format: "%.2f, %.2f", location.coordinate.latitude, location.coordinate.longitude)
    }
}
