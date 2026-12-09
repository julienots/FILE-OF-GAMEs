import { describe, it, expect } from 'vitest';
import { evaluateAlert, initialAlertState, type AlertDef } from '../../shared/alerts';

const def = (o: Partial<AlertDef>): AlertDef => ({ id: 'a', kind: 'price_above', threshold: 100, recurring: true, cooldownSec: 0, active: true, ...o });
const run = (a: AlertDef, inputs: [number, number, string?][]) => {
  let s = initialAlertState();
  const fires: number[] = [];
  inputs.forEach(([price, t, key], i) => {
    const r = evaluateAlert(a, s, { price, volume: null, timeMs: t, eventKey: key ?? String(i) });
    s = r.state;
    if (r.fire) fires.push(i);
  });
  return fires;
};

describe('alertes', () => {
  it('seuil : se déclenche une fois puis se réarme après repassage', () => {
    expect(run(def({}), [[99, 1], [101, 2], [102, 3], [99, 4], [101, 5]])).toEqual([1, 4]);
  });
  it('événement en double ignoré', () => {
    expect(run(def({}), [[99, 1, 'x'], [101, 2, 'y'], [99, 3, 'z'], [101, 4, 'y2'], [101, 4, 'y2']])).toEqual([1, 3]);
    expect(run(def({ kind: 'cross_up' }), [[99, 1, 'a'], [101, 2, 'b'], [101, 2, 'b']])).toEqual([1]);
  });
  it('délai entre notifications', () => {
    expect(run(def({ cooldownSec: 10 }), [[101, 0], [99, 1000], [101, 2000], [99, 3000], [101, 20000]])).toEqual([0, 4]);
  });
  it('franchissement baissier', () => {
    expect(run(def({ kind: 'cross_down' }), [[101, 1], [100.5, 2], [99, 3], [98, 4]])).toEqual([2]);
  });
  it('variation % sur fenêtre', () => {
    const a = def({ kind: 'pct_change', threshold: 5, windowSec: 60 });
    expect(run(a, [[100, 0], [103, 10_000], [106, 20_000]])).toEqual([2]);
    expect(run(a, [[100, 0], [106, 120_000]])).toEqual([]); // hors fenêtre
  });
  it('unique : désactivation demandée', () => {
    const r = evaluateAlert(def({ recurring: false }), initialAlertState(), { price: 101, volume: null, timeMs: 1, eventKey: 'k' });
    expect(r.fire && r.deactivate).toBe(true);
  });
});
