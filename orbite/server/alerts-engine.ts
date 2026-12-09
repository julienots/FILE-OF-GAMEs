import type { Db } from './db/pool';
import type { MarketHub, QuoteView } from './hub';
import type { Notifier } from './notifier';
import type { Catalog } from './catalog';
import { evaluateAlert, initialAlertState, type AlertDef, type AlertState } from '../shared/alerts';
import { DATA_STATUS_LABEL, FRESHNESS_LABEL } from '../shared/types';

interface Loaded { def: AlertDef; userId: string; instrumentId: string; note: string | null }

/**
 * Évalue les alertes côté serveur sur chaque cotation reçue (l'app peut être fermée).
 * Moment de DÉTECTION = detected_at (horloge serveur à l'évaluation) ; horodatage de la cotation =
 * quote_time (fournisseur) ; ENVOI de la notification = notified_at. L'arrivée sur l'appareil dépend
 * du service push du système et n'est pas mesurable côté serveur.
 */
export class AlertEngine {
  private alerts = new Map<string, Loaded>();
  private states = new Map<string, AlertState>();
  private chain = new Map<string, Promise<void>>();
  private listener = (v: QuoteView) => this.enqueue(v);
  triggersInserted = 0;
  duplicatesBlocked = 0;

  constructor(private db: Db, private hub: MarketHub, private catalog: Catalog, private notifier: Notifier) {}

  async start() {
    const rows = (await this.db.query('SELECT * FROM alerts WHERE active')).rows;
    for (const r of rows) this.put(r);
    this.hub.acquire('alerts', [...new Set(rows.map((r) => r.instrument_id))]);
    this.hub.on('quote', this.listener);
  }

  stop() {
    this.hub.off('quote', this.listener);
    this.hub.release('alerts');
  }

  private put(r: any) {
    const def: AlertDef = { id: r.id, kind: r.kind, threshold: Number(r.threshold), windowSec: r.window_sec, recurring: r.recurring, cooldownSec: r.cooldown_sec, active: r.active };
    this.alerts.set(r.id, { def, userId: r.user_id, instrumentId: r.instrument_id, note: r.note });
    if (!this.states.has(r.id)) {
      const s = initialAlertState();
      s.lastTriggeredMs = r.last_triggered_at ? Date.parse(r.last_triggered_at) : null;
      this.states.set(r.id, s);
    }
  }

  /** À appeler après création / modification / suppression d'une alerte. */
  async reload(alertId: string) {
    const r = (await this.db.query('SELECT * FROM alerts WHERE id = $1', [alertId])).rows[0];
    const prev = this.alerts.get(alertId);
    if (!r || !r.active) {
      this.alerts.delete(alertId);
      this.states.delete(alertId);
      if (prev && ![...this.alerts.values()].some((a) => a.instrumentId === prev.instrumentId)) this.hub.release('alerts', [prev.instrumentId]);
      return;
    }
    if (prev && prev.def.threshold !== Number(r.threshold)) this.states.delete(alertId);
    this.put(r);
    this.hub.acquire('alerts', [r.instrument_id]);
  }

  private enqueue(v: QuoteView) {
    const prev = this.chain.get(v.instrumentId) ?? Promise.resolve();
    const next = prev.then(() => this.evaluate(v)).catch((e) => console.error('[alertes]', e));
    this.chain.set(v.instrumentId, next);
  }

  /** Attend la fin des évaluations en cours (tests). */
  async idle() {
    await Promise.all([...this.chain.values()]);
  }

  private async evaluate(v: QuoteView) {
    const priceStr = v.last ?? v.indicative ?? (v.bid && v.ask ? String((Number(v.bid) + Number(v.ask)) / 2) : null);
    const price = priceStr != null ? Number(priceStr) : null;
    for (const a of this.alerts.values()) {
      if (a.instrumentId !== v.instrumentId) continue;
      const st = this.states.get(a.def.id) ?? initialAlertState();
      const eventKey = v.eventId ?? `${v.quoteTime}|${priceStr}`;
      const res = evaluateAlert(a.def, st, { price, volume: v.volume != null ? Number(v.volume) : null, timeMs: Date.parse(v.quoteTime), eventKey });
      this.states.set(a.def.id, res.state);
      if (!res.fire) continue;
      await this.fire(a, v, eventKey, price, res.reason ?? '', res.deactivate);
    }
  }

  private async fire(a: Loaded, v: QuoteView, eventKey: string, price: number | null, reason: string, deactivate: boolean) {
    const inst = this.catalog.get(a.instrumentId);
    const statusTxt = DATA_STATUS_LABEL[v.status];
    const warn = v.status !== 'DIRECT' || v.freshness !== 'fresh' ? ` — données ${statusTxt}, ${FRESHNESS_LABEL[v.freshness].toLowerCase()}` : '';
    const message = `${inst?.symbol ?? a.instrumentId} (${inst?.venueName ?? ''}) : ${reason}${warn}`;
    const ins = await this.db.query(
      `INSERT INTO alert_triggers (alert_id, user_id, event_key, quote_time, price, data_status, freshness, message)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) ON CONFLICT (alert_id, event_key) DO NOTHING RETURNING id, detected_at`,
      [a.def.id, a.userId, eventKey, v.quoteTime, price, v.status, v.freshness, message],
    );
    if (!ins.rowCount) {
      this.duplicatesBlocked++;
      return; // déjà déclenchée pour cet événement (autre processus ou doublon fournisseur)
    }
    this.triggersInserted++;
    await this.db.query('UPDATE alerts SET last_triggered_at = now(), active = CASE WHEN $2 THEN false ELSE active END WHERE id = $1', [a.def.id, deactivate]);
    if (deactivate) {
      this.alerts.delete(a.def.id);
      this.states.delete(a.def.id);
    }
    const trig = { id: ins.rows[0].id, alertId: a.def.id, userId: a.userId, instrumentId: a.instrumentId, message, price, quoteTime: v.quoteTime, detectedAt: ins.rows[0].detected_at, dataStatus: v.status, freshness: v.freshness };
    this.hub.publish('alert', trig);
    const result = await this.notifier.send(a.userId, { title: `Alerte ORBITE — ${inst?.symbol ?? ''}`, body: message, url: `/?instrument=${encodeURIComponent(a.instrumentId)}`, tag: `alert-${a.def.id}` });
    await this.db.query('UPDATE alert_triggers SET notified_at = now(), notify_result = $2 WHERE id = $1', [trig.id, result]);
  }
}
