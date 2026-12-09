import type { FastifyInstance, preHandlerHookHandler } from 'fastify';
import { z } from 'zod';
import { createHash } from 'node:crypto';
import Decimal from 'decimal.js';
import type { Ctx } from '../app';
import { toCsv, validateJournalCsv, JOURNAL_COLUMNS, type JournalImportRow } from '../../shared/csv';
import { audit } from '../auth';

const SRC_FR: Record<string, string> = { simulation: 'simulation', import: 'import', manuel: 'manuel' };
export const importHash = (r: Pick<JournalImportRow, 'executedAt' | 'instrument' | 'side' | 'qty' | 'price'>) =>
  createHash('sha256').update(`import|${r.executedAt}|${r.instrument.toUpperCase()}|${r.side}|${new Decimal(r.qty).toString()}|${new Decimal(r.price).toString()}`).digest('hex').slice(0, 32);

export async function journalRoutes(r: FastifyInstance, ctx: Ctx, auth: preHandlerHookHandler) {
  r.addHook('preHandler', auth);
  const db = ctx.db;

  r.get('/', async (req) => {
    const q = z.object({ tag: z.string().max(40).optional(), accountKind: z.enum(['main', 'replay', 'all']).default('all') }).parse(req.query);
    const rows = (
      await db.query(
        `SELECT j.*, a.kind AS account_kind FROM journal_entries j LEFT JOIN sim_accounts a ON a.id = j.account_id
         WHERE j.user_id = $1 AND ($2::text IS NULL OR $2 = ANY(j.tags)) AND ($3 = 'all' OR a.kind = $3) ORDER BY j.executed_at DESC LIMIT 1000`,
        [req.user!.id, q.tag ?? null, q.accountKind],
      )
    ).rows;
    return { entries: rows };
  });

  r.patch('/:id', async (req, reply) => {
    const { id } = z.object({ id: z.string().uuid() }).parse(req.params);
    const b = z.object({ entryReason: z.string().max(1000).optional(), scenario: z.string().max(1000).optional(), outcome: z.string().max(1000).optional(), tags: z.array(z.string().trim().min(1).max(40)).max(20).optional() }).parse(req.body);
    const u = await db.query(
      `UPDATE journal_entries SET entry_reason = coalesce($3, entry_reason), scenario = coalesce($4, scenario), outcome = coalesce($5, outcome), tags = coalesce($6, tags) WHERE id = $1 AND user_id = $2 RETURNING *`,
      [id, req.user!.id, b.entryReason ?? null, b.scenario ?? null, b.outcome ?? null, b.tags ?? null],
    );
    if (!u.rowCount) return reply.code(404).send({ error: 'Entrée introuvable' });
    return { entry: u.rows[0] };
  });

  r.get('/export.csv', async (req, reply) => {
    const rows = (await db.query('SELECT * FROM journal_entries WHERE user_id = $1 ORDER BY executed_at', [req.user!.id])).rows;
    const csv = toCsv([
      [...JOURNAL_COLUMNS],
      ...rows.map((e) => [new Date(e.executed_at).toISOString(), e.instrument_label, e.side === 'buy' ? 'achat' : 'vente', e.qty, e.price, e.currency, e.fee, e.entry_reason, e.scenario, e.outcome, (e.tags ?? []).join('|'), SRC_FR[e.source]]),
    ]);
    reply.header('Content-Type', 'text/csv; charset=utf-8').header('Content-Disposition', 'attachment; filename="orbite-journal.csv"');
    return '﻿' + csv;
  });

  const analyse = async (userId: string, text: string) => {
    const { rows } = validateJournalCsv(text);
    const seen = new Set<string>();
    const hashes = rows.filter((x) => !x.errors.length).map((x) => importHash(x));
    const existing = new Set((await db.query('SELECT dedupe_hash FROM journal_entries WHERE user_id = $1 AND dedupe_hash = ANY($2)', [userId, hashes])).rows.map((x) => x.dedupe_hash));
    return rows.map((x) => {
      if (x.errors.length) return { ...x, status: 'invalide' as const };
      const h = importHash(x);
      if (existing.has(h)) return { ...x, status: 'doublon (déjà importé)' as const };
      if (seen.has(h)) return { ...x, status: 'doublon (dans le fichier)' as const };
      seen.add(h);
      return { ...x, status: 'valide' as const };
    });
  };

  const CsvBody = z.object({ csv: z.string().max(1_000_000) });

  r.post('/import/preview', async (req) => {
    const rows = await analyse(req.user!.id, CsvBody.parse(req.body).csv);
    return { rows, summary: { total: rows.length, valid: rows.filter((r) => r.status === 'valide').length, duplicates: rows.filter((r) => r.status.startsWith('doublon')).length, invalid: rows.filter((r) => r.status === 'invalide').length } };
  });

  r.post('/import/commit', async (req) => {
    const rows = await analyse(req.user!.id, CsvBody.parse(req.body).csv);
    let inserted = 0;
    for (const x of rows.filter((r) => r.status === 'valide')) {
      const ins = await db.query(
        `INSERT INTO journal_entries (user_id, instrument_label, side, qty, price, currency, fee, executed_at, entry_reason, scenario, outcome, tags, source, dedupe_hash)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,'import',$13) ON CONFLICT DO NOTHING`,
        [req.user!.id, x.instrument, x.side, x.qty, x.price, x.currency, x.fee, x.executedAt, x.entryReason || null, x.scenario || null, x.outcome || null, x.tags, importHash(x)],
      );
      inserted += ins.rowCount ?? 0;
    }
    await audit(db, req.user!.id, 'journal_import', { inserted }, req.ip);
    return { inserted, skipped: rows.length - inserted };
  });

  r.get('/stats', async (req) => {
    const rows = (await db.query(`SELECT j.*, a.kind FROM journal_entries j LEFT JOIN sim_accounts a ON a.id = j.account_id WHERE j.user_id = $1 ORDER BY executed_at`, [req.user!.id])).rows;
    return { stats: journalStats(rows) };
  });
}

/** Statistiques du journal par instrument (méthode du coût moyen), utilisées aussi par l'assistant. */
export function journalStats(rows: any[]) {
  const by = new Map<string, { qty: Decimal; cost: Decimal; realized: Decimal; trades: number; wins: number; losses: number; currency: string }>();
  for (const e of rows) {
    const k = e.instrument_label;
    const s = by.get(k) ?? { qty: new Decimal(0), cost: new Decimal(0), realized: new Decimal(0), trades: 0, wins: 0, losses: 0, currency: e.currency };
    const q = new Decimal(e.qty);
    const px = new Decimal(e.price);
    const fee = new Decimal(e.fee ?? 0);
    if (e.side === 'buy') {
      s.qty = s.qty.add(q);
      s.cost = s.cost.add(q.mul(px)).add(fee);
    } else if (s.qty.gt(0)) {
      const sq = Decimal.min(q, s.qty);
      const avg = s.cost.div(s.qty);
      const pnl = sq.mul(px).sub(fee).sub(sq.mul(avg));
      s.realized = s.realized.add(pnl);
      s.cost = s.cost.sub(sq.mul(avg));
      s.qty = s.qty.sub(sq);
      s.trades++;
      if (pnl.gt(0)) s.wins++;
      else s.losses++;
    }
    by.set(k, s);
  }
  const tags = new Map<string, number>();
  rows.forEach((e) => (e.tags ?? []).forEach((t: string) => tags.set(t, (tags.get(t) ?? 0) + 1)));
  return {
    entries: rows.length,
    annotated: rows.filter((e) => e.entry_reason || e.scenario || e.outcome).length,
    instruments: [...by.entries()].map(([k, s]) => ({ instrument: k, currency: s.currency, closedTrades: s.trades, wins: s.wins, losses: s.losses, realizedPnl: s.realized.toFixed(2), openQty: s.qty.toString() })),
    tags: Object.fromEntries(tags),
  };
}
