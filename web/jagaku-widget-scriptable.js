// Jagaku — widget iPhone untuk Scriptable
// Ukuran kecil: waktu sholat. Sedang: sholat + pelajaran + tugas. Besar: semuanya.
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
  const agenda = (data.rem || []).filter(r => (r.d || []).includes(wd))
    .map(r => ({ t: new Date(now.getFullYear(), now.getMonth(), now.getDate(), r.h, r.m), ti: r.ti }))
    .filter(r => r.t > now).sort((a, b) => a.t - b.t);
  return { p, aktif, hari, next, idx, prev, periode, les, pel, agenda };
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

function bagianSholat(st, data, h, now, gaya, besar) {
  const kepala = st.addStack(); kepala.centerAlignContent();
  simbol(kepala, gaya.ikon, 11, gaya.aksen); kepala.addSpacer(5);
  teks(kepala, data.city || "Jagaku", 12, true);
  if (!h.aktif || !h.next) { st.addSpacer(6); teks(st, "Waktu sholat nonaktif", 12, false, REDUP); return; }
  st.addSpacer(besar ? 6 : 4);
  teks(st, h.next.n, besar ? 15 : 13, true, gaya.aksen);
  const tm = st.addDate(h.next.t);
  tm.applyTimerStyle();
  tm.font = Font.boldRoundedSystemFont(besar ? 30 : 24);
  tm.textColor = PUTIH;
  tm.minimumScaleFactor = 0.6;
  teks(st, "pukul " + jam(h.next.t) + " " + (data.zone || ""), 11, false, REDUP);
}

function barisSholat(st, h, now, gaya) {
  const row = st.addStack();
  h.hari.forEach((x, i) => {
    const c = row.addStack(); c.layoutVertically(); c.centerAlignContent();
    c.setPadding(3, 2, 3, 2); c.cornerRadius = 7;
    const isNext = i === h.idx;
    if (isNext) c.backgroundColor = gaya.aksen;
    const col = isNext ? new Color("#000000", 0.82) : (x.t <= now ? SAMAR : PUTIH);
    const a = c.addText(x.n === "Maghrib" ? "Magrib" : x.n); a.font = Font.semiboldSystemFont(8.5); a.textColor = col; a.lineLimit = 1; a.minimumScaleFactor = 0.7;
    const b = c.addText(jam(x.t)); b.font = isNext ? Font.boldMonospacedSystemFont(10) : Font.mediumMonospacedSystemFont(10); b.textColor = col; b.lineLimit = 1; b.minimumScaleFactor = 0.7;
    if (i < h.hari.length - 1) row.addSpacer();
  });
}

function kartuPelajaran(st, les) {
  const k = st.addStack(); k.layoutVertically(); k.setPadding(6, 8, 6, 8); k.cornerRadius = 10;
  k.backgroundColor = les.live ? new Color(les.c || "#2E7D50") : new Color("#000000", 0.22);
  teks(k, (les.live ? "● " : "") + les.jenis, 9.5, true, new Color("#FFFFFF", 0.9));
  teks(k, les.s, 13, true);
  const sub = (les.live ? "s/d " + jam(les.B) : jam(les.A)) + (les.g ? " · " + les.g : "");
  teks(k, sub, 10, false, new Color("#FFFFFF", 0.88));
  k.size = new Size(0, 0);
}

function daftarTugas(st, data, now, gaya, maks, img) {
  const hw = data.hw || [];
  const kepala = st.addStack(); kepala.centerAlignContent();
  if (img) { const im = kepala.addImage(img); im.imageSize = new Size(22, 22); kepala.addSpacer(5); }
  teks(kepala, hw.length ? hw.length + " tugas" : "Tugas beres!", 12.5, true);
  if (!hw.length) { st.addSpacer(3); teks(st, "Pak Jaga bangga. Waktunya istirahat.", 10.5, false, REDUP, 2); return; }
  const hariIni = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  for (const t of hw.slice(0, maks)) {
    st.addSpacer(4);
    const r = st.addStack(); r.centerAlignContent();
    const bar = r.addStack(); bar.size = new Size(3, 24); bar.cornerRadius = 1.5; bar.backgroundColor = new Color(t.c || "#4A5A70");
    r.addSpacer(6);
    const col = r.addStack(); col.layoutVertically();
    const atas = col.addStack();
    teks(atas, t.s, 11.5, true); atas.addSpacer();
    let label = "", warna = REDUP;
    if (t.due) {
      const p = t.due.split("-"), dd = new Date(+p[0], +p[1] - 1, +p[2]);
      const n = Math.round((dd - hariIni) / 864e5);
      if (n < 0) { label = "Lewat"; warna = MERAH; }
      else if (n === 0) { label = "Hari ini"; warna = MERAH; }
      else if (n === 1) { label = "Besok"; warna = MERAH; }
      else { label = n + " hari"; warna = n <= 3 ? gaya.aksen : REDUP; }
    }
    if (label) teks(atas, label, 9.5, true, warna);
    teks(col, (t.prio ? "Penting · " : "") + t.k + (t.ti ? " · " + t.ti : ""), 10, false, REDUP);
  }
}

async function buatWidget() {
  const fam = config.widgetFamily || "medium";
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
  const img = await gambar(!hw.length ? "maskot-selesai" : (hw.some(t => t.uj) ? "maskot-ujian" : "maskot-pr"));

  if (fam === "small") {
    bagianSholat(w, data, h, now, gaya, true);
    w.addSpacer();
    if (h.hari.length) barisSholat(w, h, now, gaya);
  } else if (fam === "large" || fam === "extraLarge") {
    bagianSholat(w, data, h, now, gaya, true);
    w.addSpacer(6);
    if (h.hari.length) barisSholat(w, h, now, gaya);
    w.addSpacer(10);
    if (h.les) { kartuPelajaran(w, h.les); w.addSpacer(6); }
    for (const a of h.agenda.slice(0, 3)) { const r = w.addStack(); teks(r, jam(a.t), 11, true); r.addSpacer(6); teks(r, a.ti, 11, false, new Color("#FFFFFF", 0.9)); w.addSpacer(2); }
    w.addSpacer(8);
    daftarTugas(w, data, now, gaya, 4, img);
    w.addSpacer();
  } else {
    const baris = w.addStack();
    const kiri = baris.addStack(); kiri.layoutVertically(); kiri.size = new Size(150, 0);
    bagianSholat(kiri, data, h, now, gaya, false);
    kiri.addSpacer(5);
    if (h.les) kartuPelajaran(kiri, h.les);
    kiri.addSpacer();
    baris.addSpacer(10);
    const kanan = baris.addStack(); kanan.layoutVertically();
    daftarTugas(kanan, data, now, gaya, 3, img);
    kanan.addSpacer();
  }

  // segarkan pada waktu penting berikutnya (sholat, pelajaran) atau 15 menit lagi
  let nextRefresh = new Date(now.getTime() + 15 * 60e3);
  const titik = [];
  if (h.next) titik.push(h.next.t);
  for (const l of h.pel) titik.push(l.A, l.B);
  for (const a of h.agenda) titik.push(a.t);
  for (const t of titik) if (t > now && t < nextRefresh) nextRefresh = new Date(t.getTime() + 5000);
  w.refreshAfterDate = nextRefresh;
  return w;
}

const widget = await buatWidget();
if (config.runsInWidget) {
  Script.setWidget(widget);
} else {
  await widget.presentMedium();
}
Script.complete();
