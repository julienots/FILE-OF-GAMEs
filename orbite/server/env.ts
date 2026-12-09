// Charge orbite/.env s'il existe (les variables déjà définies dans l'environnement restent prioritaires).
try {
  process.loadEnvFile('.env');
} catch {
  /* pas de fichier .env : configuration par variables d'environnement uniquement */
}
