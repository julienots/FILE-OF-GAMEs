// Service worker « d'effacement » livré dans l'APK à la place du cache PWA.
// Une ancienne APK avait enregistré un service worker qui servait l'interface en cache, y compris
// après mise à jour. Le navigateur revérifie /sw.js à chaque lancement : cette version vide tous
// les caches, se désinscrit et recharge les fenêtres sur l'interface réellement installée.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      for (const k of await caches.keys()) await caches.delete(k);
      await self.registration.unregister();
      for (const c of await self.clients.matchAll({ type: 'window' })) c.navigate(c.url);
    })(),
  );
});
