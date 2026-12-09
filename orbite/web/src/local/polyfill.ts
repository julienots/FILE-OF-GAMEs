// Doit être importé avant le code serveur : certaines routes lisent process.env.
(globalThis as any).process ??= { env: {} };
