/**
 * Évaluation pure des alertes (utilisée par le worker serveur et par le replay).
 *
 * Sémantique :
 *  - price_above / price_below : condition de niveau. Une alerte récurrente se RÉARME seulement
 *    après que la condition est redevenue fausse (hystérésis), puis respecte le délai `cooldownSec`.
 *  - cross_up / cross_down : franchissement entre la cotation précédente et la courante.
 *  - pct_change : variation absolue ≥ seuil (%) entre la plus ancienne cotation de la fenêtre
 *    glissante `windowSec` et la cotation courante.
 *  - volume_above : volume (24 h glissantes ou séance, selon le fournisseur) ≥ seuil ; exige un
 *    volume réellement fourni par le flux.
 * Déduplication : un même événement fournisseur (eventKey) ne peut déclencher deux fois.
 * La contrainte UNIQUE(alert_id, event_key) en base garantit la même chose entre processus.
 */

export type AlertKind = 'price_above' | 'price_below' | 'cross_up' | 'cross_down' | 'pct_change' | 'volume_above';

export interface AlertDef {
  id: string;
  kind: AlertKind;
  threshold: number; // prix, % ou volume selon le type
  windowSec?: number | null;
  recurring: boolean;
  cooldownSec: number;
  active: boolean;
}

export interface AlertState {
  armed: boolean;
  lastPrice: number | null;
  lastTriggeredMs: number | null;
  lastEventKey: string | null;
  window: [number, number][]; // [ms, prix]
}

export const initialAlertState = (): AlertState => ({ armed: true, lastPrice: null, lastTriggeredMs: null, lastEventKey: null, window: [] });

export interface AlertInput {
  price: number | null;
  volume: number | null;
  timeMs: number; // horodatage de la cotation (fournisseur)
  eventKey: string;
}

export interface AlertEval {
  fire: boolean;
  state: AlertState;
  reason: string | null;
  /** Désactiver l'alerte (déclenchement unique). */
  deactivate: boolean;
}

function condition(a: AlertDef, s: AlertState, i: AlertInput): { ok: boolean; detail: string } | null {
  const p = i.price;
  switch (a.kind) {
    case 'price_above':
      return p == null ? null : { ok: p >= a.threshold, detail: `Prix ${p} ≥ ${a.threshold}` };
    case 'price_below':
      return p == null ? null : { ok: p <= a.threshold, detail: `Prix ${p} ≤ ${a.threshold}` };
    case 'cross_up':
      return p == null || s.lastPrice == null ? null : { ok: s.lastPrice < a.threshold && p >= a.threshold, detail: `Franchissement haussier de ${a.threshold} (${s.lastPrice} → ${p})` };
    case 'cross_down':
      return p == null || s.lastPrice == null ? null : { ok: s.lastPrice > a.threshold && p <= a.threshold, detail: `Franchissement baissier de ${a.threshold} (${s.lastPrice} → ${p})` };
    case 'pct_change': {
      if (p == null || !s.window.length) return null;
      const ref = s.window[0][1];
      if (ref === 0) return null;
      const pct = (p / ref - 1) * 100;
      return { ok: Math.abs(pct) >= a.threshold, detail: `Variation ${pct.toFixed(2)} % sur ${a.windowSec ?? 0} s (seuil ${a.threshold} %)` };
    }
    case 'volume_above':
      return i.volume == null ? null : { ok: i.volume >= a.threshold, detail: `Volume ${i.volume} ≥ ${a.threshold}` };
  }
}

export function evaluateAlert(a: AlertDef, prev: AlertState, i: AlertInput): AlertEval {
  const s: AlertState = { ...prev, window: prev.window.slice() };
  const done = (fire: boolean, reason: string | null, deactivate = false): AlertEval => {
    if (i.price != null) s.lastPrice = i.price;
    return { fire, state: s, reason, deactivate };
  };
  if (!a.active) return done(false, null);
  if (i.eventKey === prev.lastEventKey) return { fire: false, state: prev, reason: 'Événement en double ignoré', deactivate: false };
  s.lastEventKey = i.eventKey;
  if (a.kind === 'pct_change' && i.price != null) {
    const win = (a.windowSec ?? 60) * 1000;
    s.window = s.window.filter(([t]) => t >= i.timeMs - win);
  }
  const c = condition(a, s, i);
  if (a.kind === 'pct_change' && i.price != null) s.window.push([i.timeMs, i.price]);
  if (!c) return done(false, null);
  if (!c.ok) {
    s.armed = true;
    return done(false, null);
  }
  if (!s.armed) return done(false, null);
  if (s.lastTriggeredMs != null && i.timeMs - s.lastTriggeredMs < a.cooldownSec * 1000) return done(false, 'Délai entre notifications non écoulé');
  s.armed = false;
  s.lastTriggeredMs = i.timeMs;
  if (a.kind === 'pct_change') s.window = []; // repartir d'une nouvelle référence
  return done(true, c.detail, !a.recurring);
}
