import SwiftUI

/// Di baris jadwal: gelas yang terisi untuk minum air, atau centang untuk kegiatan lain. Hanya untuk jadwal hari ini.
struct TombolMisi: View {
    let r: Reminder
    @ObservedObject private var store = Store.shared
    @State private var n = 0
    var body: some View {
        let now = Date(), _ = n, c = store.config, id = r.gymPlan.map { "gym-" + $0.lowercased() } ?? r.id.uuidString.lowercased()
        Group {
            if let b = Misi.daftar(c, now).first(where: { $0.kunci == id }) {
                if b.jenis == "minum", let g = Misi.gelas(c, now).first(where: { $0.id == id }) {
                    Button { bunyi(!g.penuh); Misi.isiPenuh(r, now) } label: {
                        HStack(spacing: 9) {
                            Text("\(g.isi) / \(g.target) ml").font(.jaga(size: 12.5)).foregroundColor(g.penuh ? .emasJ : .redup)
                            GelasMini(isi: Double(g.isi) / Double(g.target)).frame(width: 30, height: 40)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).help(g.penuh ? "Kosongkan lagi" : "Klik kalau sudah diminum")
                } else {
                    Button { bunyi(!b.selesai); if b.selesai { Misi.tandai(id, false, now) } else { Misi.beres(id, c, now) } } label: {
                        HStack(spacing: 8) {
                            if b.selesai { Text("Misi selesai").font(.jaga(size: 12.5)).foregroundColor(.emasJ) }
                            ZStack {
                                SegiEnam().fill(Color.emasJ.opacity(b.selesai ? 0.18 : 0))
                                SegiEnam().stroke(b.selesai ? Color.emasJ : Color.cahaya.opacity(0.5), lineWidth: 1.4)
                                if b.selesai { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundColor(.emasJ) }
                            }.frame(width: 26, height: 29)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).help(b.selesai ? "Lepas centang" : "Centang kalau sudah dilakukan")
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Misi.perubahan)) { _ in withAnimation(.easeOut(duration: 0.5)) { n += 1 } }
    }
    private func bunyi(_ selesai: Bool) { (selesai ? Bunyi.selesai : .klik).main() }
}

struct SegiEnam: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(); let q = r.height * 0.27
        p.move(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + q)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - q))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY - q)); p.addLine(to: CGPoint(x: r.minX, y: r.minY + q)); p.closeSubpath(); return p
    }
}

/// Gelas kecil; tinggi airnya sesuai persentase.
struct GelasMini: View {
    var isi: Double
    private struct Badan: Shape {
        func path(in r: CGRect) -> Path { var p = Path(); let m = r.width * 0.14; p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + m, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX - m, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); return p }
    }
    var body: some View {
        let penuh = isi >= 0.995, w: Color = penuh ? .emasJ : .cahaya
        GeometryReader { g in
            ZStack(alignment: .bottom) {
                LinearGradient(colors: [Color(red: 0.42, green: 0.86, blue: 1), Color(red: 0.09, green: 0.34, blue: 0.62)], startPoint: .top, endPoint: .bottom)
                    .frame(height: g.size.height * 0.92 * CGFloat(min(1, max(0, isi)))).opacity(0.85)
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .bottom).clipShape(Badan())
            Badan().stroke(w, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            if penuh { Image(systemName: "checkmark").font(.system(size: g.size.width * 0.4, weight: .bold)).foregroundColor(.white).frame(width: g.size.width, height: g.size.height) }
        }
    }
}
