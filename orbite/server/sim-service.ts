import { later } from '../shared/timers';
import Decimal from 'decimal.js';

import { createHash } from 'node:crypto';
import type { Db, DbClient } from './db/pool';
import { tx } from './db/pool';
import type { MarketHub, QuoteView } from './hub';
import type { Catalog } from './catalog';
import type { Config } from './config';
import { applyFill, DEFAULT_MODEL, evaluateOnTick, preTradeCheck, valuate, maxDrawdown, feeFor, type ExecModel, type Ledger, type SimOrder, type Fill, type EvalResult } from '../shared/sim';
import { isExecutable } from '../shared/freshness';
import type { OrderSide, OrderType } from '../shared/types';

export interface PlaceOrderInput {
  accountId?: string;
  instrumentId: string;
  side: OrderSide;
  type: OrderType;
  qty?: string;
  amount?: string; // montant en devise de l'instrument (converti en quantité)
  limitPrice?: string | null;
  stopPrice?: string | null;
  tif: 'gtc' | 'day' | 'ioc';
  clientRef: string;
}

export class OrderError extends Error {
  statusCode = 400;
}

const rowToOrder = (r: any): SimOrder => ({
  id: r.id,
  side: r.side,
  type: r.type,
  qty: r.qty,
  filledQty: r.filled_qty,
  limitPrice: r.limit_price,
  stopPrice: r.stop_price,
  status: r.status,
  triggered: r.triggered,
  expiresAt: r.expires_at ? Date.parse(r.expires_at) : null,
  createdAt: Date.parse(r.created_at),
});

/**
 * Service de simulation. Le portefeuille est la projection des exécutions (sim_fills) appliquées
 * via shared/sim.ts ; cash et positions sont tenus en NUMERIC et mis à jour dans la même
 * transaction que l'exécution (verrou de ligne sur le compte).
 */
export class SimService {
  model: ExecModel = DEFAULT_MODEL;
  private open = new Map<string, { order: SimOrder; accountId: string; userId: string; instrumentId: string; kind: string }>();
  private chain = new Map<string, Promise<void>>();
  private listener = (v: QuoteView) => this.enqueue(v);
  private timers: NodeJS.Timeout[] = [];

  constructor(private db: Db, private hub: MarketHub, private catalog: Catalog, private cfg: Config) {}

  async start() {
    const rows = (await this.db.query(`SELECT o.*, a.kind FROM sim_orders o JOIN sim_accounts a ON a.id = o.account_id WHERE o.status IN ('pending','partially_filled') AND a.kind = 'main'`)).rows;
    for (const r of rows) this.track(r);
    this.hub.acquire('sim', [...new Set(rows.map((r) => r.instrument_id))]);
    this.hub.on('quote', this.listener);
    this.hub.on('freshness', this.listener);
    this.timers.push(setInterval(() => void this.expireSweep(), 5000));
    this.timers.push(setInterval(() => void this.snapshotAll().catch(() => {}), 60_000));
  }

  stop() {
    this.hub.off('quote', this.listener);
    this.hub.off('freshness', this.listener);
    this.timers.forEach(clearInterval);
    this.hub.release('sim');
  }

  private track(r: any) {
    this.open.set(r.id, { order: rowToOrder(r), accountId: r.account_id, userId: r.user_id, instrumentId: r.instrument_id, kind: r.kind ?? 'main' });
  }

  async idle() {
    await Promise.all([...this.chain.values()]);
  }

  // ------------------------------------------------------------------ comptes
  async ensureMainAccount(userId: string, c?: DbClient): Promise<string> {
    const q = c ?? this.db;
    const ex = await q.query(`SELECT id FROM sim_accounts WHERE user_id = $1 AND kind = 'main'`, [userId]);
    if (ex.rowCount) return ex.rows[0].id;
    const a = await q.query(
      `INSERT INTO sim_accounts (user_id, kind, name, base_currency, initial_cash) VALUES ($1, 'main', 'Portefeuille virtuel', $2, $3) ON CONFLICT DO NOTHING RETURNING id`,
      [userId, this.cfg.sim.defaultCurrency, this.cfg.sim.defaultCash],
    );
    if (!a.rowCount) return this.ensureMainAccount(userId, c);
    await q.query('INSERT INTO sim_cash (account_id, currency, amount) VALUES ($1, $2, $3)', [a.rows[0].id, this.cfg.sim.defaultCurrency, this.cfg.sim.defaultCash]);
    return a.rows[0].id;
  }

  async createReplayAccount(c: DbClient, userId: string, sessionId: string, currency: string, cash: string) {
    const a = await c.query(`INSERT INTO sim_accounts (user_id, kind, name, base_currency, initial_cash, replay_session_id) VALUES ($1,'replay','Portefeuille du replay',$2,$3,$4) RETURNING id`, [userId, currency, cash, sessionId]);
    await c.query('INSERT INTO sim_cash (account_id, currency, amount) VALUES ($1,$2,$3)', [a.rows[0].id, currency, cash]);
    return a.rows[0].id as string;
  }

  async account(userId: string, accountId?: string) {
    const id = accountId ?? (await this.ensureMainAccount(userId));
    const a = await this.db.query('SELECT * FROM sim_accounts WHERE id = $1 AND user_id = $2', [id, userId]);
    if (!a.rowCount) throw Object.assign(new OrderError('Compte introuvable'), { statusCode: 404 });
    return a.rows[0];
  }

  /** Réinitialise le compte principal avec un nouveau solde virtuel (positions et ordres effacés). */
  async resetMain(userId: string, cash: string, currency: string) {
    const amt = new Decimal(cash);
    if (!amt.isFinite() || amt.lte(0) || amt.gt(1e12)) throw new OrderError('Solde virtuel invalide');
    const id = await this.ensureMainAccount(userId);
    await tx(this.db, async (c) => {
      await c.query('DELETE FROM sim_orders WHERE account_id = $1', [id]);
      await c.query('DELETE FROM sim_positions WHERE account_id = $1', [id]);
      await c.query('DELETE FROM sim_cash WHERE account_id = $1', [id]);
      await c.query('DELETE FROM equity_snapshots WHERE account_id = $1', [id]);
      await c.query('UPDATE sim_accounts SET base_currency = $2, initial_cash = $3 WHERE id = $1', [id, currency, amt.toString()]);
      await c.query('INSERT INTO sim_cash (account_id, currency, amount) VALUES ($1,$2,$3)', [id, currency, amt.toString()]);
    });
    for (const [oid, o] of this.open) if (o.accountId === id) this.open.delete(oid);
  }

  async ledger(q: Db | DbClient, accountId: string): Promise<Ledger> {
    const cash = (await q.query('SELECT currency, amount FROM sim_cash WHERE account_id = $1', [accountId])).rows;
    const pos = (await q.query('SELECT * FROM sim_positions WHERE account_id = $1', [accountId])).rows;
    return {
      cash: Object.fromEntries(cash.map((r) => [r.currency, r.amount])),
      positions: Object.fromEntries(pos.map((p) => [p.instrument_id, { instrumentId: p.instrument_id, currency: p.currency, qty: p.qty, avgCost: p.avg_cost, realizedPnl: p.realized_pnl }])),
    };
  }

  // ------------------------------------------------------------------ ordres
  estimatePrice(instrumentId: string, side: OrderSide): { price: string | null; executable: boolean; view: QuoteView | null } {
    const v = this.hub.view(instrumentId);
    if (!v) return { price: null, executable: false, view: null };
    const px = side === 'buy' ? v.ask ?? v.last ?? v.indicative : v.bid ?? v.last ?? v.indicative;
    return { price: px, executable: isExecutable(v.freshness) && v.status !== 'INDISPONIBLE', view: v };
  }

  /** Aperçu du ticket : quantité, notionnel, frais estimés, exposition après ordre. */
  async preview(userId: string, input: Omit<PlaceOrderInput, 'clientRef'>) {
    const inst = this.catalog.get(input.instrumentId);
    if (!inst) throw new OrderError('Instrument inconnu');
    const acc = await this.account(userId, input.accountId);
    const est = this.estimatePrice(inst.id, input.side);
    const refPx = input.type === 'limit' || input.type === 'stop_limit' ? input.limitPrice : input.type === 'stop' ? input.stopPrice : est.price;
    if (!refPx) return { ok: false, error: 'Aucun prix exploitable pour estimer l’ordre', quote: est.view };
    const qty = this.resolveQty(inst.quantityDecimals, input, refPx);
    const notional = qty.mul(refPx);
    const fee = feeFor(notional, this.model);
    const l = await this.ledger(this.db, acc.id);
    const posQty = new Decimal(l.positions[inst.id]?.qty ?? '0');
    const after = input.side === 'buy' ? posQty.add(qty) : posQty.sub(qty);
    const reject = preTradeCheck(l, { instrumentId: inst.id, currency: inst.currency, side: input.side, qty: qty.toString(), estPrice: refPx }, this.model);
    return {
      ok: !reject,
      error: reject,
      qty: qty.toString(),
      refPrice: refPx,
      notional: notional.toFixed(inst.priceDecimals > 2 ? 4 : 2),
      fee: fee.toFixed(4),
      currency: inst.currency,
      positionAfter: after.toString(),
      exposureAfter: after.mul(est.price ?? refPx).toFixed(2),
      cashAvailable: l.cash[inst.currency] ?? '0',
      executable: est.executable,
      quote: est.view,
      model: this.model,
      account: { id: acc.id, kind: acc.kind, name: acc.name },
    };
  }

  private resolveQty(dec: number, input: { qty?: string; amount?: string }, refPx: string): Decimal {
    if (input.qty) return new Decimal(input.qty);
    if (input.amount) return new Decimal(input.amount).div(refPx).toDecimalPlaces(dec, Decimal.ROUND_DOWN);
    throw new OrderError('Quantité ou montant requis');
  }

  async place(userId: string, input: PlaceOrderInput, opts: { replay?: boolean; estPrice?: string } = {}) {
    const inst = this.catalog.get(input.instrumentId);
    if (!inst) throw new OrderError('Instrument inconnu');
    if (inst.meta && (inst.meta as any).tradable === false) throw new OrderError('Instrument consultable uniquement (indice non négociable)');
    const acc = await this.account(userId, input.accountId);
    if (acc.kind === 'replay' && !opts.replay) throw new OrderError('Les ordres de replay passent par la session de replay');
    if ((input.type === 'limit' || input.type === 'stop_limit') && !input.limitPrice) throw new OrderError('Prix limite requis');
    if ((input.type === 'stop' || input.type === 'stop_limit') && !input.stopPrice) throw new OrderError('Prix de déclenchement requis');
    for (const p of [input.limitPrice, input.stopPrice]) if (p != null && !(new Decimal(p).gt(0))) throw new OrderError('Prix invalide');

    // Protection contre la double soumission : même client_ref → même ordre renvoyé.
    const dup = await this.db.query('SELECT * FROM sim_orders WHERE user_id = $1 AND client_ref = $2', [userId, input.clientRef]);
    if (dup.rowCount) return { order: dup.rows[0], duplicate: true };

    const est = opts.replay ? { price: opts.estPrice ?? null, executable: true, view: null } : this.estimatePrice(inst.id, input.side);
    const refPx = input.type === 'market' ? est.price : input.limitPrice ?? input.stopPrice ?? est.price;
    let qty: Decimal;
    let reject: string | null = null;
    if (!refPx) {
      if (input.amount || !input.qty) throw new OrderError('Aucun prix exploitable pour convertir le montant');
      qty = new Decimal(input.qty);
      reject = 'Aucune cotation exploitable';
    } else {
      qty = this.resolveQty(inst.quantityDecimals, input, refPx);
      if (qty.lte(0)) throw new OrderError('Quantité nulle après arrondi au pas de l’instrument');
      const l = await this.ledger(this.db, acc.id);
      reject = preTradeCheck(l, { instrumentId: inst.id, currency: inst.currency, side: input.side, qty: qty.toString(), estPrice: refPx }, this.model);
    }
    const expiresAt = input.tif === 'day' ? new Date(Date.now() + 24 * 3600_000) : null;
    const ins = await this.db.query(
      `INSERT INTO sim_orders (account_id, user_id, instrument_id, client_ref, side, type, qty, limit_price, stop_price, status, expires_at, reject_reason)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12) ON CONFLICT (user_id, client_ref) DO NOTHING RETURNING *`,
      [acc.id, userId, inst.id, input.clientRef, input.side, input.type, qty.toString(), input.limitPrice ?? null, input.stopPrice ?? null, reject ? 'rejected' : 'pending', expiresAt, reject],
    );
    if (!ins.rowCount) return { order: (await this.db.query('SELECT * FROM sim_orders WHERE user_id=$1 AND client_ref=$2', [userId, input.clientRef])).rows[0], duplicate: true };
    const row = ins.rows[0];
    this.hub.publish('order', { userId, order: row });
    if (reject || opts.replay) return { order: row, duplicate: false };
    this.track({ ...row, kind: acc.kind });
    this.hub.acquire('sim', [inst.id]);
    const v = this.hub.view(inst.id);
    if (v) {
      this.enqueue(v);
      await this.idle();
    }
    if (input.tif === 'ioc') await this.cancel(userId, row.id, 'IOC : reliquat annulé');
    const fresh = await this.db.query('SELECT * FROM sim_orders WHERE id = $1', [row.id]);
    return { order: fresh.rows[0], duplicate: false };
  }

  async cancel(userId: string, orderId: string, note = 'Annulé par l’utilisateur') {
    const u = await this.db.query(
      `UPDATE sim_orders SET status = 'cancelled', note = $3, updated_at = now() WHERE id = $1 AND user_id = $2 AND status IN ('pending','partially_filled') RETURNING *`,
      [orderId, userId, note],
    );
    if (!u.rowCount) {
      const ex = await this.db.query('SELECT status FROM sim_orders WHERE id = $1 AND user_id = $2', [orderId, userId]);
      if (!ex.rowCount) throw Object.assign(new OrderError('Ordre introuvable'), { statusCode: 404 });
      throw Object.assign(new OrderError(`Ordre non annulable (état : ${ex.rows[0].status})`), { statusCode: 409 });
    }
    this.open.delete(orderId);
    this.hub.publish('order', { userId, order: u.rows[0] });
    return u.rows[0];
  }

  private enqueue(v: QuoteView) {
    const has = [...this.open.values()].some((o) => o.instrumentId === v.instrumentId && o.kind === 'main');
    if (!has) return;
    const prev = this.chain.get(v.instrumentId) ?? Promise.resolve();
    const next = prev.then(() => this.onQuote(v)).catch((e) => console.error('[simulation]', e));
    this.chain.set(v.instrumentId, next);
  }

  private async onQuote(v: QuoteView) {
    const executable = isExecutable(v.freshness) && v.status !== 'INDISPONIBLE';
    for (const [id, o] of this.open) {
      if (o.instrumentId !== v.instrumentId || o.kind !== 'main') continue;
      const res = evaluateOnTick(o.order, { last: v.last ?? v.indicative, bid: v.bid, ask: v.ask, tradeSize: v.tradeSize ?? null, timeMs: Date.now(), executable }, this.model);
      if (!res.fills.length && res.status === o.order.status && res.triggered === o.order.triggered) {
        if (res.note && !executable) await this.db.query(`UPDATE sim_orders SET note = $2 WHERE id = $1 AND note IS DISTINCT FROM $2`, [id, res.note]);
        continue;
      }
      await this.applyResult(o, res, v.quoteTime, v.status);
    }
  }

  /** Applique un résultat d'évaluation (tick ou bougie) de façon atomique. */
  async applyResult(o: { order: SimOrder; accountId: string; userId: string; instrumentId: string }, res: EvalResult, quoteTime: string, dataStatus: string, c0?: DbClient) {
    const inst = this.catalog.get(o.instrumentId)!;
    const run = async (c: DbClient) => {
      await c.query('SELECT id FROM sim_accounts WHERE id = $1 FOR UPDATE', [o.accountId]);
      const cur = (await c.query('SELECT * FROM sim_orders WHERE id = $1 FOR UPDATE', [o.order.id])).rows[0];
      if (!cur || !['pending', 'partially_filled'].includes(cur.status)) return null; // annulé entre-temps
      let ledger = await this.ledger(c, o.accountId);
      let filled = new Decimal(cur.filled_qty);
      let cost = new Decimal(cur.avg_fill_price ?? 0).mul(filled);
      let fees = new Decimal(cur.fees);
      let status = res.status;
      let note: string | null = res.note;
      for (const f of res.fills) {
        try {
          ledger = applyFill(ledger, { instrumentId: inst.id, currency: inst.currency, side: cur.side, qty: f.qty, price: f.price, fee: f.fee });
        } catch (e) {
          status = filled.gt(0) ? 'partially_filled' : 'rejected';
          note = (e as Error).message;
          break;
        }
        const fr = await c.query('INSERT INTO sim_fills (order_id, account_id, qty, price, fee, quote_time, data_status) VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING id, at', [cur.id, o.accountId, f.qty, f.price, f.fee, quoteTime, dataStatus]);
        filled = filled.add(f.qty);
        cost = cost.add(new Decimal(f.qty).mul(f.price));
        fees = fees.add(f.fee);
        await this.journalFill(c, o.userId, o.accountId, cur.id, inst, cur.side, f, fr.rows[0]);
      }
      // Solde négatif impossible : contrôle final après exécution.
      if (new Decimal(ledger.cash[inst.currency] ?? '0').lt(0)) throw new OrderError('Solde insuffisant au moment de l’exécution');
      await this.writeLedger(c, o.accountId, ledger, inst.id);
      const upd = await c.query(
        `UPDATE sim_orders SET status = $2, filled_qty = $3, avg_fill_price = $4, fees = $5, triggered = $6, note = $7, reject_reason = CASE WHEN $2 = 'rejected' THEN $7 ELSE reject_reason END, updated_at = now() WHERE id = $1 RETURNING *`,
        [cur.id, status, filled.toString(), filled.gt(0) ? cost.div(filled).toString() : null, fees.toString(), res.triggered, note],
      );
      return upd.rows[0];
    };
    let row: any;
    try {
      row = c0 ? await run(c0) : await tx(this.db, run);
    } catch (e) {
      if (!(e instanceof OrderError)) throw e;
      row = (await this.db.query(`UPDATE sim_orders SET status = 'rejected', reject_reason = $2, updated_at = now() WHERE id = $1 AND status = 'pending' RETURNING *`, [o.order.id, e.message])).rows[0];
    }
    if (!row) {
      this.open.delete(o.order.id);
      return null;
    }
    const tracked = this.open.get(row.id);
    if (['pending', 'partially_filled'].includes(row.status)) {
      if (tracked) tracked.order = rowToOrder(row);
    } else this.open.delete(row.id);
    this.hub.publish('order', { userId: o.userId, order: row });
    if (res.fills.length && !c0) void this.snapshot(o.accountId).catch(() => {});
    return row;
  }

  private async writeLedger(c: DbClient, accountId: string, l: Ledger, touched: string) {
    for (const [cur, amt] of Object.entries(l.cash))
      await c.query('INSERT INTO sim_cash (account_id, currency, amount) VALUES ($1,$2,$3) ON CONFLICT (account_id, currency) DO UPDATE SET amount = $3', [accountId, cur, amt]);
    const p = l.positions[touched];
    if (p)
      await c.query(
        `INSERT INTO sim_positions (account_id, instrument_id, currency, qty, avg_cost, realized_pnl) VALUES ($1,$2,$3,$4,$5,$6)
         ON CONFLICT (account_id, instrument_id) DO UPDATE SET qty = $4, avg_cost = $5, realized_pnl = $6, updated_at = now()`,
        [accountId, touched, p.currency, p.qty, p.avgCost, p.realizedPnl],
      );
  }

  private async journalFill(c: DbClient, userId: string, accountId: string, orderId: string, inst: any, side: string, f: Fill, fill: { id: number; at: string }) {
    const hash = createHash('sha256').update(`fill:${fill.id}`).digest('hex').slice(0, 32);
    await c.query(
      `INSERT INTO journal_entries (user_id, account_id, order_id, instrument_label, side, qty, price, currency, fee, executed_at, source, dedupe_hash)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,'simulation',$11) ON CONFLICT DO NOTHING`,
      [userId, accountId, orderId, `${inst.symbol} · ${inst.venueName}`, side, f.qty, f.price, inst.currency, f.fee, fill.at, hash],
    );
  }

  private async expireSweep() {
    const now = Date.now();
    for (const o of [...this.open.values()]) {
      if (o.kind !== 'main' || o.order.expiresAt == null || o.order.expiresAt > now) continue;
      const u = await this.db.query(`UPDATE sim_orders SET status='expired', note='Ordre expiré', updated_at=now() WHERE id=$1 AND status IN ('pending','partially_filled') RETURNING *`, [o.order.id]);
      this.open.delete(o.order.id);
      if (u.rowCount) this.hub.publish('order', { userId: o.userId, order: u.rows[0] });
    }
  }

  // ------------------------------------------------------------------ portefeuille
  fxRate(from: string, to: string): string | null {
    if (from === to) return '1';
    for (const [a, b] of [[from, to]]) {
      for (const id of [`twelvedata:${a}/${b}`, `yahoo:${a}${b}=X`]) {
        const v = this.hub.view(id);
        const px = v?.indicative ?? v?.last;
        if (px) return px;
      }
      for (const id of [`twelvedata:${b}/${a}`, `yahoo:${b}${a}=X`]) {
        const v = this.hub.view(id);
        const px = v?.indicative ?? v?.last;
        if (px) return new Decimal(1).div(px).toString();
      }
    }
    return null;
  }

  async portfolio(userId: string, accountId?: string) {
    const acc = await this.account(userId, accountId);
    const l = await this.ledger(this.db, acc.id);
    const prices: Record<string, string | null> = {};
    const views: Record<string, QuoteView | null> = {};
    const ids = Object.keys(l.positions);
    this.hub.acquire(`portfolio:${acc.id}`, ids);
    later(() => this.hub.release(`portfolio:${acc.id}`, ids), 60_000);
    for (const id of ids) {
      const v = acc.kind === 'replay' ? null : this.hub.view(id);
      views[id] = v;
      prices[id] = v ? v.last ?? v.indicative ?? (v.bid && v.ask ? new Decimal(v.bid).add(v.ask).div(2).toString() : null) : null;
    }
    if (acc.kind === 'replay') Object.assign(prices, await this.replayMarks(acc.replay_session_id));
    const fx: Record<string, string | null> = {};
    const currencies = new Set([...Object.keys(l.cash), ...Object.values(l.positions).map((p) => p.currency)]);
    for (const c of currencies) {
      if (c === acc.base_currency) continue;
      const pair = [`twelvedata:${c}/${acc.base_currency}`, `twelvedata:${acc.base_currency}/${c}`, `yahoo:${c}${acc.base_currency}=X`, `yahoo:${acc.base_currency}${c}=X`].filter((x) => this.catalog.get(x));
      this.hub.acquire(`portfolio:${acc.id}`, pair);
      fx[c] = this.fxRate(c, acc.base_currency);
    }
    const val = valuate(l, prices, fx, acc.base_currency);
    const snaps = (await this.db.query('SELECT at, equity, incomplete FROM equity_snapshots WHERE account_id = $1 ORDER BY at', [acc.id])).rows;
    const curve = snaps.filter((s) => s.equity != null).map((s) => Number(s.equity));
    return {
      account: { id: acc.id, kind: acc.kind, name: acc.name, baseCurrency: acc.base_currency, initialCash: acc.initial_cash, mode: 'SIMULATION' },
      cash: l.cash,
      positions: Object.values(l.positions).map((p) => {
        const inst = this.catalog.get(p.instrumentId);
        const px = prices[p.instrumentId];
        const q = new Decimal(p.qty);
        return {
          ...p,
          instrument: inst,
          open: !q.isZero(),
          price: px,
          quote: views[p.instrumentId] ? { status: views[p.instrumentId]!.status, freshness: views[p.instrumentId]!.freshness, quoteTime: views[p.instrumentId]!.quoteTime } : null,
          marketValue: px != null ? q.mul(px).toString() : null,
          unrealizedPnl: px != null ? q.mul(new Decimal(px).sub(p.avgCost)).toString() : null,
        };
      }),
      valuation: val,
      fx,
      performance: {
        points: snaps.map((s) => ({ t: s.at, equity: s.equity, incomplete: s.incomplete })),
        netReturnPct: val.equity != null ? new Decimal(val.equity).div(acc.initial_cash).sub(1).mul(100).toFixed(2) : null,
        maxDrawdownPct: curve.length ? (maxDrawdown(curve) * 100).toFixed(2) : null,
      },
    };
  }

  private async replayMarks(sessionId: string): Promise<Record<string, string>> {
    const s = (await this.db.query('SELECT instrument_id, cursor_index FROM replay_sessions WHERE id = $1', [sessionId])).rows[0];
    if (!s) return {};
    const c = (await this.db.query('SELECT c FROM replay_candles WHERE session_id = $1 AND idx = $2', [sessionId, s.cursor_index])).rows[0];
    return c ? { [s.instrument_id]: c.c } : {};
  }

  async snapshot(accountId: string) {
    const acc = (await this.db.query('SELECT user_id, kind FROM sim_accounts WHERE id = $1', [accountId])).rows[0];
    if (!acc || acc.kind !== 'main') return;
    const p = await this.portfolio(acc.user_id, accountId);
    await this.db.query('INSERT INTO equity_snapshots (account_id, at, equity, incomplete) VALUES ($1, date_trunc(\'second\', now()), $2, $3) ON CONFLICT DO NOTHING', [accountId, p.valuation.equity, p.valuation.incomplete]);
  }

  private async snapshotAll() {
    const rows = (await this.db.query(`SELECT DISTINCT account_id FROM sim_positions p JOIN sim_accounts a ON a.id = p.account_id WHERE a.kind = 'main' AND p.qty <> 0`)).rows;
    for (const r of rows) await this.snapshot(r.account_id);
  }
}
