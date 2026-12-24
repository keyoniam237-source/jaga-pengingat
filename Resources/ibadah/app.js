// Ibadah: Sunnah, Quran, Rekam. Dipakai di dalam aplikasi Jagaku untuk Mac, dan di Jagaku versi HP/web (Android, iPhone).
'use strict';
const APP = document.getElementById('app');
const MULAI = window.JAGAKU_MULAI || {};
const NATIVE = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.jagaku;
const WEB = !NATIVE;                                        // versi HP/web: tanpa jembatan aplikasi Mac
const DI_ANDROID = /JagakuAndroid/.test(navigator.userAgent); // di dalam aplikasi Jagaku Android
// Buka halaman ini di Chrome (host github.io diteruskan ke jagapatner.my.id, jadi keluar dari aplikasi Android)
const KE_CHROME = 'https://keyoniam237-source.github.io/jagapatner/pengingat/ibadah/#rekam';
const lokal = {
  get(k, d) { try { const v = localStorage.getItem(k); return v === null ? d : JSON.parse(v); } catch (e) { return d; } },
  set(k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch (e) {} }
};
const kirim = (o) => (NATIVE ? NATIVE.postMessage(o) : webKirim(o));
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const angka = (n) => String(n).replace(/\d/g, (d) => '٠١٢٣٤٥٦٧٨٩'[d]);
const batas = (x, a, b) => Math.max(a, Math.min(b, x));
const ikon = {
  kiri: '<svg aria-hidden="true" width="22" height="22" viewBox="0 0 24 24"><path d="M15 5l-7 7 7 7"/></svg>',
  kanan: '<svg aria-hidden="true" width="22" height="22" viewBox="0 0 24 24"><path d="M9 5l7 7-7 7"/></svg>',
  bel: '<svg aria-hidden="true" width="18" height="18" viewBox="0 0 24 24"><path d="M6 10a6 6 0 0112 0c0 6 2 7 2 7H4s2-1 2-7M10 20.5h4"/></svg>'
};

let tab = '', S = [], SEMUA = [], D = null, galat = '';
// sunnah khusus hari tertentu (Jumat, Senin/Kamis) hanya tampil di harinya
function saring() { const h = new Date().getDay(); S = SEMUA.filter((s) => !s.hari || s.hari.includes(h)).map((s) => Object.assign({}, s, { k: s.k.filter((k) => !k.hari || k.hari.includes(h)) })).filter((s) => s.k.length); }
let waktu = MULAI.waktu || {}, bel = MULAI.bel || (WEB ? lokal.get('jagaku-ibadah-bel', {}) : {}), ingatQuran = MULAI.ingatQuran !== false;

/* ---------- Sunnah ---------- */
const sun = { id: '', i: 0, dx: 18, bag: 0, jml: 1 };
const jam = (s) => waktu[s.id] || s.t;

/* ---------- Jadwalku: sunnah mengikuti jam bangun/tidur/kerja/pulang & waktu sholat di lokasi ---------- */
let jadwalku = MULAI.jadwalku || lokal.get('jagaku-ibadah-jadwalku', {}) || {};
let sholat = MULAI.sholat || null, kota = MULAI.kota || '';
const kemenit = (t) => { const m = /^(\d{1,2})[.:](\d{2})$/.exec(t || ''); return m ? (+m[1]) * 60 + (+m[2]) : null; };
const kejam = (x) => { x = ((Math.round(x) % 1440) + 1440) % 1440; return String(Math.floor(x / 60)).padStart(2, '0') + '.' + String(x % 60).padStart(2, '0'); };
function dataJagaku() { try { return JSON.parse(localStorage.getItem('jagaPengingat.v1') || 'null'); } catch (e) { return null; } }
// Ambil dari pengingat Jagaku berjudul "Bangun…", "Tidur…", "Mulai kerja…", "Pulang…"
function tebakan() {
  const d = dataJagaku(), out = {}; if (!d || !d.items) return out;
  for (const it of Object.values(d.items)) {
    if (!it || it.deleted || it.kind !== 'reminder' || !it.data || it.data.enabled === false || it.data.sunnah) continue;
    const t = String(it.data.title || '').toLowerCase(), j = kejam((+it.data.hour || 0) * 60 + (+it.data.minute || 0));
    if (!out.bangun && /bangun|wake/.test(t)) out.bangun = j;
    else if (!out.tidur && /tidur|sleep/.test(t) && !/siang/.test(t)) out.tidur = j;
    else if (!out.kerja && /mulai kerja|masuk kerja|kantor/.test(t)) out.kerja = j;
    else if (!out.pulang && /pulang/.test(t)) out.pulang = j;
  }
  return out;
}
// Waktu sholat untuk lokasi yang dipilih di Jagaku (Kemenag, sama dengan aplikasi Mac)
function waktuSholat(date) {
  const d0 = dataJagaku(), cf = Object.assign({ city: 'Jakarta', latitude: -6.2088, longitude: 106.8456, timezone: 7, zoneLabel: 'WIB', fajrAngle: 20, ishaAngle: 18, ihtiyat: 2 },
    (d0 && d0.items && d0.items.prayer && d0.items.prayer.data) || {});
  const r = Math.PI / 180, ds = (x) => Math.sin(x * r), dc = (x) => Math.cos(x * r), fix = (a, b) => { a = a - b * Math.floor(a / b); return a < 0 ? a + b : a; };
  let y = date.getFullYear(), m = date.getMonth() + 1; const d = date.getDate();
  if (m <= 2) { y -= 1; m += 12; }
  const A = Math.floor(y / 100), B = 2 - A + Math.floor(A / 4);
  const jd = Math.floor(365.25 * (y + 4716)) + Math.floor(30.6001 * (m + 1)) + d + B - 1524.5 - cf.longitude / (15 * 24);
  const sun = (j) => { const D = j - 2451545, g = fix(357.529 + .98560028 * D, 360), q = fix(280.459 + .98564736 * D, 360), L = fix(q + 1.915 * ds(g) + .02 * ds(2 * g), 360), e = 23.439 - .00000036 * D, RA = Math.atan2(dc(e) * ds(L), dc(L)) / r / 15;
    return { decl: Math.asin(ds(e) * ds(L)) / r, eqt: q / 15 - fix(RA, 24) }; };
  const mid = (t) => fix(12 - sun(jd + t / 24).eqt, 24);
  const ang = (a, t, ccw) => { const de = sun(jd + t / 24).decl, x = (-ds(a) - ds(de) * ds(cf.latitude)) / (dc(de) * dc(cf.latitude)); const h = Math.acos(Math.max(-1, Math.min(1, x))) / r / 15; return mid(t) + (ccw ? -h : h); };
  const asr = (t) => { const de = sun(jd + t / 24).decl; return ang(-Math.atan(1 / (1 + Math.tan(Math.abs(cf.latitude - de) * r))) / r, t); };
  const raw = { Subuh: ang(cf.fajrAngle, 5, true), Terbit: ang(.833, 6, true), Dzuhur: mid(12), Ashar: asr(13), Maghrib: ang(.833, 18), Isya: ang(cf.ishaAngle, 18) };
  const start = Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) - cf.timezone * 3600e3, out = {};
  for (const n in raw) {
    const ih = n === 'Terbit' ? -cf.ihtiyat : cf.ihtiyat;
    const tt = new Date(Math.round((start + (raw[n] + cf.timezone - cf.longitude / 15 + ih / 60) * 3600e3) / 60000) * 60000);
    out[n] = kejam(tt.getHours() * 60 + tt.getMinutes());       // jam di HP (ikut zona waktu HP)
  }
  kota = cf.city + (cf.zoneLabel ? ' (' + cf.zoneLabel + ')' : '');
  return out;
}
function rencana(p, g) {
  const sb = kemenit(p.Subuh) ?? 290, tr = kemenit(p.Terbit) ?? 345, dz = kemenit(p.Dzuhur) ?? 715, as = kemenit(p.Ashar) ?? 915, mg = kemenit(p.Maghrib) ?? 1080, is = kemenit(p.Isya) ?? 1155;
  const B = kemenit(g.bangun) ?? sb - 20, T = kemenit(g.tidur) ?? 1290, K = kemenit(g.kerja) ?? 480, P = kemenit(g.pulang) ?? 1020, w = {};
  w.bangun = B; w.mandi = B + 10; w.wudu = B + 15;
  w.subuh = Math.max(sb + 2, B + 20); w.masjid = w.subuh + 5; w.pagi = Math.max(w.subuh + 25, w.masjid + 10);
  w.keluar = K - 30; w.pakaian = K - 45; w.sarapan = K - 75;
  w.olahraga = Math.min(Math.max(tr + 25, w.pagi + 15), w.sarapan - 30);
  w.kerja = K; w.salam = K + 15; w.duha = Math.min(Math.max(K + 60, tr + 60), dz - 30);
  w.zuhur = dz - 10; w.makan = dz + 35; w.siang = dz + 60;
  w.jumat = dz - 50; w.asar = as + 3; w.pulang = P; w.petang = mg - 30; w.maghrib = mg + 1; w.malam = mg + 5; w.isya = is + 3; w.tidur = T;
  const o = {}; for (const k in w) o[k] = kejam(w[k]); return o;
}
// Versi HP/web menghitung sendiri; di Mac dihitung aplikasinya lalu dikirim lewat segarkan()
function susun() { if (SEMUA.length) saring(); if (!WEB) return; sholat = waktuSholat(new Date()); waktu = rencana(sholat, Object.assign({}, tebakan(), jadwalku)); }
susun();
const rel = (t) => { const b = kemenit(waktu.bangun) ?? 270; return (((kemenit(t) ?? 0) - b) % 1440 + 1440) % 1440; };
const urut = () => S.slice().sort((a, b) => rel(jam(a)) - rel(jam(b)));
function sekarang() {
  const n = new Date(), t = MULAI.jam && !MULAI.zona ? MULAI.jam : kejam(n.getHours() * 60 + n.getMinutes());
  const u = urut(); let k = u[u.length - 1];           // antara tidur dan bangun: tetap di "Mau tidur"
  for (const s of u) if (rel(jam(s)) <= rel(t)) k = s;
  return k.id;
}
const ISIAN = [['bangun', 'Bangun tidur'], ['tidur', 'Tidur malam'], ['kerja', 'Mulai kerja / sekolah'], ['pulang', 'Pulang']];
function panelJadwal() {
  const tb = WEB ? tebakan() : {};
  const sh = sholat ? ['Subuh', 'Dzuhur', 'Ashar', 'Maghrib', 'Isya'].map((n) => `${n} ${sholat[n] || '–'}`).join(' · ') : '';
  return `<div class="lapis" data-ak="tutupJadwal"></div><div class="lembar" role="dialog" aria-label="Jadwalku">
<h2>Jadwalku</h2><p class="soft">Sunnah sepanjang hari disusun dari jam bangun dan tidurmu, dan waktu sholat di ${esc(kota || 'lokasimu')}.</p>
${ISIAN.map(([k, l]) => { const v = jadwalku[k] || tb[k] || ''; return `<label class="isian"><span>${l}</span><input type="time" id="jk-${k}" value="${v ? v.replace('.', ':') : ''}"><small>${jadwalku[k] ? '' : tb[k] ? 'dari pengingat Jagaku' : 'otomatis'}</small></label>`; }).join('')}
${sh ? `<p class="soft kecil">Waktu sholat hari ini: ${sh}. ${WEB ? 'Ganti lokasi di Jagaku › Akun › Lokasi waktu sholat (bisa pakai lokasi sekarang).' : 'Lokasi diatur di Pengaturan Jagaku.'}</p>` : ''}
<div class="tombol"><button class="btn" data-ak="otoJadwal">Otomatis</button><button class="btn main" data-ak="simpanJadwal">Simpan</button></div></div>`;
}
async function simpanJadwal(kosong) {
  const j = {};
  if (!kosong) for (const [k] of ISIAN) { const v = (document.getElementById('jk-' + k) || {}).value; if (v) j[k] = v.replace(':', '.'); }
  jadwalku = j;
  if (WEB) {
    lokal.set('jagaku-ibadah-jadwalku', j); susun();
    const p = lokal.get('jagaku-ibadah-antre', {});       // lonceng yang menyala ikut pindah jam
    for (const s of S) if (bel[s.id]) p[s.id] = { on: true, t: jam(s), n: s.n };
    lokal.set('jagaku-ibadah-antre', p);
  } else {
    const x = await kirim({ aksi: 'jadwalku', jadwal: j });
    if (x) window.Jagaku.segarkan(x);
  }
  sun.atur = false; sun.id = sekarang(); sun.i = 0; sun.bag = 0; gambarSunnah();
}
function datar() { return urut().flatMap((s) => s.k.map((k, i) => ({ s, k, i }))); }
function gambarSunnah() {
  if (!S.length) return;
  const u = urut(), s = S.find((x) => x.id === sun.id) || u[0];
  sun.id = s.id; sun.i = batas(sun.i, 0, s.k.length - 1);
  const k = s.k[sun.i], semua = datar(), di = semua.findIndex((x) => x.s === s && x.i === sun.i);
  const lama = APP.querySelector('.jam'), y = lama ? lama.scrollTop : -1;
  APP.innerHTML = `<section class="sun"><nav class="jam" aria-label="Sunnah sepanjang hari">${u.map((x) => `<div class="${x === s ? 'on' : ''}"><button class="go" data-go="${x.id}"${x === s ? ' aria-current="true"' : ''}><time>${jam(x)}</time><span>${esc(x.n)}</span></button><button class="bel${bel[x.id] ? ' on' : ''}" data-bel="${x.id}" aria-pressed="${!!bel[x.id]}" aria-label="Ingatkan ${esc(x.n)}" title="${bel[x.id] ? 'Pengingat menyala' : 'Pengingat mati'}">${ikon.bel}</button></div>`).join('')}</nav>
<div class="isi"><header><b>${jam(s)}</b><span>${esc(s.n)}</span><button class="btn atur" data-ak="jadwal">Jadwalku</button></header>
<article class="kartu masuk" style="--dx:${sun.dx}px"><h1>${esc(k.title)}</h1><p class="inti">${esc(k.inti)}</p>${k.latin ? `<p class="lat">${esc(k.latin)}</p>` : ''}
<div class="hadis"><div class="ar" lang="ar">${esc(k.ar)}</div><div>${esc(k.text)}</div></div>
<div class="kaki"><a href="${k.url}" data-url="${k.url}">${esc(k.src)}</a>${k.note ? `<span class="soft">${esc(k.note)}</span>` : ''}</div></article>
<div class="pindah"><button class="rnd" data-ge="-1" aria-label="Sebelumnya"${di === 0 && !sun.bag ? ' disabled' : ''}>${ikon.kiri}</button><span class="posisi"></span><button class="rnd" data-ge="1" aria-label="Berikutnya">${ikon.kanan}</button></div></div></section>${sun.atur ? panelJadwal() : ''}`;
  const j = APP.querySelector('.jam'), on = j.querySelector('.on');
  if (j.scrollWidth > j.clientWidth + 4) on.scrollIntoView({ inline: 'center', block: 'nearest' });   // HP: deret jam mendatar
  else {
    if (y >= 0) j.scrollTop = y;
    if (on.offsetTop < j.scrollTop || on.offsetTop + on.offsetHeight > j.scrollTop + j.clientHeight) j.scrollTop = on.offsetTop - j.clientHeight / 3;
  }
  muatHadis();
}
// Hadis panjang tidak digulir: hurufnya disesuaikan, dan kalau tetap tidak muat dibagi ke samping.
const SELA = 34;
const HP = () => matchMedia('(max-width:640px)').matches;
function muatHadis() {
  const h = APP.querySelector('.hadis'); if (!h) return;
  if (HP()) {                       // HP: hadis digulir ke bawah di dalam kartu, tidak dipecah jadi banyak bagian
    for (const e of h.children) e.style.columnWidth = '';
    h.style.fontSize = '17px'; sun.jml = 1; sun.bag = 0; keBagian(); return;
  }
  for (const e of h.children) e.style.columnWidth = e.clientWidth + 'px';
  const P = [...h.children], bagian = () => Math.max(...P.map((e) => Math.max(1, Math.round((e.scrollWidth + SELA) / (e.clientWidth + SELA)))));
  let f = 20; for (; f > 16; f -= 0.5) { h.style.fontSize = f + 'px'; if (bagian() === 1) break; }
  if (f <= 16) { f = 17; h.style.fontSize = f + 'px'; }
  sun.jml = bagian(); sun.bag = Math.min(sun.bag, sun.jml - 1); keBagian();
}
function keBagian() {
  APP.querySelectorAll('.hadis>div').forEach((e) => { e.scrollLeft = (e.classList.contains('ar') ? -1 : 1) * sun.bag * (e.clientWidth + SELA); });
  const n = S.find((x) => x.id === sun.id).k.length, a = datar(), di = a.findIndex((x) => x.s.id === sun.id && x.i === sun.i);
  APP.querySelector('.posisi').textContent = `${sun.i + 1} dari ${n}` + (sun.jml > 1 ? `, bagian ${sun.bag + 1} dari ${sun.jml}` : '');
  const [x, y] = APP.querySelectorAll('.pindah button'); x.disabled = di === 0 && !sun.bag; y.disabled = di === a.length - 1 && sun.bag === sun.jml - 1;
}
function geserSunnah(d) {
  if (sun.bag + d >= 0 && sun.bag + d < sun.jml) { sun.bag += d; return keBagian(); }
  const a = datar(), i = a.findIndex((x) => x.s.id === sun.id && x.i === sun.i) + d;
  if (!a[i]) return;
  sun.id = a[i].s.id; sun.i = a[i].i; sun.dx = 18 * d; sun.bag = d < 0 ? 99 : 0; gambarSunnah();
}

/* ---------- Quran ---------- */
const HARIAN = 5;
const hari = () => { const d = new Date(); return d.getFullYear() + '-' + (d.getMonth() + 1) + '-' + d.getDate(); };
let q = Object.assign({ pos: 0, dayFrom: 1, day: '', log: [] }, MULAI.quran || bacaLokal() || {});
const lihat = { buka: false, p: 1, from: 1, pilih: 0, arti: false, info: '' };
function bacaLokal() { try { return JSON.parse(localStorage.getItem('jagaku-ibadah')); } catch (e) { return null; } }
const hal = (id) => { let a = 0, b = 603; while (a < b) { const m = (a + b + 1) >> 1; if (D.P[m] <= id) a = m; else b = m - 1; } return a + 1; };
const ujung = (p) => (p < 604 ? D.P[p] - 1 : 6236);
const juz = (id) => { let j = 0; while (j < 30 && D.J[j] <= id) j++; return j; };
const srh = (id) => { let a = 0, b = 113; while (a < b) { const m = (a + b + 1) >> 1; if (D.S[m][3] <= id) a = m; else b = m - 1; } return a; };
const ke = (id) => id - D.S[srh(id)][3] + 1;
const nama = (id) => D.S[srh(id)][1] + ' ' + ke(id);
const rentang = (a, b) => (srh(a) === srh(b) ? nama(a) + (a === b ? '' : ' sampai ' + ke(b)) : nama(a) + ' sampai ' + nama(b));
const berikut = () => (q.pos >= 6236 ? 1 : q.pos + 1);
function hariBaru() { if (q.day !== hari()) { q.day = hari(); q.dayFrom = berikut(); } }
function selesaiHariIni() { return q.pos >= 6236 ? HARIAN : Math.max(0, hal(berikut()) - hal(q.dayFrom)); }
function simpan() {
  try { localStorage.setItem('jagaku-ibadah', JSON.stringify(q)); } catch (e) {}
  return kirim({ aksi: 'quran', data: JSON.stringify(q), lanjut: nama(berikut()), beres: selesaiHariIni() >= HARIAN ? q.day : '' });
}
const kapan = (x) => (x.d === hari() ? 'Hari ini' : x.d.split('-').reverse().join('/')) + ', ' + x.j;
let cari = '';
function daftarSurah() {
  const c = cari.toLowerCase().replace(/[^a-z0-9]/g, '');
  return D.S.map((s, i) => [s, i]).filter(([s, i]) => !c || String(i + 1) === c || s[1].toLowerCase().replace(/[^a-z0-9]/g, '').includes(c))
    .map(([s, i]) => `<li><button data-buka="${s[3]}"><i>${i + 1}</i><b>${esc(s[1])}</b><span class="soft">${s[2]} ayat</span><span class="ar" lang="ar">${s[0]}</span></button></li>`).join('') || '<li class="soft" style="padding:10px 12px">Surah tidak ditemukan</li>';
}
function gambarQuran() {
  if (!D) { APP.innerHTML = `<p style="padding:28px">${galat || 'Membuka Quran'}</p>`; return; }
  if (lihat.buka) return gambarBaca();
  hariBaru();
  const n = Math.min(HARIAN, selesaiHariIni());
  APP.innerHTML = `<section class="qh"><div class="kol"><div class="lanjut"><small>${q.pos ? 'Lanjut baca' : 'Mulai baca'}</small><strong>${nama(berikut())}</strong><button class="btn main" data-buka="${berikut()}">Buka mushaf</button></div>
<div class="panel"><h2>${n} dari ${HARIAN} halaman hari ini</h2><div class="bar"><i style="width:${100 * n / HARIAN}%"></i></div>${WEB ? '' : `<label class="cek"><input type="checkbox" id="ingat"${ingatQuran ? ' checked' : ''}>Ingatkan baca satu halaman setelah salat</label>`}</div>
<div class="panel log"><h2>Sudah dibaca</h2>${q.log.length ? q.log.slice(0, 60).map((x) => `<button data-buka="${x.a}"><b>${rentang(x.a, x.b)}</b><span class="soft">${kapan(x)}</span></button>`).join('') : '<p class="soft" style="padding-top:8px">Bacaan yang kamu tandai muncul di sini.</p>'}</div></div>
<div class="kol"><div class="panel surah"><input id="cari" type="search" placeholder="Cari surah" aria-label="Cari surah" value="${esc(cari)}"><ul id="daftar">${daftarSurah()}</ul><p class="soft">Rasm Utsmani, 604 halaman Mushaf Madinah (QUL Tarteel). Arti: Kementerian Agama RI lewat QuranEnc.</p></div></div></section>`;
}
// Tiap kata dibungkus sendiri supaya sambungan hurufnya tidak rusak saat baris diratakan.
const kata = (t) => t.split(' ').map((w) => `<span class="w">${w}</span>`).join(' ');
const berdua = () => APP.clientWidth >= 880;
function isiHal(p) {
  let h = '', blok = '';
  const tutup = () => { if (blok) h += `<div class="blok">${blok}</div>`; blok = ''; };
  for (let v = D.P[p - 1]; v <= ujung(p); v++) {
    const s = srh(v), n = ke(v);
    if (n === 1) { tutup(); h += `<div class="nama">سورة ${D.S[s][0]}</div>`; if (s !== 0 && s !== 8) h += `<div class="bas">${kata(D.V[0][0])}</div>`; }
    blok += `<span class="a${v === lihat.pilih ? ' pilih' : ''}${v === q.pos ? ' sampai' : ''}" data-a="${v}">${kata(D.V[v - 1][0])} <span class="w n">\u06DD${angka(n)}</span></span> `;
  }
  tutup(); return h;
}
const kop = (p) => `<div class="kop"><span>Juz ${juz(D.P[p - 1])}</span><span>${esc(D.S[srh(D.P[p - 1])][1])}</span></div>`;
const halAr = (p) => `<div class="hal">${kop(p)}<div class="teks"><div class="qr isih" lang="ar">${isiHal(p)}</div></div><div class="no">${p}</div></div>`;
function halArti(p) {
  let h = ''; for (let v = D.P[p - 1]; v <= ujung(p); v++) h += (ke(v) === 1 ? `<h2 style="font-size:16px;padding:8px 8px 2px">${esc(D.S[srh(v)][1])}</h2>` : '') + `<p data-a="${v}" class="${v === lihat.pilih ? 'pilih' : ''}"><b>${ke(v)}.</b> ${esc(D.V[v - 1][1])}</p>`;
  return `<div class="hal">${kop(p)}<div class="arti">${h}</div><div class="no">${p}</div></div>`;
}
// [halaman kanan, halaman kiri]; dibuka seperti mushaf, ganjil di kanan
function lembar() {
  const p = lihat.p;
  if (!berdua() || lihat.arti) return [p];
  const k = p % 2 ? p : p - 1; return [k, k + 1];
}
function gambarBaca() {
  const L = lembar(), a = L[0], b = L[L.length - 1], dua = berdua();
  const isi = lihat.arti ? (dua ? halAr(a) + halArti(a) : halArti(a)) : L.map(halAr).join('');
  APP.innerHTML = `<section class="baca"><div class="atas"><button class="btn" data-ak="tutup">Tutup mushaf</button><h1>${esc(D.S[srh(lihat.pilih || D.P[a - 1])][1])}</h1><button class="btn" data-ak="arti" aria-pressed="${lihat.arti}">${lihat.arti ? 'Arab saja' : 'Dengan arti'}</button></div>
<div class="buku ${dua ? 'dua' : 'satu'}">${isi}</div>
<div class="bawah"><button class="rnd" data-ge="1" aria-label="Halaman berikutnya" title="Berikutnya"${b >= 604 ? ' disabled' : ''}>${ikon.kiri}</button><div class="ket" role="status">${ket()}</div><button class="btn main" data-ak="tandai">${lihat.pilih ? 'Tandai sampai ayat ini' : 'Tandai sampai sini'}</button><button class="rnd" data-ge="-1" aria-label="Halaman sebelumnya" title="Sebelumnya"${a <= 1 ? ' disabled' : ''}>${ikon.kanan}</button></div></section>`;
  muatHal();
}
function ket() {
  if (lihat.info) return `<b>${lihat.info}</b>`;
  if (lihat.pilih) return `<b>${nama(lihat.pilih)}</b><span>${esc(D.V[lihat.pilih - 1][1])}</span>`;
  return `<span class="soft">Mulai dari ${nama(lihat.from)}. ${WEB ? 'Ketuk' : 'Klik'} ayat untuk melihat artinya.</span>`;
}
// Cari ukuran huruf terbesar yang masih muat di satu halaman mushaf.
let hurufTerakhir = 28;
function muatHal() {
  APP.querySelectorAll('.teks').forEach((t) => {
    const i = t.firstElementChild, H = t.clientHeight;
    let m = hurufTerakhir, pas = 0;
    const tinggi = (f) => { i.style.fontSize = f + 'px'; return i.scrollWidth > t.clientWidth + 1 ? H * 1.1 : i.offsetHeight; };
    for (let n = 0; n < 6; n++) {
      m = batas(m, 10, 46); const h = tinggi(m);
      if (h <= H) { pas = Math.max(pas, m); if (H / h < 1.04 || m >= 46) break; m = Math.max(m * 1.01, m * Math.sqrt(H / h) * 0.995); }
      else m *= Math.min(0.985, Math.sqrt(H / h));
      if (pas && m <= pas) break;
    }
    if (!pas) { pas = m; while (pas > 8 && tinggi(pas) > H) pas *= 0.97; }
    i.style.fontSize = pas + 'px'; hurufTerakhir = pas;
  });
}
function buka(id) { lihat.buka = true; lihat.p = hal(id); lihat.from = id; lihat.pilih = 0; lihat.info = ''; gambarQuran(); }
function balik(d) {
  const L = lembar(), p = d > 0 ? L[L.length - 1] + 1 : L[0] - 1;
  if (p < 1 || p > 604) return;
  lihat.p = p; lihat.pilih = 0; lihat.info = ''; gambarBaca();
}
function pilihAyat(v) {
  lihat.pilih = lihat.pilih === v ? 0 : v; lihat.info = '';
  APP.querySelectorAll('[data-a]').forEach((e) => e.classList.toggle('pilih', +e.dataset.a === lihat.pilih));
  APP.querySelector('.ket').innerHTML = ket();
  APP.querySelector('[data-ak=tandai]').textContent = lihat.pilih ? 'Tandai sampai ayat ini' : 'Tandai sampai sini';
}
function tandai() {
  hariBaru();
  const L = lembar(), b = lihat.pilih || ujung(L[L.length - 1]), a = lihat.from <= b ? lihat.from : D.P[hal(b) - 1], n = new Date();
  q.log.unshift({ d: hari(), j: String(n.getHours()).padStart(2, '0') + '.' + String(n.getMinutes()).padStart(2, '0'), a, b });
  q.log = q.log.slice(0, 500); q.pos = b;
  lihat.from = Math.min(6236, b + 1); lihat.pilih = 0; lihat.info = 'Ditandai: ' + rentang(a, b);
  simpan(); gambarBaca();
}

/* ---------- Rekam ---------- */
const rek = { st: 'kosong', msg: '', hasil: null, node: null, ac: null, t0: 0, jamT: 0, simpan: '', chrome: false, mode: location.hash === '#simak' ? 'simak' : 'rekam' };
const GEMA = { len: 3.6, pre: 0.045, wet: 0.42, damp: 4200 };
async function olah(buf, f) {
  const sr = 44100, c = new OfflineAudioContext(2, Math.ceil((buf.duration + f.len) * sr), sr);
  const s = c.createBufferSource(); s.buffer = buf;
  const sar = (type, fr, g, Q) => { const b = c.createBiquadFilter(); b.type = type; b.frequency.value = fr; if (g != null) b.gain.value = g; if (Q) b.Q.value = Q; return b; };
  const mono = c.createGain(); mono.channelCount = 1; mono.channelCountMode = 'explicit';
  const comp = c.createDynamicsCompressor(); comp.threshold.value = -26; comp.ratio.value = 3.2; comp.attack.value = 0.008; comp.release.value = 0.22;
  const last = [s, mono, sar('highpass', 85, null, 0.7), sar('lowshelf', 210, 3.5), sar('peaking', 420, -2.5, 1), comp, sar('peaking', 3000, 3, 0.9), sar('highshelf', 9000, 2)].reduce((a, b) => (a.connect(b), b));
  const n = Math.ceil(f.len * sr), ir = c.createBuffer(2, n, sr);
  for (let ch = 0; ch < 2; ch++) {
    const d = ir.getChannelData(ch); let lp = 0;
    for (let i = 0; i < n; i++) {
      const t = i / n, a = Math.exp(-2 * Math.PI * (f.damp * (1 - 0.75 * t)) / sr);
      lp = (1 - a) * (Math.random() * 2 - 1) + a * lp;
      d[i] = lp * Math.pow(10, -3 * t) * Math.min(1, i / (sr * 0.012));
    }
  }
  const pre = c.createDelay(0.2); pre.delayTime.value = f.pre;
  const conv = c.createConvolver(); conv.buffer = ir;
  const wet = c.createGain(); wet.gain.value = f.wet * 0.75;
  const dry = c.createGain(); dry.gain.value = 1 - f.wet * 0.45;
  last.connect(dry); dry.connect(c.destination); last.connect(pre); pre.connect(conv); conv.connect(wet); wet.connect(c.destination);
  s.start();
  const out = await c.startRendering(); let pk = 0;
  for (let ch = 0; ch < 2; ch++) for (const v of out.getChannelData(ch)) { const x = v < 0 ? -v : v; if (x > pk) pk = x; }
  if (pk > 0) for (let ch = 0; ch < 2; ch++) { const d = out.getChannelData(ch), g = 0.89 / pk; for (let i = 0; i < d.length; i++) d[i] *= g; }
  return { out, sunyi: pk < 0.002 };
}
function wav(b) {
  const n = b.length, u = new ArrayBuffer(44 + n * 4), v = new DataView(u), L = b.getChannelData(0), R = b.getChannelData(1);
  const tx = (o, s) => { for (let i = 0; i < s.length; i++) v.setUint8(o + i, s.charCodeAt(i)); };
  tx(0, 'RIFF'); v.setUint32(4, 36 + n * 4, true); tx(8, 'WAVEfmt '); v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, 2, true);
  v.setUint32(24, b.sampleRate, true); v.setUint32(28, b.sampleRate * 4, true); v.setUint16(32, 4, true); v.setUint16(34, 16, true); tx(36, 'data'); v.setUint32(40, n * 4, true);
  const o = new Int16Array(u, 44); for (let i = 0; i < n; i++) { o[i * 2] = L[i] * 32767; o[i * 2 + 1] = R[i] * 32767; }
  return new Uint8Array(u);
}
async function kirimWav(b) {
  if (WEB) {
    const n = new Date(), z = (x) => String(x).padStart(2, '0');
    wrek.blob = new Blob([wav(b)], { type: 'audio/wav' });
    return { nama: `Bacaan Jagaku ${n.getFullYear()}-${z(n.getMonth() + 1)}-${z(n.getDate())} ${z(n.getHours())}.${z(n.getMinutes())}.wav` };
  }
  const u = wav(b), P = 3 * 262144;
  for (let i = 0; i < u.length; i += P) {
    const c = u.subarray(i, i + P); let s = '';
    for (let k = 0; k < c.length; k += 32768) s += String.fromCharCode.apply(null, c.subarray(k, k + 32768));
    await kirim({ aksi: 'potong', awal: i === 0, isi: btoa(s) });
  }
  return kirim({ aksi: 'simpanRekaman' });
}
function pilihMode() {
  return `<div class="mode" role="tablist"><button role="tab" data-ak="modeRekam" aria-selected="${rek.mode !== 'simak'}">Rekam suara</button><button role="tab" data-ak="modeSimak" aria-selected="${rek.mode === 'simak'}">Simak hafalan</button></div>`;
}
function gambarRekam() {
  if (rek.mode === 'simak') return gambarSimak();
  const r = rek.st === 'rekam', o = rek.st === 'olah';
  APP.innerHTML = `<section class="rek">${pilihMode()}<h1>Rekam bacaanmu</h1><p class="soft" style="font-size:17px">Suaramu otomatis diberi gema seperti di masjid besar.</p>
<button class="mic" data-ak="mic"${o ? ' disabled' : ''}>${r ? 'Selesai' : o ? 'Diolah' : 'Rekam'}</button><p class="msg" role="status">${esc(rek.msg)}</p>
<div class="baris">${rek.hasil && !r && !o ? `<button class="btn main" data-ak="putar">${rek.node ? 'Berhenti' : 'Dengarkan hasil'}</button>${rek.simpan ? `<button class="btn" data-ak="finder">${WEB ? 'Simpan / bagikan' : 'Tampilkan filenya'}</button>` : ''}` : ''}${r || o ? '' : '<button class="btn" data-ak="file">Pilih file rekaman</button>'}${rek.chrome && !r && !o ? `<a class="btn main" href="${KE_CHROME}">Buka di Chrome untuk merekam</a>` : ''}</div><input id="file" type="file" accept="audio/*" hidden></section>`;
}
const segar = () => { if (tab === 'rekam') gambarRekam(); };
function henti() { if (rek.node) { const n = rek.node; rek.node = null; n.onended = null; try { n.stop(); } catch (e) {} } }
async function mic() {
  if (rek.st === 'rekam') {
    clearInterval(rek.jamT); rek.st = 'olah'; rek.msg = 'Menambahkan gema'; segar();
    const x = await kirim({ aksi: 'rekamSelesai' });
    if (!x || !x.url) { rek.st = 'kosong'; rek.msg = (x && x.galat) || 'Rekaman tidak terbaca. Coba lagi.'; return segar(); }
    return proses(async () => (await fetch(x.url)).arrayBuffer());
  }
  henti();
  const x = await kirim({ aksi: 'rekamMulai' });
  if (!x || !x.ok) { rek.msg = (x && x.galat) || 'Mikrofon hanya bisa dipakai di aplikasi Jagaku.'; rek.chrome = !!(x && x.chrome); return segar(); }
  rek.chrome = false;
  rek.st = 'rekam'; rek.t0 = Date.now();
  const tik = () => { const s = Math.floor((Date.now() - rek.t0) / 1000); rek.msg = `Merekam ${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; const m = APP.querySelector('.msg'); if (m && tab === 'rekam') m.textContent = rek.msg; if (s >= 900 && rek.st === 'rekam') mic(); };
  segar(); tik(); rek.jamT = setInterval(tik, 500);
}
async function proses(ambil) {
  henti(); rek.st = 'olah'; rek.msg = 'Menambahkan gema'; rek.simpan = ''; segar();
  try {
    rek.ac = rek.ac || new AudioContext();
    const b = await rek.ac.decodeAudioData(await ambil());
    if (b.duration > 960) throw new Error('panjang');
    const h = await olah(b, GEMA);
    if (h.sunyi) throw new Error('sunyi');
    rek.hasil = h.out; rek.st = 'siap'; rek.msg = 'Menyimpan'; segar();
    const x = await kirimWav(h.out);
    rek.simpan = (x && x.nama) || ''; rek.msg = rek.simpan ? (WEB ? 'Siap. Dengarkan, lalu simpan atau bagikan rekamanmu.' : 'Tersimpan di folder Musik, Jagaku') : 'Selesai, tapi filenya belum tersimpan';
  } catch (e) {
    rek.st = 'kosong'; rek.hasil = null;
    rek.msg = e.message === 'sunyi' ? (WEB ? 'Tidak ada suara yang terekam. Cek izin mikrofon.' : 'Tidak ada suara yang terekam. Cek mikrofon di Pengaturan Sistem, Suara.') : e.message === 'panjang' ? 'Rekaman paling lama 15 menit.' : 'File ini tidak bisa dibaca sebagai suara. Coba file lain.';
  }
  segar();
}
function putar() {
  if (rek.node) { henti(); return segar(); }
  rek.ac.resume(); const n = rek.ac.createBufferSource(); n.buffer = rek.hasil; n.connect(rek.ac.destination);
  n.onended = () => { rek.node = null; segar(); }; n.start(); rek.node = n; segar();
}

/* ---------- Umum ---------- */
function gambar() { if (tab === 'sunnah') gambarSunnah(); else if (tab === 'quran') gambarQuran(); else if (tab === 'rekam') gambarRekam(); }
const geser = (d) => { if (tab === 'sunnah') geserSunnah(d); else if (tab === 'quran' && lihat.buka) balik(d); };
APP.addEventListener('click', (e) => {
  const el = e.target.closest('[data-go],[data-bel],[data-ge],[data-url],[data-buka],[data-ak],[data-a]'); if (!el || el.disabled) return;
  const d = el.dataset;
  if (d.go) { sun.id = d.go; sun.i = 0; sun.dx = 18; sun.bag = 0; gambarSunnah(); }
  else if (d.bel) { bel[d.bel] = !bel[d.bel]; kirim({ aksi: 'bel', id: d.bel, on: bel[d.bel] }); gambarSunnah(); }
  else if (d.ge) geser(+d.ge);
  else if (d.url) { e.preventDefault(); kirim({ aksi: 'tautan', url: d.url }); }
  else if (d.buka) buka(+d.buka);
  else if (d.a) { if (!String(getSelection())) pilihAyat(+d.a); }
  else if (d.ak === 'tutup') { lihat.buka = false; gambarQuran(); }
  else if (d.ak === 'arti') { lihat.p = lihat.pilih ? hal(lihat.pilih) : lembar()[0]; lihat.arti = !lihat.arti; gambarBaca(); }
  else if (d.ak === 'tandai') tandai();
  else if (d.ak === 'jadwal') { sun.atur = true; gambarSunnah(); }
  else if (d.ak === 'modeRekam') { berhentiSimak(); rek.mode = 'rekam'; gambarRekam(); }
  else if (d.ak === 'modeSimak') { henti(); rek.mode = 'simak'; gambarRekam(); }
  else if (d.ak === 'simakMulai') { if (smk.selesai || smk.pos) siapkanSimak(); mulaiSimak(); }
  else if (d.ak === 'simakStop') { berhentiSimak(); gambarSimak(); }
  else if (d.ak === 'tutupJadwal') { sun.atur = false; gambarSunnah(); }
  else if (d.ak === 'simpanJadwal') simpanJadwal(false);
  else if (d.ak === 'otoJadwal') simpanJadwal(true);
  else if (d.ak === 'mic') mic();
  else if (d.ak === 'putar') putar();
  else if (d.ak === 'finder') kirim({ aksi: 'finder' });
  else if (d.ak === 'file') document.getElementById('file').click();
});
APP.addEventListener('change', (e) => {
  if (e.target.id === 'ingat') { ingatQuran = e.target.checked; kirim({ aksi: 'ingatQuran', on: ingatQuran }); }
  if (e.target.id === 'sm-surah') { smk.surah = +e.target.value; smk.dari = 1; smk.sampai = 0; siapkanSimak(); lokal.set('jagaku-simak', { surah: smk.surah }); gambarSimak(); }
  if (e.target.id === 'sm-dari') { smk.dari = +e.target.value; if (smk.sampai < smk.dari) smk.sampai = smk.dari; siapkanSimak(); gambarSimak(); }
  if (e.target.id === 'sm-sampai') { smk.sampai = +e.target.value; siapkanSimak(); gambarSimak(); }
  if (e.target.id === 'file' && e.target.files[0]) { const f = e.target.files[0]; proses(() => f.arrayBuffer()); }
});
APP.addEventListener('input', (e) => { if (e.target.id === 'cari') { cari = e.target.value; document.getElementById('daftar').innerHTML = daftarSurah(); } });
addEventListener('keydown', (e) => {
  if (e.metaKey || e.ctrlKey || e.altKey || e.target.id === 'cari') return;
  const kiri = e.key === 'ArrowLeft', kanan = e.key === 'ArrowRight';
  if (kiri || kanan) { e.preventDefault(); geser(tab === 'quran' ? (kiri ? 1 : -1) : (kanan ? 1 : -1)); }
  if (e.key === 'Escape' && tab === 'quran' && lihat.buka) { lihat.buka = false; gambarQuran(); }
});
// Usap dua jari di trackpad / Magic Mouse, dan seret dengan mouse
let gx = 0, kunci = false, diam = 0;
addEventListener('wheel', (e) => {
  if (Math.abs(e.deltaX) <= Math.abs(e.deltaY)) return;
  e.preventDefault(); clearTimeout(diam); diam = setTimeout(() => { gx = 0; kunci = false; }, 140);
  if (kunci) return; gx += e.deltaX;
  if (Math.abs(gx) > 60) { kunci = true; geser((gx > 0 ? 1 : -1) * (tab === 'quran' ? -1 : 1)); gx = 0; }
}, { passive: false });
// Usap layar sentuh (HP & tablet)
let tx0 = null, ty0 = 0;
addEventListener('touchstart', (e) => {
  if (e.touches.length !== 1 || sun.atur || e.target.closest('.jam,.surah,.log,input,.arti,.lembar')) { tx0 = null; return; }
  tx0 = e.touches[0].clientX; ty0 = e.touches[0].clientY;
}, { passive: true });
addEventListener('touchend', (e) => {
  if (tx0 == null) return;
  const t = e.changedTouches[0], dx = t.clientX - tx0, dy = t.clientY - ty0; tx0 = null;
  if (Math.abs(dx) > 60 && Math.abs(dx) > Math.abs(dy) * 1.5) geser((dx < 0 ? 1 : -1) * (tab === 'quran' ? -1 : 1));
}, { passive: true });
let muat = 0;
addEventListener('resize', () => { cancelAnimationFrame(muat); muat = requestAnimationFrame(() => { if (tab === 'sunnah') muatHadis(); else if (tab === 'quran' && lihat.buka && D) gambarBaca(); }); });

/* ---------- Simak hafalan: dengarkan bacaan, cocokkan dengan mushaf kata demi kata ---------- */
const KE_CHROME_SIMAK = 'https://keyoniam237-source.github.io/jagapatner/pengingat/ibadah/#simak';
// Di Jagaku Mac: pendengar bacaan Arab dari aplikasi (WKWebView tidak punya SpeechRecognition)
class SRMac {
  start() {
    SRMac.kini = this; this.lihat = 0;
    NATIVE.postMessage({ aksi: 'simakMulai' }).then((x) => {
      if (!x || !x.ok) { this.onerror && this.onerror({ error: 'not-allowed', pesan: x && x.galat }); }
    });
  }
  abort() { if (SRMac.kini === this) { SRMac.kini = null; NATIVE.postMessage({ aksi: 'simakStop' }); } }
}
// teks dari Mac = seluruh transkrip sesi; kirim hanya kata baru yang sudah mantap
const simakDengar = (teks, akhir) => {
  const r = SRMac.kini; if (!r || !r.onresult) return;
  const w = teks.split(/\s+/).filter(Boolean), mantap = akhir ? w.length : Math.max(0, w.length - 1);
  const baru = w.slice(r.lihat, mantap).join(' ');
  if (mantap > r.lihat) r.lihat = mantap;
  const sisa = w.slice(mantap).join(' ');
  if (akhir) r.lihat = 0;
  const hasil = [];
  if (baru) { const x = [{ transcript: baru }]; x.isFinal = true; hasil.push(x); }
  if (sisa) { const x = [{ transcript: sisa }]; x.isFinal = false; hasil.push(x); }
  r.onresult({ resultIndex: 0, results: hasil });
};
const SR = NATIVE ? SRMac : (window.SpeechRecognition || window.webkitSpeechRecognition);
const smk = { surah: lokal.get('jagaku-simak', {}).surah || 78, dari: 1, sampai: 0, jalan: false, kata: [], pos: 0, salah: 0, pesan: '', dengar: '', ayatSalah: -1, selesai: false, rec: null, gagal: 0 };
// samakan tulisan: buang harakat & tanda waqaf, satukan bentuk alif/ya/ta marbuthah
const normAr = (t) => String(t).replace(/[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]/g, '')
  .replace(/[\u0671\u0622\u0623\u0625]/g, '\u0627').replace(/\u0649/g, '\u064A').replace(/\u0629/g, '\u0647')
  .replace(/\u0624/g, '\u0648').replace(/\u0626/g, '\u064A').replace(/[^\u0621-\u064A]/g, '');
function skor(a, b) {
  if (!a || !b) return 0;
  if (a === b) return 1;
  const m = a.length, n = b.length;
  let p = Array.from({ length: n + 1 }, (_, j) => j);
  for (let i = 1; i <= m; i++) { const q = [i]; for (let j = 1; j <= n; j++) q[j] = Math.min(p[j] + 1, q[j - 1] + 1, p[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1)); p = q; }
  let s = 1 - p[n] / Math.max(m, n);
  if (Math.min(m, n) >= 3 && (a.includes(b) || b.includes(a))) s = Math.max(s, 0.8);   // huruf depan/belakang hilang
  return s;
}
// bandingkan juga tanpa awalan و/ف/ال dan huruf akhir yang sering tak terdengar
const inti = (w) => w.replace(/^[وف](?=..)/, '').replace(/^ال(?=..)/, '').replace(/[اهي]$/, '');
const mirip = (a, b, batas = 0.55) => Math.max(skor(a, b), skor(inti(a), inti(b))) >= batas;
function awalSurah(s) { let i = 0; for (let k = 0; k < s - 1; k++) i += D.S[k][2]; return i; }
function siapkanSimak() {
  const jml = D.S[smk.surah - 1][2];
  smk.dari = batas(smk.dari, 1, jml); smk.sampai = batas(smk.sampai || jml, smk.dari, jml);
  const a0 = awalSurah(smk.surah); smk.kata = [];
  for (let a = smk.dari; a <= smk.sampai; a++) {
    D.V[a0 + a - 1][0].split(/\s+/).forEach((w, i) => { const n = normAr(w); if (n) smk.kata.push({ ayat: a, i, n, ok: false }); });
  }
  smk.pos = 0; smk.salah = 0; smk.ayatSalah = -1; smk.selesai = false; smk.pesan = ''; smk.dengar = ''; smk.akhir = []; smk.kabur = 0;
}
function bunyiSalah() {
  // "pi-pip": dua nada lembut turun, tanda koreksi
  try {
    const ac = rek.ac || (rek.ac = new (window.AudioContext || window.webkitAudioContext)());
    if (ac.state === 'suspended') ac.resume();
    [[1320, 0], [990, 0.16]].forEach(([f, d]) => {
      const t0 = ac.currentTime + d, o = ac.createOscillator(), g = ac.createGain();
      o.type = 'sine'; o.frequency.value = f;
      g.gain.setValueAtTime(0.0001, t0); g.gain.exponentialRampToValueAtTime(0.25, t0 + 0.01);
      g.gain.exponentialRampToValueAtTime(0.0001, t0 + 0.13);
      o.connect(g).connect(ac.destination); o.start(t0); o.stop(t0 + 0.15);
    });
  } catch (e) {}
  if (navigator.vibrate) navigator.vibrate([60, 80, 60]);
}
function ulangAyat(pesan) {
  const k = smk.kata[Math.min(smk.pos, smk.kata.length - 1)]; if (!k) return;
  smk.salah++; smk.ayatSalah = k.ayat; smk.pesan = pesan;
  for (const x of smk.kata) if (x.ayat === k.ayat) x.ok = false;
  smk.pos = smk.kata.findIndex((x) => x.ayat === k.ayat);
  bunyiSalah();
}
// cocokkan kata yang terdengar dengan kata berikutnya di mushaf
// Mengikuti bacaan: boleh mengulang (sistem ikut mundur), kata tak jelas dilewati,
// koreksi hanya bila benar-benar ada ayat/kata yang dilompati.
function cocokDi(j, dengar, i) {
  const k = smk.kata[j]; if (!k) return 0;
  if (mirip(dengar[i], k.n)) return 1;
  if (smk.kata[j + 1] && mirip(dengar[i], k.n + smk.kata[j + 1].n, 0.7)) return 2;   // dua kata terdengar menyatu
  return 0;
}
function jangkar(dengar, i) {
  // cari posisi lain yang cocok untuk 2 kata berturut-turut (atau 1 kata panjang yang khas)
  const w = dengar[i], w2 = dengar[i + 1];
  let terbaik = -1, jarak = 1e9;
  for (let j = 0; j < smk.kata.length; j++) {
    if (j === smk.pos) continue;
    if (!mirip(w, smk.kata[j].n, 0.7)) continue;
    const yakin = w2 ? (smk.kata[j + 1] && mirip(w2, smk.kata[j + 1].n)) : w.length >= 5 && skor(w, smk.kata[j].n) >= 0.85;
    if (!yakin) continue;
    const d = Math.abs(j - smk.pos); if (d < jarak) { jarak = d; terbaik = j; }
  }
  return terbaik;
}
function simakKata(kataDengar) {
  const dengar = kataDengar.filter((w) => w.length >= 2);
  let tahan = false;                                                       // setelah koreksi, jangan menegur berkali-kali dalam satu kalimat
  const maju = (n) => { for (let t = 0; t < n; t++) { const x = smk.kata[smk.pos]; if (!x) break; x.ok = true; smk.pos++; if (smk.ayatSalah === x.ayat) { smk.ayatSalah = -1; smk.pesan = ''; } } smk.kabur = 0; };
  for (let i = 0; i < dengar.length; i++) {
    if (smk.pos >= smk.kata.length) break;
    const c = cocokDi(smk.pos, dengar, i);
    if (c) { maju(c); continue; }
    const now = smk.kata[smk.pos];
    if (dengar[i + 1] && mirip(dengar[i] + dengar[i + 1], now.n, 0.7)) { maju(1); i++; continue; }  // satu kata terpecah
    const j = jangkar(dengar, i);
    if (j >= 0 && j < smk.pos) {                                          // mengulang dari belakang: ikuti
      smk.pos = j; maju(cocokDi(j, dengar, i) || 1); continue;
    }
    if (j > smk.pos && !tahan) {                                           // ada yang dilompati
      const lewat = smk.kata.slice(smk.pos, j);
      if (lewat.length <= 1 && lewat[0] && lewat[0].n.length <= 3) { smk.pos = j; maju(cocokDi(j, dengar, i) || 1); continue; }   // kata pendek tak terdengar: maafkan
      const ayatLewat = lewat.some((x) => x.ayat !== now.ayat) || lewat.length >= 3;
      ulangAyat(ayatLewat ? `Ada yang terlewat di ayat ${now.ayat}. Ulangi dari awal ayat ${now.ayat}.` : `Ada kata yang terlewat di ayat ${now.ayat}. Ulangi ayatnya.`);
      tahan = true; continue;                                                            // tetap dengarkan sisa bacaan
    }
    if (++smk.kabur >= 4 && smk.ayatSalah < 0) smk.pesan = 'Bacaan kurang terdengar jelas. Baca sedikit lebih pelan dan dekat ke mikrofon.';
  }
  if (smk.pos >= smk.kata.length) { smk.selesai = true; berhentiSimak(); smk.pesan = smk.salah ? `Selesai. Ada ${smk.salah} koreksi, terus latihan ya.` : 'Masya Allah, hafalan lancar tanpa koreksi.'; }
}
// Chrome HP kadang mengirim ulang seluruh kalimat sebelumnya: ambil hanya kata barunya
function kataBaru(t) {
  const w = t.split(/\s+/).map(normAr).filter(Boolean), lalu = smk.akhir || [];
  let n = 0; while (n < lalu.length && n < w.length && lalu[n] === w[n]) n++;
  smk.akhir = w;
  return n === lalu.length && n > 0 ? w.slice(n) : w;
}
function mulaiSimak() {
  if (!SR) { smk.pesan = ''; smk.tanpaSR = true; return gambarSimak(); }
  if (!smk.kata.length || smk.selesai) siapkanSimak();
  lokal.set('jagaku-simak', { surah: smk.surah });
  smk.jalan = true; smk.gagal = 0; smk.akhir = []; smk.kabur = 0;
  const jalankan = () => {
    const r = new SR(); smk.rec = r;
    r.lang = 'ar-SA'; r.continuous = true; r.interimResults = true; r.maxAlternatives = 1;
    r.onresult = (e) => {
      let sem = '';
      for (let i = e.resultIndex; i < e.results.length; i++) {
        const t = e.results[i][0].transcript;
        if (e.results[i].isFinal) simakKata(NATIVE ? t.split(/\s+/).map(normAr).filter(Boolean) : kataBaru(t)); else sem += t;
      }
      smk.dengar = sem; gambarSimak();
    };
    r.onerror = (e) => { if (e.error === 'not-allowed' || e.error === 'service-not-allowed') { berhentiSimak(); smk.pesan = e.pesan || 'Izinkan mikrofon untuk halaman ini, lalu coba lagi.'; gambarSimak(); } };
    if (NATIVE) { try { r.start(); } catch (e) {} return; }
    r.onend = () => { if (smk.jalan && smk.rec === r) { if (++smk.gagal > 40) { smk.jalan = false; gambarSimak(); } else setTimeout(jalankan, 250); } };
    try { r.start(); } catch (e) {}
  };
  jalankan(); gambarSimak();
}
function berhentiSimak() { smk.jalan = false; const r = smk.rec; smk.rec = null; if (r) { r.onend = null; try { r.abort(); } catch (e) {} } smk.dengar = ''; }
function gambarSimak() {
  if (tab !== 'rekam' || rek.mode !== 'simak') return;
  if (!D) { APP.innerHTML = `<section class="smk">${pilihMode()}<p class="soft">Memuat mushaf…</p></section>`; return; }
  if (!smk.kata.length) siapkanSimak();
  const S0 = D.S[smk.surah - 1], a0 = awalSurah(smk.surah);
  const ayatKini = smk.kata[Math.min(smk.pos, smk.kata.length - 1)]?.ayat;
  const tanpaSR = !SR;
  const opsi = D.S.map((x, i) => `<option value="${i + 1}"${i + 1 === smk.surah ? ' selected' : ''}>${i + 1}. ${esc(x[1])}</option>`).join('');
  const ayatOps = (v) => Array.from({ length: S0[2] }, (_, i) => `<option${i + 1 === v ? ' selected' : ''}>${i + 1}</option>`).join('');
  let isi = '';
  // ayat yang belum dibaca tidak ditampilkan sama sekali; kata muncul satu per satu saat dibaca
  const semua = smk.selesai;
  const batasAyat = semua ? smk.sampai : (smk.pos > 0 || smk.jalan ? ayatKini : smk.dari - 1);
  for (let a = smk.dari; a <= batasAyat; a++) {
    const kata = smk.kata.filter((x) => x.ayat === a);
    const asli = D.V[a0 + a - 1][0].split(/\s+/);
    const html = asli.map((w, i) => {
      const k = kata.find((x) => x.i === i);
      if (!semua && k && !k.ok) return '';
      if (!semua && !k && a === ayatKini && !kata.some((x) => x.ok && x.i > i)) return '';
      return `<span class="${k ? 'ok' : 'tanda'} muncul">${esc(w)}</span>`;
    }).filter(Boolean).join(' ');
    isi += `<div class="sa${a === ayatKini && smk.jalan ? ' kini' : ''}${a === smk.ayatSalah ? ' salah' : ''}" id="sa-${a}"><span class="no">${a}</span><p lang="ar" dir="rtl">${html || '<span class="tunggu">…</span>'}</p></div>`;
  }
  if (!isi) isi = `<p class="kosong-simak">Ayat akan muncul satu per satu saat kamu membacanya.</p>`;
  const benar = smk.kata.filter((x) => x.ok).length, persen = smk.kata.length ? Math.round(benar / smk.kata.length * 100) : 0;
  APP.innerHTML = `<section class="smk">${pilihMode()}
<div class="atur-simak"><label>Surah<select id="sm-surah"${smk.jalan ? ' disabled' : ''}>${opsi}</select></label>
<label>Dari ayat<select id="sm-dari"${smk.jalan ? ' disabled' : ''}>${ayatOps(smk.dari)}</select></label>
<label>Sampai<select id="sm-sampai"${smk.jalan ? ' disabled' : ''}>${ayatOps(smk.sampai)}</select></label></div>
<div class="status-simak"><div class="bar"><i style="width:${persen}%"></i></div><span>${benar} dari ${smk.kata.length} kata · ${smk.salah} koreksi</span></div>
${smk.pesan ? `<p class="pesan${smk.ayatSalah > 0 ? ' merah' : ''}" role="alert">${esc(smk.pesan)}</p>` : ''}
${tanpaSR ? `<p class="pesan">${DI_ANDROID ? 'Simak hafalan berjalan di Chrome.' : WEB ? 'Browser ini belum bisa mendengar bacaan Arab. Pakai Chrome terbaru.' : 'Simak hafalan berjalan di Chrome: buka jagapatner.my.id/pengingat/ibadah/#simak di Chrome.'}</p>${DI_ANDROID ? `<a class="btn main" href="${KE_CHROME_SIMAK}">Buka di Chrome</a>` : ''}` : ''}
<div class="mushaf-simak">${isi}</div>
<div class="kontrol-simak">${smk.dengar ? `<span class="dengar" lang="ar" dir="rtl">${esc(smk.dengar)}</span>` : `<span class="soft">${smk.jalan ? 'Mulai baca dari ayat ' + (ayatKini || smk.dari) + '. Ayat berikutnya muncul setelah kamu membacanya.' : 'Pilih surah dan ayat, lalu tekan Mulai simak.'}</span>`}
<button class="btn ${smk.jalan ? '' : 'main'}" data-ak="${smk.jalan ? 'simakStop' : 'simakMulai'}"${tanpaSR ? ' disabled' : ''}>${smk.jalan ? 'Berhenti' : smk.selesai || smk.pos ? 'Ulang dari awal' : 'Mulai simak'}</button></div></section>`;
  const k = APP.querySelector('.sa.kini') || APP.querySelector('.sa.salah');
  if (k) k.scrollIntoView({ block: 'nearest' });
}

/* ---------- Versi HP/web: pengganti jembatan aplikasi Mac ---------- */
const wrek = { rec: null, stream: null, chunks: [], blob: null };
async function webKirim(o) {
  switch (o.aksi) {
    case 'bel': {                       // dicatat, lalu Jagaku menjadikannya pengingat (sinkron ke Android & Mac)
      lokal.set('jagaku-ibadah-bel', bel);
      const s = S.find((x) => x.id === o.id), p = lokal.get('jagaku-ibadah-antre', {});
      p[o.id] = { on: !!o.on, t: s ? jam(s) : '', n: s ? s.n : o.id };
      lokal.set('jagaku-ibadah-antre', p); return null;
    }
    case 'tautan': if (DI_ANDROID) location.href = o.url; else window.open(o.url, '_blank', 'noopener'); return null;
    case 'rekamMulai': return webRekamMulai();
    case 'rekamSelesai': return webRekamSelesai();
    case 'finder': return webBagikan();
    default: return null;
  }
}
async function webRekamMulai() {
  try {
    wrek.stream = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: true } });
  } catch (e) {
    return DI_ANDROID ? { ok: false, chrome: true, galat: 'Di aplikasi Jagaku Android, merekam dilakukan lewat Chrome.' }
                      : { ok: false, galat: 'Izinkan mikrofon untuk halaman ini, lalu coba lagi.' };
  }
  wrek.chunks = [];
  try { wrek.rec = new MediaRecorder(wrek.stream); } catch (e) { wrek.stream.getTracks().forEach((t) => t.stop()); return { ok: false, galat: 'Browser ini belum bisa merekam. Coba Chrome atau Safari terbaru.' }; }
  wrek.rec.ondataavailable = (e) => { if (e.data && e.data.size) wrek.chunks.push(e.data); };
  try {
    const ac = rek.ac || (rek.ac = new AudioContext()), an = ac.createAnalyser(); an.fftSize = 512;
    ac.createMediaStreamSource(wrek.stream).connect(an);
    const buf = new Uint8Array(an.fftSize);
    const lv = () => { if (!wrek.rec || wrek.rec.state !== 'recording') return; an.getByteTimeDomainData(buf); let m = 0; for (const v of buf) m = Math.max(m, Math.abs(v - 128)); window.Jagaku.level(Math.min(1, m / 60)); requestAnimationFrame(lv); };
    requestAnimationFrame(lv);
  } catch (e) {}
  wrek.rec.start(1000);
  return { ok: true };
}
function webRekamSelesai() {
  return new Promise((res) => {
    if (!wrek.rec) return res(null);
    const r = wrek.rec;
    r.onstop = () => {
      wrek.stream.getTracks().forEach((t) => t.stop());
      const b = new Blob(wrek.chunks, { type: r.mimeType || 'audio/webm' });
      wrek.rec = null; window.Jagaku.level(0);
      res(b.size ? { url: URL.createObjectURL(b) } : { galat: 'Rekaman kosong. Coba lagi.' });
    };
    r.stop();
  });
}
async function webBagikan() {
  if (!wrek.blob) return null;
  const f = new File([wrek.blob], rek.simpan || 'Bacaan Jagaku.wav', { type: 'audio/wav' });
  try {
    if (navigator.canShare && navigator.canShare({ files: [f] })) { await navigator.share({ files: [f], title: 'Bacaan Quran' }); return null; }
  } catch (e) { if (e && e.name === 'AbortError') return null; }
  const a = document.createElement('a'); a.href = URL.createObjectURL(f); a.download = f.name;
  document.body.append(a); a.click(); a.remove();
  return null;
}

window.Jagaku = {
  tampil(t, id) {
    if (tab === 'rekam' && t !== 'rekam') { henti(); berhentiSimak(); }
    if (t === 'simak') { t = 'rekam'; rek.mode = 'simak'; }
    tab = t;
    if (t === 'sunnah') { sun.id = id || (S.length ? sekarang() : ''); sun.i = 0; sun.bag = 0; }
    if (t === 'quran' && id === 'lanjut' && D) return buka(berikut());
    if (t === 'quran' && id === 'lanjut') lihat.nanti = true;
    gambar();
  },
  segarkan(o) { if (SEMUA.length) saring(); waktu = o.waktu || waktu; bel = o.bel || bel; if (o.sholat) sholat = o.sholat; if (o.kota) kota = o.kota; if (o.jadwalku) jadwalku = o.jadwalku; if (o.tema != null) document.documentElement.dataset.tema = o.tema; if (tab === 'sunnah') gambarSunnah(); },
  level(v) { const m = APP.querySelector('.mic'); if (m) m.style.setProperty('--lv', v); }
};
document.documentElement.dataset.tema = MULAI.tema || '';
if (WEB) document.addEventListener('visibilitychange', () => { if (!document.hidden) { susun(); if (tab === 'sunnah' && !sun.atur) gambarSunnah(); } });
const siapS = fetch('sunnah.json').then((r) => r.json()).then((x) => { SEMUA = x; saring(); if (!sun.id) sun.id = sekarang(); if (tab === 'sunnah') gambarSunnah(); });
const siapQ = fetch('quran.json').then((r) => r.json()).then(async (x) => {
  x.V.forEach((v) => { v[0] = v[0].replace(/ ([\u06D6-\u06DC\u06E9])/g, '\u00a0$1'); });
  try { await Promise.all([document.fonts.load("20px Madinah", 'ٱللَّهِ'), document.fonts.load("20px 'Amiri Quran'", '۪'), document.fonts.load('20px Amiri', 'سورة')]); } catch (e) {}
  D = x; if (tab === 'rekam' && rek.mode === 'simak') gambarSimak();
  if (tab === 'quran') { if (lihat.nanti) { lihat.nanti = false; buka(berikut()); } else gambarQuran(); }
}).catch(() => { galat = 'Quran belum bisa dibuka. Tutup lalu buka lagi Jagaku.'; if (tab === 'quran') gambarQuran(); });
window.Jagaku.simakDengar = simakDengar;
window.SIAP = Promise.all([siapS, siapQ]);
window.Jagaku.tampil(MULAI.tab || (location.hash.slice(1) || 'sunnah'), MULAI.id);
