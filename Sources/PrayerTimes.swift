import Foundation

enum PrayerName: String, CaseIterable {
    case subuh = "Subuh"
    case terbit = "Terbit"
    case dzuhur = "Dzuhur"
    case ashar = "Ashar"
    case maghrib = "Maghrib"
    case isya = "Isya"
}

/// Perhitungan waktu sholat (algoritma PrayTimes.org) dengan parameter Kemenag RI.
struct PrayerCalculator {
    var lat: Double
    var lon: Double
    var tz: Double
    var fajrAngle: Double = 20
    var ishaAngle: Double = 18
    var ihtiyat: Int = 2

    init(settings p: PrayerSettings) {
        lat = p.latitude; lon = p.longitude; tz = p.timezone
        fajrAngle = p.fajrAngle; ishaAngle = p.ishaAngle; ihtiyat = p.ihtiyat
    }

    // MARK: math helpers (derajat)
    private func rad(_ d: Double) -> Double { d * .pi / 180 }
    private func deg(_ r: Double) -> Double { r * 180 / .pi }
    private func dsin(_ d: Double) -> Double { sin(rad(d)) }
    private func dcos(_ d: Double) -> Double { cos(rad(d)) }
    private func dtan(_ d: Double) -> Double { tan(rad(d)) }
    private func darcsin(_ x: Double) -> Double { deg(asin(x)) }
    private func darccos(_ x: Double) -> Double { deg(acos(x)) }
    private func darctan2(_ y: Double, _ x: Double) -> Double { deg(atan2(y, x)) }
    private func darccot(_ x: Double) -> Double { deg(atan(1 / x)) }
    private func fix(_ a: Double, _ b: Double) -> Double {
        let r = a - b * floor(a / b)
        return r < 0 ? r + b : r
    }

    private func sunPosition(_ jd: Double) -> (decl: Double, eqt: Double) {
        let D = jd - 2451545.0
        let g = fix(357.529 + 0.98560028 * D, 360)
        let q = fix(280.459 + 0.98564736 * D, 360)
        let L = fix(q + 1.915 * dsin(g) + 0.020 * dsin(2 * g), 360)
        let e = 23.439 - 0.00000036 * D
        let RA = darctan2(dcos(e) * dsin(L), dcos(L)) / 15
        let eqt = q / 15 - fix(RA, 24)
        let decl = darcsin(dsin(e) * dsin(L))
        return (decl, eqt)
    }

    private func julian(_ year: Int, _ month: Int, _ day: Int) -> Double {
        var y = year, m = month
        if m <= 2 { y -= 1; m += 12 }
        let A = floor(Double(y) / 100)
        let B = 2 - A + floor(A / 4)
        return floor(365.25 * Double(y + 4716)) + floor(30.6001 * Double(m + 1)) + Double(day) + B - 1524.5
    }

    var timeZone: TimeZone { TimeZone(secondsFromGMT: Int(tz * 3600)) ?? .current }

    func times(for date: Date) -> [(PrayerName, Date)] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        guard let y = c.year, let m = c.month, let d = c.day else { return [] }
        let jDate = julian(y, m, d) - lon / (15 * 24)

        func midDay(_ t: Double) -> Double {
            fix(12 - sunPosition(jDate + t / 24).eqt, 24)
        }
        func angleTime(_ angle: Double, _ t: Double, ccw: Bool = false) -> Double {
            let decl = sunPosition(jDate + t / 24).decl
            let noon = midDay(t)
            let x = (-dsin(angle) - dsin(decl) * dsin(lat)) / (dcos(decl) * dcos(lat))
            let h = darccos(max(-1, min(1, x))) / 15
            return noon + (ccw ? -h : h)
        }
        func asr(_ factor: Double, _ t: Double) -> Double {
            let decl = sunPosition(jDate + t / 24).decl
            let angle = -darccot(factor + dtan(abs(lat - decl)))
            return angleTime(angle, t)
        }

        let raw: [(PrayerName, Double)] = [
            (.subuh, angleTime(fajrAngle, 5, ccw: true)),
            (.terbit, angleTime(0.833, 6, ccw: true)),
            (.dzuhur, midDay(12)),
            (.ashar, asr(1, 13)),
            (.maghrib, angleTime(0.833, 18)),
            (.isya, angleTime(ishaAngle, 18)),
        ]

        let start = cal.startOfDay(for: date)
        return raw.map { name, hours in
            let offsetMin = name == .terbit ? -Double(ihtiyat) : Double(ihtiyat)
            let local = hours + tz - lon / 15 + offsetMin / 60
            let t = start.addingTimeInterval(local * 3600).timeIntervalSinceReferenceDate
            return (name, Date(timeIntervalSinceReferenceDate: (t / 60).rounded() * 60))
        }
    }
}
