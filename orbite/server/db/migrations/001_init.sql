-- ORBITE : schéma initial. Montants en NUMERIC (décimales exactes), horodatages en timestamptz (UTC).
-- gen_random_uuid() est natif depuis PostgreSQL 13 : aucune extension requise (compatible PGlite).

CREATE TABLE users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email text NOT NULL UNIQUE,
  password_hash text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE sessions (
  token_hash text PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL
);

CREATE TABLE audit_log (
  id bigserial PRIMARY KEY,
  user_id uuid REFERENCES users(id) ON DELETE SET NULL,
  action text NOT NULL,
  detail jsonb NOT NULL DEFAULT '{}',
  ip text,
  at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE instruments (
  id text PRIMARY KEY,
  symbol text NOT NULL,
  name text NOT NULL,
  asset_class text NOT NULL,
  venue text NOT NULL,
  venue_name text NOT NULL,
  currency text NOT NULL,
  provider text NOT NULL,
  provider_symbol text NOT NULL,
  price_decimals int NOT NULL DEFAULT 2,
  quantity_decimals int NOT NULL DEFAULT 4,
  timezone text NOT NULL,
  session_template text NOT NULL,
  base_asset text,
  quote_asset text,
  underlying_id text REFERENCES instruments(id),
  expiry date,
  multiplier numeric,
  maturity date,
  meta jsonb NOT NULL DEFAULT '{}',
  active boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, provider_symbol, venue)
);
CREATE INDEX instruments_symbol_idx ON instruments (lower(symbol));
CREATE INDEX instruments_name_idx ON instruments (lower(name));

CREATE TABLE preferences (
  user_id uuid PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  data jsonb NOT NULL DEFAULT '{}',
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE watchlists (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name text NOT NULL,
  position int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX watchlists_user_idx ON watchlists (user_id);

CREATE TABLE watchlist_items (
  watchlist_id uuid NOT NULL REFERENCES watchlists(id) ON DELETE CASCADE,
  instrument_id text NOT NULL REFERENCES instruments(id),
  position int NOT NULL DEFAULT 0,
  favorite boolean NOT NULL DEFAULT false,
  added_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (watchlist_id, instrument_id)
);

CREATE TABLE drawings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  instrument_id text NOT NULL REFERENCES instruments(id),
  kind text NOT NULL CHECK (kind IN ('hline','trend','zone','note')),
  data jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX drawings_user_instr_idx ON drawings (user_id, instrument_id);

CREATE TABLE alerts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  instrument_id text NOT NULL REFERENCES instruments(id),
  kind text NOT NULL CHECK (kind IN ('price_above','price_below','cross_up','cross_down','pct_change','volume_above')),
  threshold numeric NOT NULL,
  window_sec int,
  recurring boolean NOT NULL DEFAULT false,
  cooldown_sec int NOT NULL DEFAULT 300,
  active boolean NOT NULL DEFAULT true,
  note text,
  created_at timestamptz NOT NULL DEFAULT now(),
  last_triggered_at timestamptz
);
CREATE INDEX alerts_active_idx ON alerts (instrument_id) WHERE active;

CREATE TABLE alert_triggers (
  id bigserial PRIMARY KEY,
  alert_id uuid NOT NULL REFERENCES alerts(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  event_key text NOT NULL,
  quote_time timestamptz NOT NULL,      -- horodatage fournisseur de la cotation
  detected_at timestamptz NOT NULL DEFAULT now(), -- détection du seuil par le serveur
  notified_at timestamptz,               -- envoi de la notification (l'arrivée sur l'appareil n'est pas mesurable)
  notify_result text,
  price numeric,
  data_status text NOT NULL,
  freshness text NOT NULL,
  message text NOT NULL,
  UNIQUE (alert_id, event_key)
);

CREATE TABLE push_subscriptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  endpoint text NOT NULL UNIQUE,
  keys jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE replay_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  instrument_id text NOT NULL REFERENCES instruments(id),
  timeframe text NOT NULL,
  cursor_index int NOT NULL DEFAULT 0,
  candle_count int NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE replay_candles (
  session_id uuid NOT NULL REFERENCES replay_sessions(id) ON DELETE CASCADE,
  idx int NOT NULL,
  t bigint NOT NULL,
  o numeric NOT NULL, h numeric NOT NULL, l numeric NOT NULL, c numeric NOT NULL,
  v numeric,
  PRIMARY KEY (session_id, idx)
);

CREATE TABLE sim_accounts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('main','replay')),
  name text NOT NULL,
  base_currency text NOT NULL,
  initial_cash numeric NOT NULL,
  replay_session_id uuid REFERENCES replay_sessions(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX sim_accounts_main_uq ON sim_accounts (user_id) WHERE kind = 'main';

CREATE TABLE sim_cash (
  account_id uuid NOT NULL REFERENCES sim_accounts(id) ON DELETE CASCADE,
  currency text NOT NULL,
  amount numeric NOT NULL,
  PRIMARY KEY (account_id, currency)
);

CREATE TABLE sim_positions (
  account_id uuid NOT NULL REFERENCES sim_accounts(id) ON DELETE CASCADE,
  instrument_id text NOT NULL REFERENCES instruments(id),
  currency text NOT NULL,
  qty numeric NOT NULL,
  avg_cost numeric NOT NULL,
  realized_pnl numeric NOT NULL DEFAULT 0,
  opened_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (account_id, instrument_id)
);

CREATE TABLE sim_orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id uuid NOT NULL REFERENCES sim_accounts(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  instrument_id text NOT NULL REFERENCES instruments(id),
  client_ref text NOT NULL,
  side text NOT NULL CHECK (side IN ('buy','sell')),
  type text NOT NULL CHECK (type IN ('market','limit','stop','stop_limit')),
  qty numeric NOT NULL CHECK (qty > 0),
  filled_qty numeric NOT NULL DEFAULT 0,
  avg_fill_price numeric,
  fees numeric NOT NULL DEFAULT 0,
  limit_price numeric,
  stop_price numeric,
  status text NOT NULL CHECK (status IN ('pending','partially_filled','filled','cancelled','expired','rejected')),
  triggered boolean NOT NULL DEFAULT false,
  expires_at timestamptz,
  reject_reason text,
  note text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, client_ref)
);
CREATE INDEX sim_orders_open_idx ON sim_orders (instrument_id) WHERE status IN ('pending','partially_filled');

CREATE TABLE sim_fills (
  id bigserial PRIMARY KEY,
  order_id uuid NOT NULL REFERENCES sim_orders(id) ON DELETE CASCADE,
  account_id uuid NOT NULL REFERENCES sim_accounts(id) ON DELETE CASCADE,
  qty numeric NOT NULL,
  price numeric NOT NULL,
  fee numeric NOT NULL,
  quote_time timestamptz NOT NULL,
  data_status text NOT NULL,
  at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE equity_snapshots (
  account_id uuid NOT NULL REFERENCES sim_accounts(id) ON DELETE CASCADE,
  at timestamptz NOT NULL,
  equity numeric,
  incomplete boolean NOT NULL,
  PRIMARY KEY (account_id, at)
);

CREATE TABLE journal_entries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  account_id uuid REFERENCES sim_accounts(id) ON DELETE SET NULL,
  order_id uuid REFERENCES sim_orders(id) ON DELETE SET NULL,
  instrument_label text NOT NULL,
  side text NOT NULL CHECK (side IN ('buy','sell')),
  qty numeric NOT NULL,
  price numeric NOT NULL,
  currency text NOT NULL,
  fee numeric NOT NULL DEFAULT 0,
  executed_at timestamptz NOT NULL,
  entry_reason text,
  scenario text,
  outcome text,
  tags text[] NOT NULL DEFAULT '{}',
  source text NOT NULL CHECK (source IN ('simulation','import','manuel')),
  dedupe_hash text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, dedupe_hash)
);

CREATE TABLE backtests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  params jsonb NOT NULL,
  result jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE broker_orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  broker text NOT NULL,
  environment text NOT NULL CHECK (environment IN ('paper','live')),
  client_order_id text NOT NULL UNIQUE,
  request jsonb NOT NULL,
  status text NOT NULL,
  broker_order_id text,
  last_error text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
