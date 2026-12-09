import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { VitePWA } from 'vite-plugin-pwa';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('.', import.meta.url));
const shim = (f: string) => fileURLToPath(new URL(`./src/local/shims/${f}`, import.meta.url));

export default defineConfig({
  root,
  build: { outDir: fileURLToPath(new URL('../dist', import.meta.url)), emptyOutDir: true, chunkSizeWarningLimit: 900 },
  // Mode autonome : le code serveur partagé est empaqueté dans l'application ; les modules
  // Node sont remplacés par des équivalents navigateur (aucune clé ni secret n'y figure).
  resolve: {
    alias: {
      'node:crypto': shim('node-crypto.ts'),
      'node:util': shim('node-util.ts'),
      'node:process': shim('node-process.ts'),
      'node:events': 'events',
      ws: shim('ws.ts'),
      pg: shim('empty.ts'),
      'web-push': shim('empty.ts'),
      '@anthropic-ai/sdk': shim('empty.ts'),
    },
  },
  optimizeDeps: { exclude: ['@electric-sql/pglite'] },
  worker: { format: 'es' },
  server: { fs: { allow: ['..'] }, port: 5173, proxy: { '/api': { target: 'http://localhost:8787', changeOrigin: false } } },
  plugins: [
    react(),
    VitePWA({
      registerType: 'autoUpdate',
      // Enregistrement manuel (main.tsx) : jamais dans l'APK, où l'interface est déjà locale.
      injectRegister: null,
      includeAssets: ['icons/*.png', 'push-sw.js'],
      manifest: {
        name: 'ORBITE — terminal de marchés',
        short_name: 'ORBITE',
        lang: 'fr',
        start_url: '/',
        display: 'standalone',
        orientation: 'any',
        background_color: '#0e1113',
        theme_color: '#0e1113',
        icons: [
          { src: '/icons/icon-192.png', sizes: '192x192', type: 'image/png' },
          { src: '/icons/icon-512.png', sizes: '512x512', type: 'image/png' },
          { src: '/icons/icon-512-maskable.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' },
        ],
      },
      workbox: {
        // Coquille hors ligne uniquement : les données de marché ne sont JAMAIS servies depuis un cache.
        globPatterns: ['**/*.{js,css,html,png,svg}'],
        globIgnores: ['**/pglite*', '**/runtime-*', '**/*.wasm', '**/*.data'],
        maximumFileSizeToCacheInBytes: 4_000_000,
        navigateFallbackDenylist: [/^\/api\//],
        importScripts: ['push-sw.js'],
        runtimeCaching: [],
      },
    }),
  ],
});
