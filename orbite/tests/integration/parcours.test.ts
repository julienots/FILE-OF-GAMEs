import { describe, it, expect, beforeAll, afterAll } from 'vitest';
import type { AddressInfo } from 'node:net';
import { AlertEngine } from '../../server/alerts-engine';
import { bootTest, register, resetDb, ALPHA } from './helpers';

let env: Awaited<ReturnType<typeof bootTest>>;

beforeAll(async () => {
  await resetDb();
  env = await bootTest();
});
afterAll(async () => {
  await env.app.close();
  await env.rt.close();
});

describe('authentification et contrôle d’accès', () => {
  it('refuse les appels sans jeton', async () => {
    const r = await env.app.inject({ method: 'GET', url: '/api/watchlists' });
    expect(r.statusCode).toBe(401);
  });

  it('limite le débit des tentatives de connexion', async () => {
    const { loadConfig } = await import('../../server/config');
    const { buildApp } = await import('../../server/app');
    const app2 = await buildApp({ ...env.rt, cfg: { ...loadConfig({} as any), authRateLimitPerMin: 3 } });
    const codes: number[] = [];
    for (let k = 0; k < 5; k++) codes.push((await app2.inject({ method: 'POST', url: '/api/auth/login', payload: { email: 'nobody@test.fr', password: 'mauvais-mdp' } })).statusCode);
    expect(codes.slice(0, 3)).toEqual([401, 401, 401]);
    expect(codes[4]).toBe(429);
    await app2.close();
  });

  it('valide les entrées (e-mail invalide, mot de passe court)', async () => {
    const r = await env.app.inject({ method: 'POST', url: '/api/auth/register', payload: { email: 'x', password: '1' } });
    expect(r.statusCode).toBe(400);
  });

  it('deux comptes ne voient ni les watchlists ni les positions de l’autre', async () => {
    const a = await register(env.app, 'alice@test.fr');
    const b = await register(env.app, 'bob@test.fr');
    const wa = (await a.call('GET', '/api/watchlists')).json().watchlists[0];
    expect((await a.call('POST', `/api/watchlists/${wa.id}/items`, { instrumentId: 'simulation:SIM-BETA' })).statusCode).toBe(200);
    // Bob tente d'ajouter, de lire l'ordre et de supprimer dans la liste d'Alice
    expect((await b.call('POST', `/api/watchlists/${wa.id}/items`, { instrumentId: ALPHA })).statusCode).toBe(404);
    expect((await b.call('DELETE', `/api/watchlists/${wa.id}`)).statusCode).toBe(404);
    const wb = (await b.call('GET', '/api/watchlists')).json().watchlists;
    expect(wb.every((w: any) => w.id !== wa.id)).toBe(true);
    // Bob a sa propre liste de départ, sans l'ajout d'Alice.
    expect(wb.flatMap((w: any) => w.items).map((i: any) => i.instrumentId)).not.toContain('simulation:SIM-BETA');

    // Position d'Alice
    env.demo.subscribe([env.rt.catalog.get(ALPHA)!]);
    env.demo.push(ALPHA, 100, 'iso-1');
    const o = await a.call('POST', '/api/sim/orders', { instrumentId: ALPHA, side: 'buy', type: 'market', qty: '1', clientRef: 'iso-order-1' });
    expect(o.json().order.status).toBe('filled');
    const pb = (await b.call('GET', '/api/sim/portfolio')).json();
    expect(pb.positions).toHaveLength(0);
    // Bob ne peut ni lire le portefeuille d'Alice par identifiant, ni annuler son ordre
    const pa = (await a.call('GET', '/api/sim/portfolio')).json();
    expect((await b.call('GET', `/api/sim/portfolio?accountId=${pa.account.id}`)).statusCode).toBe(404);
    expect((await b.call('DELETE', `/api/sim/orders/${o.json().order.id}`)).statusCode).toBe(404);
    const jb = (await b.call('GET', '/api/journal')).json();
    expect(jb.entries).toHaveLength(0);
  });
});

describe('alertes : déclenchement unique malgré un événement fournisseur en double', () => {
  it('une seule ligne d’historique même avec doublon et deux moteurs concurrents', async () => {
    const u = await register(env.app, 'alerte@test.fr');
    env.demo.push(ALPHA, 95, 'pre-1');
    const cr = await u.call('POST', '/api/alerts', { instrumentId: ALPHA, kind: 'price_above', threshold: 100, recurring: true, cooldownSec: 0 });
    expect(cr.statusCode).toBe(200);
    // Second moteur sur la même base (simule un worker séparé)
    const second = new AlertEngine(env.rt.db, env.rt.hub, env.rt.catalog, env.rt.notifier);
    await second.start();
    env.demo.push(ALPHA, 101, 'trade-42');
    env.demo.push(ALPHA, 101, 'trade-42'); // le fournisseur renvoie le même événement
    env.rt.hub.ingest({ instrumentId: ALPHA, last: '101.00', bid: null, ask: null, indicative: null, quoteTime: new Date().toISOString(), receivedAt: new Date().toISOString(), status: 'SIMULATION', provider: 'simulation', eventId: 'trade-42' });
    await env.rt.alerts.idle();
    await second.idle();
    second.stop();
    const h = (await u.call('GET', '/api/alerts/history')).json().triggers;
    expect(h).toHaveLength(1);
    expect(h[0].event_key).toBe('trade-42');
    expect(h[0].data_status).toBe('SIMULATION');
    expect(h[0].message).toMatch(/données SIMULATION/);
    expect(h[0].notified_at).not.toBeNull();
  });
});

describe('simulation : ordre, portefeuille, journal et persistance', () => {
  it('un ordre au marché se remplit, alimente portefeuille et journal, et survit au redémarrage', async () => {
    const u = await register(env.app, 'sim@test.fr');
    env.demo.push(ALPHA, 50, 'sim-50');
    const r = await u.call('POST', '/api/sim/orders', { instrumentId: ALPHA, side: 'buy', type: 'market', qty: '10', clientRef: 'ref-sim-0001' });
    const order = r.json().order;
    expect(order.status).toBe('filled');
    expect(Number(order.avg_fill_price)).toBeGreaterThan(50); // ask + slippage
    // Double soumission : même client_ref → même ordre, pas de nouvelle exécution
    const again = await u.call('POST', '/api/sim/orders', { instrumentId: ALPHA, side: 'buy', type: 'market', qty: '10', clientRef: 'ref-sim-0001' });
    expect(again.json().duplicate).toBe(true);
    expect(again.json().order.id).toBe(order.id);

    const p = (await u.call('GET', '/api/sim/portfolio')).json();
    expect(p.account.mode).toBe('SIMULATION');
    expect(p.positions[0].qty).toBe('10');
    const j = (await u.call('GET', '/api/journal')).json().entries;
    expect(j).toHaveLength(1);
    expect(j[0].source).toBe('simulation');

    // « Rechargement » : nouveau processus sur la même base
    const { bootTest: boot2 } = await import('./helpers');
    const env2 = await boot2();
    const login = await env2.app.inject({ method: 'POST', url: '/api/auth/login', payload: { email: 'sim@test.fr', password: 'motdepasse-test' } });
    const tok = login.json().token;
    const p2 = (await env2.app.inject({ method: 'GET', url: '/api/sim/portfolio', headers: { authorization: `Bearer ${tok}` } })).json();
    expect(p2.positions[0].qty).toBe('10');
    expect(p2.cash.USD).toBe(p.cash.USD);
    await env2.app.close();
    await env2.rt.close();
  });

  it('bloque l’exécution quand le flux est obsolète, puis exécute au retour d’une cotation fraîche', async () => {
    const u = await register(env.app, 'stale@test.fr');
    env.demo.push(ALPHA, 60, 'st-1');
    const realNow = env.rt.hub.now;
    env.rt.hub.now = () => Date.now() + 60_000; // 60 s sans mise à jour (seuil 5 s)
    const r = await u.call('POST', '/api/sim/orders', { instrumentId: ALPHA, side: 'buy', type: 'market', qty: '1', clientRef: 'ref-stale-01' });
    expect(r.json().order.status).toBe('pending');
    expect(r.json().order.note).toMatch(/obsolète/);
    env.rt.hub.now = realNow;
    env.demo.push(ALPHA, 61, 'st-2');
    await env.rt.sim.idle();
    const o = (await u.call('GET', '/api/sim/orders')).json().orders[0];
    expect(o.status).toBe('filled');
  });

  it('ordre limite : en attente, puis exécuté ; annulation impossible une fois exécuté', async () => {
    const u = await register(env.app, 'limit@test.fr');
    env.demo.push(ALPHA, 80, 'lim-1');
    const r = await u.call('POST', '/api/sim/orders', { instrumentId: ALPHA, side: 'buy', type: 'limit', qty: '2', limitPrice: '75', clientRef: 'ref-limit-01' });
    expect(r.json().order.status).toBe('pending');
    env.demo.push(ALPHA, 74, 'lim-2');
    await env.rt.sim.idle();
    const o = (await u.call('GET', '/api/sim/orders')).json().orders[0];
    expect(o.status).toBe('filled');
    expect(Number(o.avg_fill_price)).toBeLessThanOrEqual(75);
    expect((await u.call('DELETE', `/api/sim/orders/${o.id}`)).statusCode).toBe(409);
  });

  it('rejette un achat au-delà du solde virtuel', async () => {
    const u = await register(env.app, 'poor@test.fr');
    env.demo.push(ALPHA, 100, 'poor-1');
    const r = await u.call('POST', '/api/sim/orders', { instrumentId: ALPHA, side: 'buy', type: 'market', qty: '100000', clientRef: 'ref-poor-01' });
    expect(r.json().order.status).toBe('rejected');
    expect(r.json().order.reject_reason).toMatch(/insuffisant/);
  });
});

describe('replay', () => {
  it('ne dévoile aucune bougie future et son portefeuille est isolé du principal', async () => {
    const u = await register(env.app, 'replay@test.fr');
    const before = (await u.call('GET', '/api/sim/portfolio')).json();
    const s = (await u.call('POST', '/api/replay', { instrumentId: ALPHA, timeframe: '1h', bars: 120, warmup: 50, cash: '10000' })).json();
    expect(s.session.cursor).toBe(49);
    expect(s.candles).toHaveLength(50);
    const lastVisible = s.candles[s.candles.length - 1].t;
    // Ordre au marché au curseur : exécuté à l'ouverture de la bougie SUIVANTE seulement
    const o = (await u.call('POST', `/api/replay/${s.session.id}/orders`, { side: 'buy', type: 'market', qty: '5', clientRef: 'ref-replay-01' })).json();
    expect(o.orders[0].status).toBe('pending');
    expect(o.candles).toHaveLength(50);
    const st = (await u.call('POST', `/api/replay/${s.session.id}/step`, { n: 1 })).json();
    expect(st.candles).toHaveLength(51);
    expect(st.candles.every((k: any) => k.t <= lastVisible + 3600)).toBe(true);
    expect(st.orders[0].status).toBe('filled');
    expect(Number(st.orders[0].avg_fill_price)).toBeGreaterThanOrEqual(st.candles[50].o); // ouverture + spread/slippage
    // Le portefeuille principal n'a pas bougé
    const after = (await u.call('GET', '/api/sim/portfolio')).json();
    expect(after.cash).toEqual(before.cash);
    expect(after.positions).toHaveLength(0);
    expect(st.portfolio.account.kind).toBe('replay');
    expect(st.portfolio.positions[0].qty).toBe('5');
    // Un autre utilisateur ne voit pas la session
    const other = await register(env.app, 'intrus@test.fr');
    expect((await other.call('GET', `/api/replay/${s.session.id}`)).statusCode).toBe(404);
    // Les ordres principaux ne peuvent pas viser le compte du replay
    expect((await u.call('POST', '/api/sim/orders', { accountId: st.portfolio.account.id, instrumentId: ALPHA, side: 'buy', type: 'market', qty: '1', clientRef: 'ref-replay-hack' })).statusCode).toBe(400);
  });
});

describe('flux SSE : instantané, reprise et resynchronisation', () => {
  it('rejoue les événements manqués, ou envoie un instantané si le tampon ne les contient plus', async () => {
    const u = await register(env.app, 'sse@test.fr');
    await env.app.listen({ port: 0, host: '127.0.0.1' });
    const port = (env.app.server.address() as AddressInfo).port;
    const read = async (qs: string, ms = 600) => {
      const ctl = new AbortController();
      const res = await fetch(`http://127.0.0.1:${port}/api/stream?${qs}`, { headers: { authorization: `Bearer ${u.token}` }, signal: ctl.signal });
      const reader = res.body!.getReader();
      let txt = '';
      const stop = setTimeout(() => ctl.abort(), ms);
      try {
        for (;;) {
          const { value, done } = await reader.read();
          if (done) break;
          txt += new TextDecoder().decode(value);
        }
      } catch {
        /* abort */
      }
      clearTimeout(stop);
      return txt;
    };
    const first = await read(`ids=${encodeURIComponent(ALPHA)}&throttle=0`);
    expect(first).toMatch(/event: snapshot/);
    const seq = env.rt.hub.currentSeq();
    env.demo.push(ALPHA, 70, 'sse-1');
    env.demo.push(ALPHA, 71, 'sse-2');
    const resumed = await read(`ids=${encodeURIComponent(ALPHA)}&throttle=0&after=${seq}`);
    expect(resumed).not.toMatch(/event: snapshot/);
    expect(resumed.match(/event: quote/g)?.length).toBeGreaterThanOrEqual(2);
    // Événements trop anciens (hors tampon) → instantané complet
    for (let k = 0; k < 5100; k++) env.rt.hub.publish('heartbeat', {});
    const resync = await read(`ids=${encodeURIComponent(ALPHA)}&throttle=0&after=${seq}`);
    expect(resync).toMatch(/event: snapshot/);
    expect(resync).toMatch(/hors tampon/);
  });

  it('une coupure du fournisseur fait passer la cotation à « flux interrompu » puis la reprise émet une resynchronisation', async () => {
    env.demo.push(ALPHA, 72, 'cut-0');
    env.rt.hub.acquire('test-cut', [ALPHA]);
    const events: any[] = [];
    const on = (e: any) => events.push(e);
    env.rt.hub.on('event', on);
    env.demo.setPaused(true);
    expect(env.rt.hub.view(ALPHA)!.freshness).toBe('interrupted');
    env.demo.setPaused(false);
    env.rt.hub.off('event', on);
    expect(events.some((e) => e.type === 'provider' && e.data.connected === false)).toBe(true);
    expect(events.some((e) => e.type === 'resync')).toBe(true);
    env.rt.hub.release('test-cut');
  });
});

describe('journal CSV', () => {
  it('exporte, prévisualise un import et détecte les doublons', async () => {
    const u = await register(env.app, 'csv@test.fr');
    const csv = 'date_execution_utc;instrument;sens;quantite;prix;devise;frais;tags\n2026-01-02T10:00:00Z;AAPL;achat;10;150,5;USD;1;swing|test\n2026-01-02T10:00:00Z;AAPL;achat;10;150.5;USD;1;\n2026-01-03;MSFT;vente;-1;10;USD;0;\n';
    const pv = (await u.call('POST', '/api/journal/import/preview', { csv })).json();
    expect(pv.summary).toEqual({ total: 3, valid: 1, duplicates: 1, invalid: 1 });
    const c1 = (await u.call('POST', '/api/journal/import/commit', { csv })).json();
    expect(c1.inserted).toBe(1);
    const pv2 = (await u.call('POST', '/api/journal/import/preview', { csv })).json();
    expect(pv2.rows[0].status).toBe('doublon (déjà importé)');
    const exp = await u.call('GET', '/api/journal/export.csv');
    expect(exp.headers['content-type']).toMatch(/text\/csv/);
    expect(exp.body).toMatch(/AAPL/);
    expect(exp.body).toMatch(/swing\|test/);
  });
});

describe('CORS (application Android)', () => {
  it('autorise l’origine de l’APK pour toutes les méthodes utilisées, refuse une origine inconnue', async () => {
    {
      const pre = await env.app.inject({ method: 'OPTIONS', url: '/api/preferences', headers: { origin: 'http://localhost', 'access-control-request-method': 'PUT', 'access-control-request-headers': 'authorization,content-type' } });
      expect(pre.headers['access-control-allow-origin']).toBe('http://localhost');
      for (const m of ['PUT', 'PATCH', 'DELETE']) expect(String(pre.headers['access-control-allow-methods'])).toContain(m);
      const bad = await env.app.inject({ method: 'OPTIONS', url: '/api/preferences', headers: { origin: 'https://inconnu.example', 'access-control-request-method': 'PUT' } });
      expect(bad.headers['access-control-allow-origin']).toBeUndefined();
    }
  });
});
