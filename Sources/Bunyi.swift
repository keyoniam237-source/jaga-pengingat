import AppKit

/// Efek suara mesin untuk panggilan, perpindahan layar, dan jawaban. Tidak ada suara orang.
enum Bunyi: String {
    case panggil, pindah, slide, selesai, proses, tutup, galat, klik, tek, kolom, hilang, air, kertas

    static let kunci = "bunyi.efek", kunciVolume = "bunyi.volume"
    static var nyala: Bool { UserDefaults.standard.object(forKey: kunci) as? Bool ?? true }
    static var volume: Double { UserDefaults.standard.object(forKey: kunciVolume) as? Double ?? 0.6 }

    private static var simpanan: [String: NSSound] = [:]
    private static var terakhir = Date.distantPast
    private static var sedang: [NSSound] = []

    func main(paksa: Bool = false) {
        DispatchQueue.main.async {
            guard Self.nyala || paksa else { return }
            // satu kejadian = satu bunyi: desis pindah layar mengalah pada bunyi yang lebih penting
            if self == .pindah || self == .klik, Date().timeIntervalSince(Self.terakhir) < 0.35 { return }
            if Self.simpanan[self.rawValue] == nil {
                let dir = WidgetAssets.directory.map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL
                guard let u = dir?.appendingPathComponent("bunyi/\(self.rawValue).wav"), let s = NSSound(contentsOf: u, byReference: false) else { return }
                Self.simpanan[self.rawValue] = s
            }
            guard let s = Self.simpanan[self.rawValue]?.copy() as? NSSound else { return }
            let halus = self == .tek || self == .kolom || self == .hilang || self == .air || self == .kertas   // bunyi detail, tidak menahan bunyi lain
            if !halus { Self.terakhir = Date() }
            s.volume = Float(min(1, max(0, Self.volume)) * (halus && self != .air && self != .kertas ? 0.7 : 1))
            Self.sedang.removeAll { !$0.isPlaying }
            Self.sedang.append(s)
            s.play()
        }
    }
}
