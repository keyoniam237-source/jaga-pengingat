// Jaga Pengingat — notifikasi web push (HP/browser), dipanggil pg_cron setiap menit.
// - POST dengan header x-cron-secret  -> kirim semua notifikasi yang jatuh tempo
// - POST {action:'test', key}         -> kirim notifikasi uji ke perangkat milik akun itu
import webpush from "npm:web-push@3.6.7";
import { dueEvents } from "./events.js";

const URL_ = Deno.env.get("SUPABASE_URL")!;
const SR = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type", "Access-Control-Allow-Methods": "POST, OPTIONS" };
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...cors, "content-type": "application/json" } });

async function rpc(fn: string, args: unknown) {
  const r = await fetch(URL_ + "/rest/v1/rpc/" + fn, { method: "POST", headers: { apikey: SR, Authorization: "Bearer " + SR, "Content-Type": "application/json" }, body: JSON.stringify(args) });
  const t = await r.text();
  if (!r.ok) throw new Error(t.slice(0, 300));
  return t ? JSON.parse(t) : null;
}

let vapidReady = false;
async function ensureVapid() {
  if (vapidReady) return;
  const v = await rpc("jt_push_vapid", {});
  if (!v?.pub || !v?.priv) throw new Error("VAPID belum diatur");
  webpush.setVapidDetails("https://jagapatner.my.id", v.pub, v.priv);
  vapidReady = true;
}

const ICONS: Record<string, string> = {
  pr: "/pengingat/maskot-pr.png", ujian: "/pengingat/maskot-ujian.png", selesai: "/pengingat/maskot-selesai.png",
};
function payload(title: string, body: string, tag: string, icon?: string) {
  return JSON.stringify({
    title, body, tag, url: "/pengingat/",
    icon: (icon && ICONS[icon]) || "/pengingat/icon-192.png",
    badge: "/pengingat/badge-72.png",
  });
}

async function send(sub: any, data: string, secret?: string) {
  try {
    await webpush.sendNotification(sub, data, { TTL: 600, urgency: "high" });
    return true;
  } catch (e) {
    const code = (e as { statusCode?: number }).statusCode;
    if ((code === 404 || code === 410) && secret) await rpc("pr_push_drop", { p_secret: secret, p_endpoint: sub.endpoint }).catch(() => {});
    return false;
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method" }, 405);
  try {
    const secret = req.headers.get("x-cron-secret") || "";
    if (!secret) {
      // notifikasi uji dari aplikasi
      const b = await req.json().catch(() => ({}));
      if (b.action !== "test" || typeof b.key !== "string" || b.key.length < 32) return json({ error: "bad request" }, 400);
      let mine;
      try { mine = await rpc("pr_push_my_subs", { p_key: b.key }); }
      catch (_) { return json({ ok: false, error: "Sesi berakhir. Silakan masuk lagi." }); }
      await ensureVapid();
      let sent = 0;
      for (const s of mine?.subs || []) if (await send(s, payload("Notifikasi aktif", "Pak Jaga akan mengingatkan jadwal, sholat, PR & ujian di HP ini.", "jp-test", "selesai"))) sent++;
      return json({ ok: true, sent });
    }

    let data;
    try { data = await rpc("pr_push_data", { p_secret: secret }); }
    catch (e) { return String(e).includes("BUKAN_CRON") ? json({ error: "forbidden" }, 403) : json({ error: String(e) }, 500); }
    const accounts: any[] = data?.accounts || [];
    if (!accounts.length) return json({ ok: true, sent: 0 });

    // kumpulkan semua notifikasi jatuh tempo, lalu klaim (anti dobel)
    const jobs: { key: string; subs: any[]; ev: any }[] = [];
    for (const a of accounts) {
      const subs = (a.subs || []).filter((s: any) => s?.sub?.endpoint);
      if (!subs.length) continue;
      const tz = Number(subs[0].tz) || 420;
      for (const ev of dueEvents(a, tz)) jobs.push({ key: ev.key, subs: subs.map((s: any) => s.sub), ev });
    }
    if (!jobs.length) return json({ ok: true, sent: 0 });
    const fresh: string[] = await rpc("pr_push_claim", { p_secret: secret, p_keys: jobs.map((j) => j.key) }) || [];
    const ok = new Set(fresh);
    await ensureVapid();
    let sent = 0;
    await Promise.all(jobs.filter((j) => ok.has(j.key)).flatMap((j) =>
      j.subs.map(async (s) => { if (await send(s, payload(j.ev.title, j.ev.body, j.key, j.ev.icon), secret)) sent++; })));
    return json({ ok: true, due: jobs.length, sent });
  } catch (e) {
    console.error(e);
    return json({ error: String(e) }, 500);
  }
});
