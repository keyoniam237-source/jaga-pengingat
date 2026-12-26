import SwiftUI
import AppKit

// Peragaan gerakan gym di halaman biasa. Gambar garis: Workout Guide (Bryl Lim) dan Everkinetic, CC BY-SA 4.0, diubah.

/// Dua pose satu gerakan, dibaca dari data yang sama dengan layar bola.
final class PoseGerak {
    let awal: Path, akhir: Path, batas: CGRect
    fileprivate var jadi: [String: Gambar] = [:]
    private static let simpan = NSCache<NSString, PoseGerak>()

    static func ambil(_ slug: String) -> PoseGerak? {
        if let p = simpan.object(forKey: slug as NSString) { return p }
        let dir = WidgetAssets.directory.map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL
        guard let u = dir?.appendingPathComponent("jarvis/gerakan/\(slug).js"), let s = try? String(contentsOf: u, encoding: .utf8) else { return nil }
        let b = s.components(separatedBy: "\"")   // Gerakan.isi("slug","akhir","awal")
        guard b.count >= 7 else { return nil }
        let p = PoseGerak(akhir: urai(b[3]), awal: urai(b[5])); simpan.setObject(p, forKey: slug as NSString); return p
    }
    private init(akhir: Path, awal: Path) { self.akhir = akhir; self.awal = awal; batas = akhir.boundingRect.union(awal.boundingRect) }

    /// Hanya M (mutlak), c, l (relatif), dan z; angka bulat.
    static func urai(_ s: String) -> Path {
        var p = Path(), x = 0.0, y = 0.0, k: UInt8 = 0, a: [Double] = [], n = 0.0, neg = false, ada = false
        func pakai() {
            if k == 77, a.count == 2 { x = a[0]; y = a[1]; p.move(to: CGPoint(x: x, y: y)); a.removeAll(keepingCapacity: true) }
            else if k == 108, a.count == 2 { x += a[0]; y += a[1]; p.addLine(to: CGPoint(x: x, y: y)); a.removeAll(keepingCapacity: true) }
            else if k == 99, a.count == 6 {
                p.addCurve(to: CGPoint(x: x + a[4], y: y + a[5]), control1: CGPoint(x: x + a[0], y: y + a[1]), control2: CGPoint(x: x + a[2], y: y + a[3]))
                x += a[4]; y += a[5]; a.removeAll(keepingCapacity: true)
            }
        }
        func angka() { if ada { a.append(neg ? -n : n); n = 0; neg = false; ada = false; pakai() } }
        for c in s.utf8 {
            switch c {
            case 48...57: n = n * 10 + Double(c - 48); ada = true
            case 45: angka(); neg = true
            case 77, 99, 108: angka(); k = c
            case 122: angka(); p.closeSubpath()
            default: angka()
            }
        }
        angka(); return p
    }

    /// 0 = posisi awal, 1 = posisi akhir. Naik cepat, kembali pelan.
    static let putar = 4.6
    static func tahap(_ w: Double) -> (Double, String) {
        let t = w.truncatingRemainder(dividingBy: putar)
        func e(_ v: Double) -> Double { let v = min(1, max(0, v)); return v < 0.5 ? 4 * v * v * v : 1 - pow(-2 * v + 2, 3) / 2 }
        return t < 0.7 ? (0, "Posisi awal") : t < 1.5 ? (e((t - 0.7) / 0.8), "Lakukan") : t < 2.4 ? (1, "Posisi akhir") : t < 4 ? (1 - e((t - 2.4) / 1.6), "Kembali pelan") : (0, "Posisi awal")
    }
}

struct HologramGerak: View {
    let slug: String
    var gerak = false
    var besar = false
    @Environment(\.accessibilityReduceMotion) private var tenang

    var body: some View {
        GeometryReader { r in
            if let g = PoseGerak.ambil(slug)?.gambar(r.size, besar: besar) {
                if gerak && !tenang { TimelineView(.animation(minimumInterval: 1 / 30)) { c in susun(g, r.size, c.date.timeIntervalSinceReferenceDate) } } else { susun(g, r.size, 2) }
            }
        }
        .accessibilityHidden(true)
    }
    private func susun(_ g: PoseGerak.Gambar, _ uk: CGSize, _ t: Double) -> some View {
        let m = PoseGerak.tahap(t).0, dasar = besar ? 0.09 : 0
        return ZStack(alignment: .top) {
            if let a = g.alas { Image(nsImage: a) }
            Image(nsImage: g.awal).opacity(dasar + (1 - dasar) * pow(1 - m, 1.4))
            Image(nsImage: g.akhir).opacity(dasar + (1 - dasar) * pow(m, 1.4))
            if besar && JagaTheme.jarvis { Rectangle().fill(Color.cahaya.opacity(0.45)).frame(width: uk.width * 0.88, height: 1).offset(y: uk.height * 0.93 * (0.5 + 0.5 * sin(t * 1.1))) }
        }
        .frame(width: uk.width, height: uk.height, alignment: .top)
    }
}

extension PoseGerak {
    final class Gambar { let awal: NSImage, akhir: NSImage, alas: NSImage?; init(_ a: NSImage, _ b: NSImage, _ c: NSImage?) { awal = a; akhir = b; alas = c } }

    /// Tiap pose digambar sekali dengan Core Graphics (tanpa kartu grafis), sesudah itu tinggal ditumpuk.
    func gambar(_ uk: CGSize, besar: Bool) -> Gambar? {
        guard uk.width > 4, uk.height > 4, batas.width > 1, batas.height > 1 else { return nil }
        let jv = JagaTheme.jarvis, kunci = "\(Int(uk.width))x\(Int(uk.height)) \(besar) \(jv)"
        if let g = jadi[kunci] { return g }
        let bawah = uk.height * (besar ? 0.93 : 0.97), z = min(uk.width * 0.92 / batas.width, bawah * 0.96 / batas.height)
        let biru = CGColor(red: 0.56, green: 0.89, blue: 1, alpha: 1), warna = jv ? biru : NSColor.labelColor.cgColor
        func kanvas(_ isi: (CGContext) -> Void) -> NSImage? {
            let s: CGFloat = 2
            guard let c = CGContext(data: nil, width: Int(uk.width * s), height: Int(uk.height * s), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            c.scaleBy(x: s, y: s); c.translateBy(x: 0, y: uk.height); c.scaleBy(x: 1, y: -1); isi(c)
            return c.makeImage().map { NSImage(cgImage: $0, size: uk) }
        }
        func pose(_ p: Path) -> NSImage? {
            kanvas { c in
                var t = CGAffineTransform(translationX: uk.width / 2 - batas.midX * z, y: bawah - batas.maxY * z).scaledBy(x: z, y: z)
                guard let q = p.cgPath.copy(using: &t) else { return }
                c.setFillColor(warna)
                if besar && jv { c.setShadow(offset: .zero, blur: 22, color: biru.copy(alpha: 0.9)) }
                c.addPath(q); c.fillPath(using: .evenOdd)
            }
        }
        guard let a = pose(awal), let b = pose(akhir) else { return nil }
        let alas = besar && jv ? kanvas { c in
            let w = uk.width
            c.saveGState(); c.move(to: CGPoint(x: w * 0.04, y: bawah)); c.addLine(to: .zero); c.addLine(to: CGPoint(x: w, y: 0)); c.addLine(to: CGPoint(x: w * 0.96, y: bawah)); c.closePath(); c.clip()
            if let g = CGGradient(colorsSpace: nil, colors: [biru.copy(alpha: 0)!, biru.copy(alpha: 0.17)!] as CFArray, locations: [0, 1]) { c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: bawah), options: []) }
            c.restoreGState()
            for (r, o) in [(0.46, 0.5), (0.38, 0.22), (0.495, 0.15)] { c.setStrokeColor(biru.copy(alpha: o)!); c.setLineWidth(1.2); c.strokeEllipse(in: CGRect(x: w * (0.5 - r), y: bawah - w * r * 0.13, width: w * r * 2, height: w * r * 0.26)) }
        } : nil
        let g = Gambar(a, b, alas); if jadi.count > 6 { jadi.removeAll() }; jadi[kunci] = g; return g
    }
}

/// Deretan gambar kecil di kartu latihan.
struct DeretGerakan: View {
    let ex: [GymExercise]
    var ukuran: CGFloat = 70
    let buka: () -> Void
    var body: some View {
        let g = ex.flatMap { e in Gerakan.cari(e.name) }
        if !g.isEmpty {
            HStack(spacing: 10) {
                ForEach(Array(g.prefix(8).enumerated()), id: \.offset) { _, x in
                    Button(action: buka) {
                        HologramGerak(slug: x.slug).frame(width: ukuran, height: ukuran).padding(6)
                            .background(Color.cahaya.opacity(JagaTheme.jarvis ? 0.05 : 0)).overlay(RoundedRectangle(cornerRadius: .sudut(10)).stroke(Color.cahaya.opacity(0.22)))
                    }
                    .buttonStyle(.plain).help(x.nama).accessibilityLabel("Contoh \(x.nama)")
                }
            }
        }
    }
}

struct PeragaanSheet: View {
    let judul: String
    let isi: [GymExercise]
    let tutup: () -> Void
    @State private var ke = 0
    private struct Baris { var nama: String; var takaran: String; var g: Gerakan }
    private var baris: [Baris] {
        (AppCommand.kartuGerakan(judul, "", isi)?.baris ?? []).compactMap { b in Gerakan.semua.first { $0.slug == b[3] }.map { Baris(nama: b[0], takaran: b[1], g: $0) } }
    }
    var body: some View {
        let b = baris, i = min(ke, max(0, b.count - 1))
        VStack(alignment: .leading, spacing: 14) {
            HStack { Text(judul).font(Font.j(.title)); Spacer(); Button("Tutup", action: tutup).keyboardShortcut(.cancelAction) }
            if b.isEmpty { Text("Belum ada contoh gambar untuk gerakan di program ini.").foregroundColor(.redup) } else {
                HStack(alignment: .top, spacing: 26) {
                    ZStack(alignment: .topLeading) {
                        HologramGerak(slug: b[i].g.slug, gerak: true, besar: true).id(b[i].g.slug)
                        TimelineView(.periodic(from: .now, by: 0.1)) { c in Text(PoseGerak.tahap(c.date.timeIntervalSinceReferenceDate).1).font(Font.j(.callout)).foregroundColor(.emasJ) }.padding(12)
                    }
                    .frame(width: 430, height: 430)
                    .overlay(RoundedRectangle(cornerRadius: .sudut(14)).stroke(Color.cahaya.opacity(0.22)))
                    VStack(alignment: .leading, spacing: 10) {
                        Text(b[i].nama).font(.jaga(size: 28)).fixedSize(horizontal: false, vertical: true)
                        if !b[i].takaran.isEmpty { Text(b[i].takaran).font(.jaga(size: 20)).foregroundColor(.emasJ) }
                        Text("Otot \(b[i].g.otot)\(b[i].g.ototLain.isEmpty ? "" : ", dibantu \(b[i].g.ototLain)"). Alat: \(b[i].g.alat).").font(Font.j(.callout)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true)
                        ForEach(Array(zip(["Mulai", "Gerakkan", "Jaga"], b[i].g.petunjuk)), id: \.0) { j, t in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(j).font(Font.j(.caption)).foregroundColor(j == "Jaga" ? .emasJ : .cahaya)
                                Text(t).font(Font.j(.body)).fixedSize(horizontal: false, vertical: true)
                            }.padding(.top, 4)
                        }
                        Spacer(minLength: 0)
                        HStack {
                            Button("Sebelumnya") { ke = (i - 1 + b.count) % b.count }.keyboardShortcut(.leftArrow, modifiers: [])
                            Button("Berikutnya") { ke = (i + 1) % b.count }.keyboardShortcut(.rightArrow, modifiers: [])
                            Text("\(i + 1) dari \(b.count)").font(Font.j(.caption)).foregroundColor(.redup)
                        }
                    }
                    .frame(width: 330, height: 430, alignment: .topLeading)
                }
                HStack(spacing: 8) {
                    ForEach(b.indices, id: \.self) { n in
                        Button { ke = n } label: {
                            HologramGerak(slug: b[n].g.slug).frame(width: 60, height: 60).padding(5).opacity(n == i ? 1 : 0.5)
                                .overlay(RoundedRectangle(cornerRadius: .sudut(8)).stroke(n == i ? Color.emasJ : Color.cahaya.opacity(0.2)))
                        }.buttonStyle(.plain).accessibilityLabel(b[n].nama)
                    }
                }
            }
            Text("Ilustrasi: Workout Guide (Bryl Lim) dan Everkinetic, CC BY-SA 4.0, diubah").font(Font.j(.caption2)).foregroundColor(.redup)
        }
        .padding(24)
        .background(JagaTheme.jarvis ? Color(red: 0.016, green: 0.029, blue: 0.045) : Color.clear)
    }
}
