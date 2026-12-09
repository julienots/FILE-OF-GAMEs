import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import { App } from './App';
import './styles.css';
import { isNative } from './api';

// Cache hors ligne (service worker) : utile pour la PWA web, nuisible dans l'APK où il servait
// l'ancienne interface après une mise à jour. Dans l'APK : désinscription et purge des caches.
if ('serviceWorker' in navigator) {
  if (isNative()) {
    void navigator.serviceWorker.getRegistrations().then(async (regs) => {
      if (!regs.length) return;
      await Promise.all(regs.map((r) => r.unregister()));
      if ('caches' in window) await Promise.all((await caches.keys()).map((k) => caches.delete(k)));
      location.reload();
    });
  } else if (import.meta.env.PROD) {
    window.addEventListener('load', () => void navigator.serviceWorker.register('/sw.js', { scope: '/' }));
  }
}

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App />
  </StrictMode>,
);
