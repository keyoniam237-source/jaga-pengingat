import Foundation
import CoreLocation

/// Waktu sholat mengikuti lokasi terkini (bila "Otomatis" dinyalakan).
/// Koordinat dibulatkan ±1 km dan hanya dipakai untuk menghitung waktu sholat.
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var status = ""
    private let manager = CLLocationManager()
    private let store: Store
    private var timer: Timer?

    init(store: Store) {
        self.store = store
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func start() {
        let t = Timer(timeInterval: 3600, repeats: true) { [weak self] _ in self?.refreshIfAuto() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        refreshIfAuto()
    }

    func refreshIfAuto() {
        if store.config.prayer.autoLocation { refresh() }
    }

    var denied: Bool {
        let s = manager.authorizationStatus
        return s == .denied || s == .restricted
    }

    func refresh() {
        guard CLLocationManager.locationServicesEnabled() else {
            status = "Layanan Lokasi Mac mati. Nyalakan di Pengaturan Sistem → Privasi & Keamanan → Layanan Lokasi."
            return
        }
        switch manager.authorizationStatus {
        case .notDetermined:
            status = "Meminta izin lokasi…"
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            status = "Izin lokasi ditolak. Izinkan Jaga Pengingat di Pengaturan Sistem → Privasi & Keamanan → Layanan Lokasi."
        default:
            status = "Mencari lokasi…"
            manager.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let s = manager.authorizationStatus
        if s != .notDetermined && s != .denied && s != .restricted && store.config.prayer.autoLocation {
            manager.requestLocation()
        } else if s == .denied || s == .restricted {
            status = "Izin lokasi ditolak. Izinkan Jaga Pengingat di Pengaturan Sistem → Privasi & Keamanan → Layanan Lokasi."
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        apply(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        status = "Lokasi belum didapat. Memakai kota terakhir."
    }

    private func apply(lat rawLat: Double, lon rawLon: Double) {
        guard store.config.prayer.autoLocation else { return }
        let lat = (rawLat * 100).rounded() / 100, lon = (rawLon * 100).rounded() / 100
        let tzHours = Double(TimeZone.current.secondsFromGMT()) / 3600
        let label: String
        switch tzHours {
        case 7: label = "WIB"
        case 8: label = "WITA"
        case 9: label = "WIT"
        default: label = "UTC\(tzHours >= 0 ? "+" : "")\(Int(tzHours))"
        }
        let near = CityPreset.nearest(lat: lat, lon: lon)
        let name = near.km < 25 ? near.city.name : "sekitar \(near.city.name)"
        var p = store.config.prayer
        let moved = CityPreset.distanceKm(p.latitude, p.longitude, lat, lon)
        status = "Lokasi: \(name)"
        guard moved > 10 || p.timezone != tzHours || p.city != name else { return }
        p.latitude = lat; p.longitude = lon; p.timezone = tzHours; p.zoneLabel = label; p.city = name
        p.locationAt = Store.nowMs()
        store.config.prayer = p
    }
}
