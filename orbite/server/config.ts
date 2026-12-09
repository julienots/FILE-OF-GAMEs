import 'node:process';

const bool = (v: string | undefined, d = false) => (v == null || v === '' ? d : ['1', 'true', 'yes', 'on'].includes(v.toLowerCase()));
const num = (v: string | undefined, d: number) => (v == null || v === '' || isNaN(Number(v)) ? d : Number(v));

export interface Config {
  port: number;
  host: string;
  databaseUrl: string;
  sessionTtlHours: number;
  authRateLimitPerMin: number;
  corsOrigins: string[];
  enableDevTools: boolean;
  engines: boolean;
  providers: {
    coinbase: { enabled: boolean; wsUrl: string; restUrl: string };
    twelvedata: { apiKey: string | null; creditsPerMinute: number; realtimeExchanges: string[]; restUrl: string };
    demo: { enabled: boolean };
    yahoo: { enabled: boolean };
  };
  vapid: { publicKey: string | null; privateKey: string | null; subject: string };
  anthropic: { apiKey: string | null; model: string };
  broker: { alpaca: { enabled: boolean; keyId: string | null; secret: string | null; baseUrl: string } };
  sim: { defaultCash: string; defaultCurrency: string };
}

export function loadConfig(env: NodeJS.ProcessEnv = process.env): Config {
  return {
    port: num(env.PORT, 8787),
    host: env.HOST ?? '0.0.0.0',
    databaseUrl: env.DATABASE_URL ?? 'postgres://postgres@127.0.0.1:5432/orbite',
    sessionTtlHours: num(env.SESSION_TTL_HOURS, 24 * 30),
    authRateLimitPerMin: num(env.AUTH_RATE_LIMIT_PER_MIN, 10),
    corsOrigins: (env.CORS_ORIGINS ?? 'capacitor://localhost,http://localhost,https://localhost').split(',').map((s) => s.trim()).filter(Boolean),
    enableDevTools: bool(env.ENABLE_DEV_TOOLS),
    engines: bool(env.RUN_ENGINES, true),
    providers: {
      coinbase: {
        enabled: bool(env.COINBASE_ENABLED, true),
        wsUrl: env.COINBASE_WS_URL ?? 'wss://ws-feed.exchange.coinbase.com',
        restUrl: env.COINBASE_REST_URL ?? 'https://api.exchange.coinbase.com',
      },
      twelvedata: {
        apiKey: env.TWELVEDATA_API_KEY || null,
        creditsPerMinute: num(env.TWELVEDATA_CREDITS_PER_MINUTE, 8),
        realtimeExchanges: (env.TWELVEDATA_REALTIME_EXCHANGES ?? 'NASDAQ,NYSE,NYSE ARCA,CBOE,FOREX,CRYPTO').split(',').map((s) => s.trim().toUpperCase()),
        restUrl: env.TWELVEDATA_REST_URL ?? 'https://api.twelvedata.com',
      },
      demo: { enabled: bool(env.DEMO_PROVIDER, true) },
      // Yahoo Finance : API non officielle sans clé (matières premières, indices, taux, actions hors US).
      yahoo: { enabled: bool(env.YAHOO_ENABLED, true) },
    },
    vapid: { publicKey: env.VAPID_PUBLIC_KEY || null, privateKey: env.VAPID_PRIVATE_KEY || null, subject: env.VAPID_SUBJECT ?? 'mailto:admin@localhost' },
    anthropic: { apiKey: env.ANTHROPIC_API_KEY || null, model: env.ANTHROPIC_MODEL ?? 'claude-opus-5-5' },
    broker: {
      alpaca: {
        enabled: bool(env.ALPACA_ENABLED),
        keyId: env.ALPACA_KEY_ID || null,
        secret: env.ALPACA_SECRET_KEY || null,
        baseUrl: env.ALPACA_BASE_URL ?? 'https://paper-api.alpaca.markets',
      },
    },
    sim: { defaultCash: env.SIM_DEFAULT_CASH ?? '100000', defaultCurrency: env.SIM_DEFAULT_CURRENCY ?? 'USD' },
  };
}
