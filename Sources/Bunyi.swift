import AppKit

/// Efek suara mesin untuk panggilan, perpindahan layar, dan jawaban. Tidak ada suara orang.
enum Bunyi: String {
    case panggil, pindah, slide, selesai, proses, tutup, galat, klik, tek, kolom, hilang, air, kertas, burung

    static let kunci = "bunyi.efek", kunciVolume = "bunyi.volume"
    static var nyala: Bool { UserDefaults.standard.object(forKey: kunci) as? Bool ?? true }
    static var volume: Double { UserDefaults.standard.object(forKey: kunciVolume) as? Double ?? 0.6 }

    private static var simpanan: [String: NSSound] = [:]
    private static var terakhir = Date.distantPast
    private static var sedang: [NSSound] = []
    /// Kicau burung di layar utama waktu pagi dan sore
    static let kunciBurung = "bunyi.burung"
    static var burungNyala: Bool { UserDefaults.standard.object(forKey: kunciBurung) as? Bool ?? true }
    private static var kicau: NSSound?, kicauKe = Int.random(in: 0..<8)
    static func diamkanBurung() { kicau?.stop(); kicau = nil }
    private static func berkicau() {
        // mengalah pada azan, alarm, pengingat, dan saat kamu sedang bicara
        guard nyala, burungNyala, kicau?.isPlaying != true, !AppCommand.sedangBunyi(), VoiceAssistant.shared.phase == .idle else { return }
        kicauKe = (kicauKe + Int.random(in: 1...3)) % 8
        let dir = WidgetAssets.directory.map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL
        guard let u = dir?.appendingPathComponent("bunyi/burung/\(kicauKe + 1).m4a"), let s = NSSound(contentsOf: u, byReference: false) else { return }
        s.volume = Float(min(1, max(0, volume)) * 0.55); s.play(); kicau = s
    }

    func main(paksa: Bool = false) {
        DispatchQueue.main.async {
            guard Self.nyala || paksa else { return }
            if self == .burung { Self.berkicau(); return }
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
