/* Versanddienst für die Benachrichtigungen des Haushaltsplaners (Cloudflare Worker, läuft jede Minute).
   Die App legt geplante Benachrichtigungen unter households/<Code>/push/queue ab und die Handys
   ihre Anmeldung unter push/subs. Hier wird nur verschickt, was fällig ist.
   Secret HAUSHALT_CODE: der Haushalts-Code (steht nicht im Repo). */
import { sendPush } from "./webpush.js";
const DB = "https://haushaltsplaner-102ae-default-rtdb.europe-west1.firebasedatabase.app";
const APP = "https://emvayyy.github.io/haushaltsplaner/";
const STALE = 3 * 3600e3;   // ältere Erinnerungen nicht mehr nachschicken

export async function run(env, now = Date.now(), f = fetch){
  const base = `${DB}/households/${env.HAUSHALT_CODE}`;
  const get = async p => (await f(`${base}/${p}.json`)).json();
  const push = await get("push");
  if (!push?.vapid || !push.subs) return { sent: 0 };
  const due = Object.entries(push.queue || {}).filter(([, q]) => q && q.at <= now).sort((x, y) => x[1].at - y[1].at);
  const upd = {}; let sent = 0;
  for (const [id, q] of due){
    upd[`queue/${id}`] = null; upd[`sent/${id}`] = now;
    if (now - q.at > STALE) continue;
    if (q.unless && await get(q.unless)) continue;   // schon erledigt
    const payload = JSON.stringify({ title: q.title, body: q.body || "", tag: q.tag || id, url: APP + "#" + env.HAUSHALT_CODE });
    for (const [sid, s] of Object.entries(push.subs)){
      if (!s?.sub?.endpoint) continue;
      if (q.dev ? q.dev !== sid : (q.to !== "ab" && q.to !== s.who)) continue;
      if (!q.dev && s.prefs?.[q.kind] === false) continue;
      try {
        const r = await sendPush(s.sub, payload, push.vapid, APP, f);
        if (r.status === 404 || r.status === 410) upd[`subs/${sid}`] = null;   // Anmeldung abgelaufen
        else if (r.ok) sent++;
        else upd[`subs/${sid}/err`] = `${r.status} ${(await r.text()).slice(0, 120)}`;
      } catch (e) { upd[`subs/${sid}/err`] = String(e).slice(0, 120); }
    }
  }
  for (const [id, t] of Object.entries(push.sent || {})) if (now - t > 4 * 864e5) upd[`sent/${id}`] = null;
  if (!push.worker || now - push.worker > 30 * 60e3) upd.worker = now;   // Lebenszeichen für die App
  if (Object.keys(upd).length) await f(`${base}/push.json?x-http-method-override=PATCH`, { method: "POST", body: JSON.stringify(upd) });
  return { sent, handled: due.length };
}
export default {
  async scheduled(ev, env, ctx){
    try { await run(env); }
    catch (e) {   // Fehler in der Datenbank sichtbar machen (kein Zugriff auf Cloudflare-Logs nötig)
      await fetch(`${DB}/households/${env.HAUSHALT_CODE}/push.json?x-http-method-override=PATCH`, { method: "POST", body: JSON.stringify({ workerErr: `${Date.now()} ${String(e?.stack || e).slice(0, 400)}` }) }).catch(() => {});
    }
  },
  async fetch(){ return new Response("ok"); },
};
