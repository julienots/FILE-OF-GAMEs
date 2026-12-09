import type { CapacitorConfig } from '@capacitor/cli';

// Coquille Android : l'interface web compilée (dist/) est embarquée dans l'APK ; les données
// viennent du serveur ORBITE dont l'adresse est saisie au premier lancement (ou VITE_DEFAULT_SERVER).
// Schéma http : permet de joindre un serveur ORBITE en http sur le réseau local (développement).
const config: CapacitorConfig = {
  appId: 'app.orbite.terminal',
  appName: 'ORBITE',
  webDir: 'dist',
  android: { allowMixedContent: true },
  server: { androidScheme: 'http', cleartext: true },
  backgroundColor: '#0e1113',
};

export default config;
