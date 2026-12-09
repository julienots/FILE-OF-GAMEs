/**
 * Connecteur courtier Alpaca — BAC À SABLE (paper) par défaut.
 * Docs lues le 2026-12-09 : base paper https://paper-api.alpaca.markets ; en-têtes APCA-API-KEY-ID /
 * APCA-API-SECRET-KEY ; POST /v2/orders (client_order_id ≤ 128 caractères).
 * NON CONFIRMÉ dans la documentation lue : le chemin exact de lecture par client_order_id. Le
 * connecteur utilise GET /v2/orders:by_client_order_id?client_order_id=… et, en cas d'échec,
 * parcourt GET /v2/orders?status=all pour retrouver l'ordre (réconciliation prudente).
 */
export interface AlpacaCfg { keyId: string; secret: string; baseUrl: string }

export class BrokerError extends Error {
  constructor(message: string, public kind: 'timeout' | 'rejected' | 'network' | 'auth' | 'unknown', public status?: number) {
    super(message);
  }
}

export class AlpacaClient {
  constructor(private cfg: AlpacaCfg) {}

  get environment(): 'paper' | 'live' {
    return this.cfg.baseUrl.includes('paper-api') ? 'paper' : 'live';
  }

  private async call(method: string, path: string, body?: unknown, timeoutMs = 8000) {
    const ctl = new AbortController();
    const t = setTimeout(() => ctl.abort(), timeoutMs);
    let r: Response;
    try {
      r = await fetch(`${this.cfg.baseUrl}${path}`, {
        method,
        signal: ctl.signal,
        headers: { 'APCA-API-KEY-ID': this.cfg.keyId, 'APCA-API-SECRET-KEY': this.cfg.secret, 'Content-Type': 'application/json' },
        body: body ? JSON.stringify(body) : undefined,
      });
    } catch (e) {
      throw new BrokerError((e as Error).name === 'AbortError' ? 'Délai dépassé' : `Réseau : ${(e as Error).message}`, (e as Error).name === 'AbortError' ? 'timeout' : 'network');
    } finally {
      clearTimeout(t);
    }
    const txt = await r.text();
    const json = txt ? JSON.parse(txt) : null;
    if (r.status === 401 || r.status === 403) throw new BrokerError(json?.message ?? 'Accès refusé', 'auth', r.status);
    if (!r.ok) throw new BrokerError(json?.message ?? `HTTP ${r.status}`, r.status === 422 || r.status === 400 ? 'rejected' : 'unknown', r.status);
    return json;
  }

  account() {
    return this.call('GET', '/v2/account');
  }
  positions() {
    return this.call('GET', '/v2/positions');
  }
  orders() {
    return this.call('GET', '/v2/orders?status=all&limit=100');
  }
  submit(o: { symbol: string; qty: string; side: 'buy' | 'sell'; type: 'market' | 'limit'; limit_price?: string; time_in_force: 'day' | 'gtc'; client_order_id: string }) {
    return this.call('POST', '/v2/orders', o);
  }
  async byClientId(id: string): Promise<any | null> {
    try {
      return await this.call('GET', `/v2/orders:by_client_order_id?client_order_id=${encodeURIComponent(id)}`);
    } catch (e) {
      if (e instanceof BrokerError && e.status === 404) {
        const all = await this.orders().catch(() => []);
        return (all as any[]).find((o) => o.client_order_id === id) ?? null;
      }
      throw e;
    }
  }
}

/**
 * Soumission sûre : en cas de timeout ou d'erreur réseau, on VÉRIFIE le statut chez le courtier
 * (par client_order_id) avant toute nouvelle tentative. Jamais de double envoi.
 */
export async function safeSubmit(client: Pick<AlpacaClient, 'submit' | 'byClientId'>, order: Parameters<AlpacaClient['submit']>[0]) {
  try {
    return { outcome: 'submitted' as const, order: await client.submit(order) };
  } catch (e) {
    if (e instanceof BrokerError && (e.kind === 'timeout' || e.kind === 'network')) {
      const found = await client.byClientId(order.client_order_id).catch(() => undefined);
      if (found) return { outcome: 'submitted_after_check' as const, order: found };
      if (found === null) return { outcome: 'not_received' as const, order: null, error: e.message };
      return { outcome: 'unknown' as const, order: null, error: `${e.message} ; statut invérifiable — réconciliation requise avant toute nouvelle tentative` };
    }
    if (e instanceof BrokerError && e.kind === 'rejected') return { outcome: 'rejected' as const, order: null, error: e.message };
    throw e;
  }
}
