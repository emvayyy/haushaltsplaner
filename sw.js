/* Service Worker nur für Benachrichtigungen (kein Cache, damit Updates wie bisher über version.txt laufen) */
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", e => e.waitUntil(self.clients.claim()));
self.addEventListener("push", e => {
  let d = {}; try { d = e.data.json(); } catch { d = { title: e.data?.text() || "Haushalt" }; }
  e.waitUntil(self.registration.showNotification(d.title || "Haushalt", { body: d.body || "", tag: d.tag, icon: "icon-192.png", badge: "icon-192.png", data: { url: d.url } }));
});
self.addEventListener("notificationclick", e => {
  e.notification.close();
  e.waitUntil((async () => {
    const all = await self.clients.matchAll({ type: "window", includeUncontrolled: true });
    if (all[0]) return all[0].focus();
    return self.clients.openWindow(e.notification.data?.url || self.registration.scope);
  })());
});
