// Jagaku — widget iPhone untuk Scriptable
// Kecil: waktu sholat + Mr Jaga. Sedang: sholat, kegiatan, gym & tugas. Besar: lengkap (sholat, kegiatan/kerja, gym, agenda, tugas, to-do).
// Kode widget di bawah ini pribadi: jangan dibagikan. Ganti kode di aplikasi Jagaku (Akun) kalau bocor.
const KODE = "__KODE_WIDGET__";

const SB = "https://flwajaadllviewenerya.supabase.co";
const ANON = "__ANON_KEY__";
const SITUS = "https://jagapatner.my.id/pengingat/";

const fm = FileManager.local();
const dir = fm.documentsDirectory();
const CACHE = fm.joinPath(dir, "jagaku-widget.json");
let pesanGalat = "";

async function ambilData() {
  try {
    const r = new Request(SB + "/rest/v1/rpc/pr_widget_get");
    r.method = "POST";
    r.headers = { apikey: ANON, Authorization: "Bearer " + ANON, "Content-Type": "application/json" };
    r.body = JSON.stringify({ p_token: KODE });
    r.timeoutInterval = 12;
    const j = await r.loadJSON();
    if (j && j.ok && j.data) { fm.writeString(CACHE, JSON.stringify(j.data)); return j.data; }
    if (j && j.error) pesanGalat = j.error;
  } catch (e) { }
  if (fm.fileExists(CACHE)) { try { return JSON.parse(fm.readString(CACHE)); } catch (e) { } }
  return null;
}

async function gambar(nama) {
  const f = fm.joinPath(dir, "jagaku-" + nama + ".png");
  if (fm.fileExists(f)) return fm.readImage(f);
  try { const img = await new Request(SITUS + nama + ".png").loadImage(); fm.writeImage(f, img); return img; } catch (e) { return null; }
}

// ---------- waktu sholat (Kemenag, sama dengan aplikasi Jagaku) ----------
function waktuSholat(date, p) {
  const r = Math.PI / 180, dsin = d => Math.sin(d * r), dcos = d => Math.cos(d * r);
  const fix = (a, b) => { a = a - b * Math.floor(a / b); return a < 0 ? a + b : a; };
  let y = date.getFullYear(), m = date.getMonth() + 1; const d = date.getDate();
  if (m <= 2) { y -= 1; m += 12; }
  const A = Math.floor(y / 100), B = 2 - A + Math.floor(A / 4);
  const jDate = Math.floor(365.25 * (y + 4716)) + Math.floor(30.6001 * (m + 1)) + d + B - 1524.5 - p.longitude / (15 * 24);
  const sun = jd => { const D = jd - 2451545, g = fix(357.529 + .98560028 * D, 360), q = fix(280.459 + .98564736 * D, 360), L = fix(q + 1.915 * dsin(g) + .02 * dsin(2 * g), 360), e = 23.439 - .00000036 * D, RA = Math.atan2(dcos(e) * dsin(L), dcos(L)) / r / 15; return { decl: Math.asin(dsin(e) * dsin(L)) / r, eqt: q / 15 - fix(RA, 24) }; };
  const mid = t => fix(12 - sun(jDate + t / 24).eqt, 24);
  const ang = (a, t, ccw) => { const dc = sun(jDate + t / 24).decl, x = (-dsin(a) - dsin(dc) * dsin(p.latitude)) / (dcos(dc) * dcos(p.latitude)); const h = Math.acos(Math.max(-1, Math.min(1, x))) / r / 15; return mid(t) + (ccw ? -h : h); };
  const asr = t => { const dc = sun(jDate + t / 24).decl; return ang(-Math.atan(1 / (1 + Math.tan(Math.abs(p.latitude - dc) * r))) / r, t); };
  const raw = [["Subuh", ang(p.fajrAngle, 5, true)], ["Dzuhur", mid(12)], ["Ashar", asr(13)], ["Maghrib", ang(.833, 18)], ["Isya", ang(p.ishaAngle, 18)]];
  const start = Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) - p.timezone * 3600e3;
  return raw.map(([n, h]) => {
    const t = start + (h + p.timezone - p.longitude / 15 + p.ihtiyat / 60) * 3600e3;
    const nm = (n === "Dzuhur" && date.getDay() === 5) ? "Jumat" : n;
    return { n: nm, t: new Date(Math.round(t / 60000) * 60000) };
  });
}

// ---------- bantuan ----------
const pad = n => String(n).padStart(2, "0");
const jam = d => pad(d.getHours()) + ":" + pad(d.getMinutes());
const besok = d => new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1, 12);
function keTanggal(hari, hhmm) {
  const p = String(hhmm || "").split(":");
  return new Date(hari.getFullYear(), hari.getMonth(), hari.getDate(), +p[0] || 0, +p[1] || 0);
}
const PAL = {
  1: ["#2B4A9C", "#5FA8E0", "#FFE08A", "sunrise.fill"],
  2: ["#1667C4", "#38A5E6", "#FFE08A", "sun.max.fill"],
  3: ["#1D5F7A", "#C98A3A", "#FFE08A", "sun.haze.fill"],
  4: ["#7A2F6B", "#E0703F", "#FFE08A", "sunset.fill"],
  0: ["#0D1636", "#2A2F6B", "#F5C96A", "moon.stars.fill"]
};
const PUTIH = Color.white(), REDUP = new Color("#FFFFFF", 0.72), SAMAR = new Color("#FFFFFF", 0.5), MERAH = new Color("#FF9E8C");

function teks(stack, s, ukuran, tebal, warna, baris) {
  const t = stack.addText(String(s));
  t.font = tebal ? Font.boldSystemFont(ukuran) : Font.systemFont(ukuran);
  t.textColor = warna || PUTIH;
  t.lineLimit = baris || 1;
  return t;
}
function simbol(stack, nama, ukuran, warna) {
  const s = SFSymbol.named(nama);
  if (!s) return;
  s.applyFont(Font.boldSystemFont(ukuran));
  const im = stack.addImage(s.image);
  im.imageSize = new Size(ukuran + 2, ukuran + 2);
  im.tintColor = warna;
}

// ---------- isi ----------
function hitung(data, now) {
  const p = data.pz || {};
  const aktif = p.enabled !== false && typeof p.latitude === "number";
  const hari = aktif ? waktuSholat(now, p) : [];
  const esok = aktif ? waktuSholat(besok(now), p) : [];
  let next = hari.find(x => x.t > now), idx = hari.findIndex(x => x.t > now);
  let prev = hari.filter(x => x.t <= now).pop();
  if (!next && esok.length) { next = esok[0]; idx = -1; }
  if (!prev && next) prev = { t: new Date(next.t - 6 * 3600e3) };
  const periode = aktif ? hari.filter(x => x.t <= now).length : 2;

  const wd = now.getDay() + 1;
  const pel = ((data.wk || {})[wd] || []).map(l => ({ ...l, A: keTanggal(now, l.a), B: keTanggal(now, l.b) })).sort((a, b) => a.A - b.A);
  let les = null;
  const live = pel.find(l => l.A <= now && now < l.B);
  if (live) les = { ...live, jenis: live.w ? "Sedang berlangsung" : "Sedang belajar", live: true };
  else {
    const nx = pel.find(l => l.A > now);
    if (nx) les = { ...nx, jenis: nx.w ? "Kegiatan berikutnya" : "Pelajaran berikutnya" };
    else {
      const bwd = wd % 7 + 1, bp = ((data.wk || {})[bwd] || []).slice().sort((a, b) => String(a.a).localeCompare(String(b.a)));
      if (bp.length) les = { ...bp[0], A: keTanggal(besok(now), bp[0].a), B: keTanggal(besok(now), bp[0].b), jenis: bp[0].w ? "Besok, kegiatan pertama" : "Besok, pelajaran pertama" };
    }
  }
  const agenda = (data.rem || []).filter(r => (r.d || []).includes(wd) && !r.gy)
    .map(r => ({ t: new Date(now.getFullYear(), now.getMonth(), now.getDate(), r.h, r.m), ti: r.ti }))
    .filter(r => r.t > now).sort((a, b) => a.t - b.t);
  const tk = now.getFullYear() + "-" + pad(now.getMonth() + 1) + "-" + pad(now.getDate());
  const gym = (data.gym || []).filter(g => (g.d || []).includes(wd))
    .map(g => ({ ...g, T: new Date(now.getFullYear(), now.getMonth(), now.getDate(), g.h, g.m), done: (data.gd || []).includes(g.id + "@" + tk) }))
    .sort((a, b) => a.T - b.T);
  return { p, aktif, hari, next, idx, prev, periode, les, pel, agenda, gym };
}

function latar(w, periode) {
  const c = PAL[periode] || PAL[0];
  const g = new LinearGradient();
  g.colors = [new Color(c[0]), new Color(c[1])];
  g.locations = [0, 1];
  g.startPoint = new Point(0, 0);
  g.endPoint = new Point(1, 1);
  w.backgroundGradient = g;
  return { aksen: new Color(c[2]), ikon: c[3] };
}

const salam = now => { const h = now.getHours(); return h < 11 ? "Selamat pagi" : h < 15 ? "Selamat siang" : h < 18 ? "Selamat sore" : "Selamat malam"; };
const tanggal = now => now.toLocaleDateString("id-ID", { weekday: "long", day: "numeric", month: "long" });

function bagianSholat(st, data, h, now, gaya, besar, img) {
  const kepala = st.addStack(); kepala.centerAlignContent();
  simbol(kepala, gaya.ikon, 11, gaya.aksen); kepala.addSpacer(5);
  teks(kepala, data.city || "Jagaku", 12, true);
  if (img) { kepala.addSpacer(); const im = kepala.addImage(img); im.imageSize = new Size(besar ? 30 : 26, besar ? 30 : 26); }
  if (!h.aktif || !h.next) { st.addSpacer(6); teks(st, "Waktu sholat nonaktif", 12, false, REDUP); return; }
  st.addSpacer(img ? 0 : (besar ? 6 : 4));
  teks(st, h.next.n, besar ? 15 : 13, true, gaya.aksen);
  const tm = st.addDate(h.next.t);
  tm.applyTimerStyle();
  tm.font = Font.boldRoundedSystemFont(besar ? 28 : 24);
  tm.textColor = PUTIH;
  tm.minimumScaleFactor = 0.6;
  tm.lineLimit = 1;
  teks(st, "pukul " + jam(h.next.t) + " " + (data.zone || ""), 11, false, REDUP);
}

const SINGKAT = { Subuh: "Sbh", Dzuhur: "Dzr", Jumat: "Jum", Ashar: "Asr", Maghrib: "Mgr", Isya: "Isy" };
function barisSholat(st, h, now, gaya, ringkas) {
  const row = st.addStack();
  h.hari.forEach((x, i) => {
    const c = row.addStack(); c.layoutVertically(); c.centerAlignContent();
    c.setPadding(2, ringkas ? 1 : 3, 2, ringkas ? 1 : 3); c.cornerRadius = 6;
    const isNext = i === h.idx;
    if (isNext) c.backgroundColor = gaya.aksen;
    const col = isNext ? new Color("#000000", 0.82) : (x.t <= now ? SAMAR : PUTIH);
    const a = c.addText(ringkas ? (SINGKAT[x.n] || x.n.slice(0, 3)) : (x.n === "Maghrib" ? "Magrib" : x.n)); a.font = Font.semiboldSystemFont(ringkas ? 8 : 9); a.textColor = col; a.lineLimit = 1; a.minimumScaleFactor = 0.6;
    const b = c.addText(jam(x.t)); b.font = isNext ? Font.boldMonospacedSystemFont(ringkas ? 9 : 10.5) : Font.mediumMonospacedSystemFont(ringkas ? 9 : 10.5); b.textColor = col; b.lineLimit = 1; b.minimumScaleFactor = 0.6;
    if (i < h.hari.length - 1) row.addSpacer();
  });
}

function kartuPelajaran(st, les, kecil) {
  const k = st.addStack(); k.layoutVertically(); k.setPadding(5, 8, 5, 8); k.cornerRadius = 10;
  k.backgroundColor = les.live ? new Color(les.c || "#2E7D50") : new Color("#000000", 0.22);
  teks(k, (les.live ? "● " : "") + les.jenis, 9, true, new Color("#FFFFFF", 0.9));
  teks(k, les.s, kecil ? 12 : 13, true);
  const sub = (les.live ? "s/d " + jam(les.B) : jam(les.A)) + (les.g ? " · " + les.g : "");
  teks(k, sub, 10, false, new Color("#FFFFFF", 0.88));
}

function kartuGym(st, h, now, kecil) {
  const g = h.gym.find(x => !x.done) || h.gym[0];
  const k = st.addStack(); k.layoutVertically(); k.setPadding(5, 8, 5, 8); k.cornerRadius = 10;
  k.backgroundColor = new Color("#000000", 0.22);
  const a = k.addStack(); a.centerAlignContent();
  simbol(a, "figure.strengthtraining.traditional", 10, new Color("#9CF0B8")); a.addSpacer(4);
  if (!g) { teks(a, "Gym: hari istirahat", 10.5, true, new Color("#FFFFFF", 0.9)); return; }
  teks(a, g.done ? "Gym selesai ✓" : (g.T > now ? "Gym " + jam(g.T) : "Gym hari ini"), 10, true, g.done ? new Color("#9CF0B8") : new Color("#FFFFFF", 0.9));
  teks(k, g.n + (g.c ? " · " + g.c + " gerakan" : ""), kecil ? 11.5 : 12.5, true);
  if (!kecil && g.ex) teks(k, g.ex, 9.5, false, REDUP);
}

function sisaHari(due, now) {
  if (!due) return ["", REDUP];
  const p = due.split("-"), dd = new Date(+p[0], +p[1] - 1, +p[2]), hariIni = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const n = Math.round((dd - hariIni) / 864e5);
  if (n < 0) return ["Lewat", MERAH];
  if (n === 0) return ["Hari ini", MERAH];
  if (n === 1) return ["Besok", MERAH];
  return [n + " hari", n <= 3 ? new Color("#FFE08A") : REDUP];
}

function daftarTugas(st, data, now, maks) {
  const hw = data.hw || [];
  if (!hw.length) { teks(st, "Tugas beres! Mr Jaga bangga.", 10.5, false, REDUP, 2); return; }
  for (const t of hw.slice(0, maks)) {
    const r = st.addStack(); r.centerAlignContent();
    const bar = r.addStack(); bar.size = new Size(3, 22); bar.cornerRadius = 1.5; bar.backgroundColor = new Color(t.c || "#4A5A70");
    r.addSpacer(6);
    const col = r.addStack(); col.layoutVertically();
    const atas = col.addStack();
    teks(atas, t.s, 11, true); atas.addSpacer(4);
    const [label, warna] = sisaHari(t.due, now);
    if (label) teks(atas, label, 9, true, warna);
    teks(col, (t.prio ? "Penting · " : "") + t.k + (t.ti ? " · " + t.ti : ""), 9.5, false, REDUP);
    st.addSpacer(3);
  }
}

function judul(st, ikon, s, warna) {
  const r = st.addStack(); r.centerAlignContent();
  simbol(r, ikon, 10, warna || new Color("#FFE08A")); r.addSpacer(4);
  teks(r, s, 10.5, true, new Color("#FFFFFF", 0.92));
  st.addSpacer(3);
}

async function buatWidget() {
  const fam = config.widgetFamily || "large";
  const w = new ListWidget();
  w.url = SITUS;
  w.setPadding(12, 12, 10, 12);
  const now = new Date();
  const data = await ambilData();
  if (!data) {
    latar(w, 2);
    teks(w, "Jagaku", 14, true);
    w.addSpacer(4);
    teks(w, pesanGalat || "Belum ada data. Buka Jagaku → Akun → Widget iPhone, lalu salin ulang kode widget.", 11, false, REDUP, 5);
    return w;
  }
  const h = hitung(data, now);
  const gaya = latar(w, h.periode);
  const hw = data.hw || [];
  // Mr Jaga berganti pose setiap kali widget diperbarui (iPhone tidak mengizinkan animasi bergerak di widget)
  const img = await gambar("mrjaga-" + ((now.getHours() * 7 + Math.floor(now.getMinutes() / 5)) % 6));
  const nama = (data.name || "").split(" ")[0];

  if (fam === "small") {
    bagianSholat(w, data, h, now, gaya, false, img);
    w.addSpacer();
    if (h.hari.length) barisSholat(w, h, now, gaya, true);
  } else if (fam === "medium") {
    const baris = w.addStack();
    const kiri = baris.addStack(); kiri.layoutVertically(); kiri.size = new Size(140, 0);
    bagianSholat(kiri, data, h, now, gaya, false, null);
    kiri.addSpacer();
    baris.addSpacer(10);
    const kanan = baris.addStack(); kanan.layoutVertically();
    const top = kanan.addStack(); top.centerAlignContent();
    if (img) { const im = top.addImage(img); im.imageSize = new Size(34, 34); top.addSpacer(4); }
    const tt = top.addStack(); tt.layoutVertically();
    teks(tt, salam(now) + (nama ? ", " + nama : ""), 11, true, PUTIH);
    teks(tt, (hw.length ? hw.length + " tugas" : "Tugas beres") + (data.tdN ? " · " + data.tdN + " to-do" : ""), 9.5, false, REDUP);
    kanan.addSpacer(4);
    if (h.les && (h.les.live || !h.gym.length)) kartuPelajaran(kanan, h.les, true); else kartuGym(kanan, h, now, true);
    kanan.addSpacer();
    w.addSpacer(6);
    if (h.hari.length) barisSholat(w, h, now, gaya, false);
  } else {
    // besar: lengkap
    const top = w.addStack(); top.centerAlignContent();
    if (img) { const im = top.addImage(img); im.imageSize = new Size(48, 48); top.addSpacer(8); }
    const tt = top.addStack(); tt.layoutVertically();
    teks(tt, salam(now) + (nama ? ", " + nama : ""), 14, true);
    teks(tt, tanggal(now) + (data.city ? " · " + data.city : ""), 10.5, false, REDUP);
    const ring = [hw.length ? hw.length + " tugas" : "tugas beres", data.tdN ? data.tdN + " to-do" : "", data.gw ? data.gw + " sesi gym/7 hari" : "", data.bw && data.bw.w ? data.bw.w.toString().replace(".", ",") + " kg" : ""].filter(Boolean).join(" · ");
    teks(tt, ring, 10, false, gaya.aksen);
    w.addSpacer(8);
    const ps = w.addStack(); ps.layoutVertically(); ps.setPadding(7, 9, 7, 9); ps.cornerRadius = 12; ps.backgroundColor = new Color("#000000", 0.18);
    if (h.aktif && h.next) {
      const r = ps.addStack(); r.centerAlignContent();
      simbol(r, gaya.ikon, 11, gaya.aksen); r.addSpacer(5);
      teks(r, h.next.n + " · " + jam(h.next.t), 12.5, true, gaya.aksen); r.addSpacer();
      const tm = r.addDate(h.next.t); tm.applyTimerStyle(); tm.font = Font.boldRoundedSystemFont(17); tm.textColor = PUTIH; tm.rightAlignText(); tm.lineLimit = 1;
      ps.addSpacer(5);
      barisSholat(ps, h, now, gaya, false);
    } else teks(ps, "Waktu sholat nonaktif", 11, false, REDUP);
    w.addSpacer(7);
    const dua = w.addStack();
    const k1 = dua.addStack(); k1.layoutVertically();
    if (h.les) kartuPelajaran(k1, h.les, true); else { judul(k1, "calendar", "Kegiatan"); teks(k1, "Tidak ada jadwal lagi", 10.5, false, REDUP); }
    dua.addSpacer(7);
    const k2 = dua.addStack(); k2.layoutVertically();
    kartuGym(k2, h, now, true);
    w.addSpacer(7);
    if (h.agenda.length) {
      judul(w, "alarm", "Agenda berikutnya");
      for (const a of h.agenda.slice(0, 2)) { const r = w.addStack(); teks(r, jam(a.t), 10.5, true); r.addSpacer(6); teks(r, a.ti, 10.5, false, new Color("#FFFFFF", 0.9)); w.addSpacer(1); }
      w.addSpacer(5);
    }
    const bawah = w.addStack();
    const kt = bawah.addStack(); kt.layoutVertically();
    judul(kt, "book.fill", hw.length ? "Tugas (" + hw.length + ")" : "Tugas");
    daftarTugas(kt, data, now, 3);
    kt.addSpacer();
    bawah.addSpacer(8);
    const kd = bawah.addStack(); kd.layoutVertically(); kd.size = new Size(118, 0);
    judul(kd, "checklist", data.tdN ? "To-do (" + data.tdN + ")" : "To-do", new Color("#9CF0B8"));
    const td = data.todos || [];
    if (!td.length) teks(kd, "Semua beres", 10, false, REDUP);
    for (const t of td.slice(0, 4)) { teks(kd, "○ " + t, 10, false, new Color("#FFFFFF", 0.9)); kd.addSpacer(2); }
    kd.addSpacer();
    w.addSpacer();
  }

  // segarkan pada waktu penting berikutnya (sholat, pelajaran, gym) atau 10 menit lagi
  let nextRefresh = new Date(now.getTime() + 10 * 60e3);
  const titik = [];
  if (h.next) titik.push(h.next.t);
  for (const l of h.pel) titik.push(l.A, l.B);
  for (const a of h.agenda) titik.push(a.t);
  for (const g of h.gym) titik.push(g.T);
  for (const t of titik) if (t > now && t < nextRefresh) nextRefresh = new Date(t.getTime() + 5000);
  w.refreshAfterDate = nextRefresh;
  return w;
}

const widget = await buatWidget();
if (config.runsInWidget) {
  Script.setWidget(widget);
} else {
  await widget.presentLarge();
}
Script.complete();
