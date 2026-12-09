import { describe, it, expect } from 'vitest';
import { evaluateOnTick, evaluateOnBar, applyFill, preTradeCheck, valuate, maxDrawdown, type SimOrder, type Ledger, DEFAULT_MODEL } from '../../shared/sim';

const order = (o: Partial<SimOrder>): SimOrder => ({ id: '1', side: 'buy', type: 'market', qty: '2', filledQty: '0', limitPrice: null, stopPrice: null, status: 'pending', triggered: false, expiresAt: null, createdAt: 0, ...o });
const tick = { last: '100', bid: '99.9', ask: '100.1', timeMs: 1000, executable: true };
const model = { ...DEFAULT_MODEL, slippageBps: 0, feeBps: 10 };

describe('moteur de simulation (cotations)', () => {
  it('ordre au marché acheté au ask, frais 10 bps', () => {
    const r = evaluateOnTick(order({}), tick, model);
    expect(r.status).toBe('filled');
    expect(r.fills[0].price).toBe('100.1');
    expect(r.fills[0].fee).toBe('0.2002');
  });
  it('bloqué si flux obsolète', () => {
    const r = evaluateOnTick(order({}), { ...tick, executable: false }, model);
    expect(r.fills).toHaveLength(0);
    expect(r.status).toBe('pending');
    expect(r.note).toMatch(/obsolète/);
  });
  it('limite : exécution partielle plafonnée à la taille de la transaction', () => {
    const r = evaluateOnTick(order({ type: 'limit', limitPrice: '101' }), { ...tick, tradeSize: '0.5' }, model);
    expect(r.status).toBe('partially_filled');
    expect(r.fills[0].qty).toBe('0.5');
    expect(r.fills[0].price).toBe('100.1');
  });
  it('limite non atteinte reste en attente', () => {
    expect(evaluateOnTick(order({ type: 'limit', limitPrice: '99' }), tick, model).fills).toHaveLength(0);
  });
  it('stop de vente déclenché puis exécuté au bid', () => {
    const r = evaluateOnTick(order({ side: 'sell', type: 'stop', stopPrice: '100.5' }), tick, model);
    expect(r.triggered).toBe(true);
    expect(r.fills[0].price).toBe('99.9');
  });
  it('expiration', () => {
    expect(evaluateOnTick(order({ expiresAt: 500 }), tick, model).status).toBe('expired');
  });
  it('sans bid/ask : dernier prix ± demi-spread modélisé', () => {
    const r = evaluateOnTick(order({}), { last: '100', bid: null, ask: null, timeMs: 1, executable: true }, { ...model, spreadBps: 20 });
    expect(r.fills[0].price).toBe('100.1');
  });
});

describe('moteur de simulation (OHLC)', () => {
  const bar = { t: 10, o: 100, h: 105, l: 95, c: 102, v: null };
  it('limite d’achat touchée au prix limite', () => {
    expect(evaluateOnBar(order({ type: 'limit', limitPrice: '96' }), bar, model).fills[0].price).toBe('96');
  });
  it('limite d’achat au-dessus de l’ouverture → exécution à l’ouverture', () => {
    expect(evaluateOnBar(order({ type: 'limit', limitPrice: '101' }), bar, model).fills[0].price).toBe('100');
  });
  it('stop-limite déclenché : exécution reportée (ordre intra-bougie inconnu)', () => {
    const r = evaluateOnBar(order({ type: 'stop_limit', stopPrice: '104', limitPrice: '104.5' }), bar, model);
    expect(r.triggered).toBe(true);
    expect(r.fills).toHaveLength(0);
  });
});

describe('portefeuille', () => {
  it('achat, vente partielle, P&L réalisé', () => {
    let l: Ledger = { cash: { USD: '1000' }, positions: {} };
    l = applyFill(l, { instrumentId: 'X', currency: 'USD', side: 'buy', qty: '2', price: '100', fee: '1' });
    expect(l.cash.USD).toBe('799');
    expect(l.positions.X.avgCost).toBe('100.5');
    l = applyFill(l, { instrumentId: 'X', currency: 'USD', side: 'sell', qty: '1', price: '110', fee: '1' });
    expect(l.cash.USD).toBe('908');
    expect(l.positions.X.realizedPnl).toBe('8.5');
  });
  it('refus : fonds insuffisants, découvert', () => {
    const l = { cash: { USD: '10' }, positions: {} };
    expect(preTradeCheck(l, { instrumentId: 'X', currency: 'USD', side: 'buy', qty: '1', estPrice: '100' })).toMatch(/insuffisant/);
    expect(preTradeCheck(l, { instrumentId: 'X', currency: 'USD', side: 'sell', qty: '1', estPrice: '100' })).toMatch(/découvert/);
  });
  it('valorisation incomplète si taux de change manquant', () => {
    const l = { cash: { USD: '100', EUR: '50' }, positions: {} };
    const v = valuate(l, {}, {}, 'USD');
    expect(v.incomplete).toBe(true);
    expect(v.equity).toBeNull();
    expect(v.missingRates).toEqual(['EUR']);
    expect(valuate(l, {}, { EUR: '1.1' }, 'USD').equity).toBe('155');
  });
  it('drawdown', () => {
    expect(maxDrawdown([100, 120, 90, 130])).toBeCloseTo(-0.25);
  });
});
