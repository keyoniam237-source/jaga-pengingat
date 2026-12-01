// Jagaku — hitung notifikasi yang jatuh tempo (dipakai edge function jp-push).
// Semua waktu dihitung dalam milidetik UTC; tz = selisih menit zona pengguna (WIB = 420).

const pad = (n) => String(n).padStart(2, '0');
const DAYS = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];

export function localParts(ms, tz) {
  const d = new Date(ms + tz * 60000);
  const y = d.getUTCFullYear(), m = d.getUTCMonth() + 1, day = d.getUTCDate();
  return { y, m, d: day, wd: d.getUTCDay() + 1, key: `${y}-${pad(m)}-${pad(day)}` };
}
const at = (p, h, mi, tz) => Date.UTC(p.y, p.m - 1, p.d, h, mi) - tz * 60000;
const shift = (p, days, tz) => localParts(Date.UTC(p.y, p.m - 1, p.d, 12) - tz * 60000 + days * 864e5, tz);
const hm = (ms, tz) => { const d = new Date(ms + tz * 60000); return pad(d.getUTCHours()) + ':' + pad(d.getUTCMinutes()); };
const mins = (s) => { const r = /^(\d{1,2}):(\d{2})$/.exec(s || ''); return r ? +r[1] * 60 + +r[2] : null; };

// ---- waktu sholat (Kemenag; sama dengan aplikasi Mac & HP) ----
export function prayerTimes(p, local, pr) {
  const r = Math.PI / 180, dsin = (d) => Math.sin(d * r), dcos = (d) => Math.cos(d * r);
  const fix = (a, b) => { a = a - b * Math.floor(a / b); return a < 0 ? a + b : a; };
  let y = local.y, m = local.m; const d = local.d;
  if (m <= 2) { y -= 1; m += 12; }
  const A = Math.floor(y / 100), B = 2 - A + Math.floor(A / 4);
  const jDate = Math.floor(365.25 * (y + 4716)) + Math.floor(30.6001 * (m + 1)) + d + B - 1524.5 - pr.longitude / (15 * 24);
  const sun = (jd) => { const D = jd - 2451545, g = fix(357.529 + .98560028 * D, 360), q = fix(280.459 + .98564736 * D, 360), L = fix(q + 1.915 * dsin(g) + .02 * dsin(2 * g), 360), e = 23.439 - .00000036 * D, RA = Math.atan2(dcos(e) * dsin(L), dcos(L)) / r / 15; return { decl: Math.asin(dsin(e) * dsin(L)) / r, eqt: q / 15 - fix(RA, 24) }; };
  const mid = (t) => fix(12 - sun(jDate + t / 24).eqt, 24);
  const ang = (a, t, ccw) => { const dc = sun(jDate + t / 24).decl, x = (-dsin(a) - dsin(dc) * dsin(pr.latitude)) / (dcos(dc) * dcos(pr.latitude)); const h = Math.acos(Math.max(-1, Math.min(1, x))) / r / 15; return mid(t) + (ccw ? -h : h); };
  const asr = (t) => { const dc = sun(jDate + t / 24).decl; return ang(-Math.atan(1 / (1 + Math.tan(Math.abs(pr.latitude - dc) * r))) / r, t); };
  const raw = [['Subuh', ang(pr.fajrAngle, 5, true)], ['Dzuhur', mid(12)], ['Ashar', asr(13)], ['Maghrib', ang(.833, 18)], ['Isya', ang(pr.ishaAngle, 18)]];
  const start = Date.UTC(local.y, local.m - 1, local.d) - pr.timezone * 3600e3;
  return raw.map(([n, h]) => ({ name: n, t: Math.round((start + (h + pr.timezone - pr.longitude / 15 + pr.ihtiyat / 60) * 3600e3) / 60000) * 60000 }));
}

// tanggal Hijriah (Umm al-Qura) + koreksi hari
function hijri(local, offset) {
  try {
    const f = new Intl.DateTimeFormat('en-u-ca-islamic-umalqura', { day: 'numeric', month: 'numeric', timeZone: 'UTC' });
    const parts = f.formatToParts(new Date(Date.UTC(local.y, local.m - 1, local.d + (offset || 0), 12)));
    return { day: +parts.find((x) => x.type === 'day').value, month: +parts.find((x) => x.type === 'month').value };
  } catch (_) { return { day: 0, month: 0 }; }
}

const PRAYER_DEFAULT = { enabled: true, city: 'Jakarta', latitude: -6.2088, longitude: 106.8456, timezone: 7, zoneLabel: 'WIB', userName: '', minutesBefore: 0, fajrAngle: 20, ishaAngle: 18, ihtiyat: 2, puasaSunnah: true, ramadhanMode: true, sahurMinutes: 60, eveningHour: 20, hijriOffset: 0 };

/** Semua notifikasi satu akun untuk "hari ini" (zona tz). Setiap event: {key, t, title, body, icon?} */
export function eventsFor(account, tz) {
  const now = Date.now();
  const today = localParts(now, tz), tomorrow = shift(today, 1, tz), in3 = shift(today, 3, tz);
  const items = account.items || [];
  const list = (k) => items.filter((i) => i.kind === k).map((i) => Object.assign({}, i.data, { id: i.id }));
  const ev = [];
  const add = (id, t, title, body, icon) => ev.push({ key: `${account.id}:${today.key}:${id}`, t, title, body, icon });

  // 1) Jadwal & alarm
  for (const r of list('reminder')) {
    if (r.enabled === false || !(r.days || []).includes(today.wd)) continue;
    add('r-' + r.id, at(today, r.hour || 0, r.minute || 0, tz), r.title || 'Pengingat',
      [r.message, r.note && 'Catatan: ' + r.note].filter(Boolean).join(' · ') || 'Waktunya!');
  }

  // 2) Sholat & puasa (pakai zona & kota dari pengaturan sholat)
  const pset = items.find((i) => i.kind === 'setting' && i.id === 'prayer');
  const pr = Object.assign({}, PRAYER_DEFAULT, (pset && pset.data) || {});
  if (pr.enabled) {
    const ptz = Math.round(pr.timezone * 60);
    const pToday = localParts(now, ptz), pTomorrow = shift(pToday, 1, ptz);
    const times = prayerTimes(null, pToday, pr);
    const hToday = hijri(pToday, pr.hijriOffset);
    const ramadhan = pr.ramadhanMode && hToday.month === 9;
    const who = (pr.userName || account.name || '').trim();
    for (const x of times) {
      const isJumat = x.name === 'Dzuhur' && pToday.wd === 6;
      const nm = isJumat ? 'Jumat' : x.name;
      if (ramadhan && x.name === 'Maghrib') {
        add('p-buka', x.t, 'Waktunya berbuka puasa', `Maghrib ${hm(x.t, ptz)} ${pr.zoneLabel} · ${pr.city} · Selamat berbuka`);
        continue;
      }
      const fire = x.t - (pr.minutesBefore || 0) * 60000;
      add('p-' + x.name, fire, pr.minutesBefore > 0 ? `${pr.minutesBefore} menit lagi Sholat ${nm}` : `Waktunya Sholat ${nm}`,
        `${hm(x.t, ptz)} ${pr.zoneLabel} · ${pr.city} · Yuk sholat ${nm} dulu${who ? ', ' + who : ''}`);
    }
    if (ramadhan) {
      const subuh = times[0].t;
      add('p-sahur', subuh - (pr.sahurMinutes || 60) * 60000, 'Waktunya sahur', `Subuh pukul ${hm(subuh, ptz)} ${pr.zoneLabel} · semoga puasanya lancar`);
      add('p-imsak', subuh - 600000, 'Imsak', `10 menit lagi Subuh (${hm(subuh, ptz)} ${pr.zoneLabel})`);
    }
    if (pr.puasaSunnah) {
      const h = hijri(pTomorrow, pr.hijriOffset);
      const forbidden = h.month === 9 || (h.month === 10 && h.day === 1) || (h.month === 12 && h.day >= 10 && h.day <= 13);
      if (!forbidden) {
        const why = [];
        if (pTomorrow.wd === 2) why.push('Senin');
        if (pTomorrow.wd === 5) why.push('Kamis');
        if (h.day >= 13 && h.day <= 15) why.push('Ayyamul Bidh');
        if (h.month === 12 && h.day === 9) why.push('Arafah');
        if (h.month === 1 && h.day === 9) why.push("Tasu'a");
        if (h.month === 1 && h.day === 10) why.push('Asyura');
        if (why.length) add('f-sunnah', at(pToday, Math.min(23, pr.eveningHour || 20), 0, ptz), 'Besok puasa ' + why.join(' & '), 'Jangan lupa niat, dan atur alarm sahur ya');
      }
    }
  }

  // 3) Sekolah
  const schools = list('school');
  const byId = Object.fromEntries(schools.map((s) => [String(s.id).toLowerCase(), s]));
  for (const s of schools) {
    if (s.enabled === false) continue;
    const guru = s.role === 'guru', kerja = s.role === 'kerja';
    for (const l of (s.lessons || []).filter((l) => l.day === today.wd && l.subject)) {
      const m = mins(l.start); if (m == null) continue;
      add('s-' + s.id + '-' + (l.id || l.start), at(today, 0, m - (s.remindMinutes ?? 5), tz),
        guru ? `Mengajar ${l.subject} · ${l.start}` : `${l.subject} mulai ${l.start}`,
        [s.name, l.room && (kerja ? '' : 'Ruang ') + l.room, l.teacher, l.books && (kerja ? 'Siapkan: ' : 'Bawa: ') + l.books].filter(Boolean).join(' · '));
      if (!guru && s.lessonPush !== false) {
        const e = mins(l.end);
        add('sf-' + s.id + '-' + (l.id || l.start), at(today, 0, m, tz), kerja ? `${l.subject} dimulai` : `${l.subject} dimulai · fokus ya`,
          kerja ? [l.teacher && 'Bersama ' + l.teacher, l.room].filter(Boolean).join(' · ') || 'Fokus ke kegiatan ini.' : `Simpan HP dulu dan dengarkan ${l.teacher || 'guru'}. Mr Jaga ingatkan lagi saat selesai.`, 'pr');
        if (e != null && e > m) add('se-' + s.id + '-' + (l.id || l.start), at(today, 0, e + 1, tz), `${l.subject} selesai`,
          kerja ? `Ada tugas lanjutan atau follow-up${l.teacher ? ' dari ' + l.teacher : ''}? Catat di Jagaku supaya tidak lupa.` : `Ada PR, tugas, atau latihan dari ${l.teacher || 'guru'}? Catat di Jagaku supaya tidak lupa.`, 'pr');
      }
    }
    if (s.bringReminder !== false) {
      const tl = (s.lessons || []).filter((l) => l.day === tomorrow.wd && l.subject).sort((a, b) => (mins(a.start) || 0) - (mins(b.start) || 0));
      if (tl.length) {
        const subj = [...new Set(tl.map((l) => l.subject))];
        const books = [...new Set(tl.flatMap((l) => String(l.books || '').split(',').map((x) => x.trim()).filter(Boolean)))];
        add('sb-' + s.id, at(today, Math.min(23, s.bringHour || 19), 0, tz), `${s.name}: siapkan untuk besok`,
          [(kerja ? 'Kegiatan: ' : 'Pelajaran: ') + subj.join(', '), books.length && (kerja ? 'Siapkan: ' : 'Bawa: ') + books.join(', ')].filter(Boolean).join(' · '), 'backpack');
      }
    }
  }

  // 4) PR & ujian (dengan maskot Mr Jaga)
  for (const h of list('homework')) {
    if (h.done) continue;
    const s = byId[String(h.profileId || '').toLowerCase()];
    if (!s || s.enabled === false) continue;
    const eve = Math.min(23, Math.max(1, s.bringHour || 19));
    const what = h.title ? ' · ' + h.title : '';
    const lbl = ({ pr: 'PR', tugas: 'Tugas', latihan: 'Latihan', ujian: 'Ujian', laporan: 'Laporan', rapat: 'Rapat', followup: 'Follow-up' })[h.kind] || 'PR', jam = h.dueTime ? ' pukul ' + h.dueTime : '';
    const kerja = s.role === 'kerja', penting = h.prio ? ' (penting)' : '';
    const subj = h.subject || (h.kind === 'ujian' ? 'ujian' : lbl);
    if (h.kind === 'ujian') {
      if (h.due === in3.key) add('hw3-' + h.id, at(today, eve, 0, tz), `3 hari lagi ujian ${subj}`, `${s.name}${what} · mulai cicil belajar 20 menit hari ini`, 'ujian');
      if (h.due === tomorrow.key) add('hw1-' + h.id, at(today, eve, 0, tz), `Besok ujian ${subj}`, `${s.name}${what} · belajar 30 menit malam ini, lalu tidur cukup`, 'ujian');
      if (h.due === today.key) add('hw0-' + h.id, at(today, 6, 0, tz), `Hari ini ujian ${subj}`, `${s.name}${what} · sarapan dulu & bawa alat tulis. Semangat!`, 'ujian');
    } else {
      if (h.due === tomorrow.key) add('hw1-' + h.id, at(today, eve - 1, 0, tz), `${lbl}${h.subject ? " " + h.subject : ""}${kerja ? ' tenggat besok' : ' dikumpulkan besok'}${jam}${penting}`, `${s.name}${what} · ${kerja ? 'cicil sekarang supaya besok aman' : 'yuk kerjakan sekarang'}`, 'pr');
      if (h.due === today.key) add('hw0-' + h.id, at(today, kerja ? 7 : 6, kerja ? 30 : 15, tz), `${lbl}${h.subject ? " " + h.subject : ""}${kerja ? ' tenggat hari ini' : ' dikumpulkan hari ini'}${jam}${penting}`, `${s.name}${what} · ${kerja ? 'kerjakan yang ini dulu ya' : 'jangan lupa dimasukkan ke tas'}`, 'pr');
    }
  }
  return ev;
}

/** Event yang jatuh tempo dalam jendela (now - windowMs, now] */
export function dueEvents(account, tz, windowMs = 180000) {
  const now = Date.now();
  return eventsFor(account, tz).filter((e) => e.t <= now && e.t > now - windowMs);
}
export { DAYS };
