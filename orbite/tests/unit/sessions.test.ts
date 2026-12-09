import { describe, it, expect } from 'vitest';
import { sessionState, localParts } from '../../shared/sessions';
import { computeFreshness } from '../../shared/freshness';

describe('horaires de séance et fuseaux', () => {
  it('NYSE ouvert à 15:00 UTC en hiver (10:00 ET), fermé à 14:00 UTC', () => {
    expect(sessionState('US_EQUITY', new Date('2026-12-08T15:00:00Z'))).toBe('open');
    expect(sessionState('US_EQUITY', new Date('2026-12-08T14:00:00Z'))).toBe('pre'); // 09:00 ET
  });
  it('gère le changement d’heure : 13:30 UTC = 9:30 ET en été (EDT)', () => {
    expect(sessionState('US_EQUITY', new Date('2026-07-07T13:30:00Z'))).toBe('open');
    expect(sessionState('US_EQUITY', new Date('2026-12-08T13:30:00Z'))).toBe('pre'); // 8:30 EST
  });
  it('week-end fermé, crypto 24/7', () => {
    expect(sessionState('US_EQUITY', new Date('2026-12-12T16:00:00Z'))).toBe('closed');
    expect(sessionState('CRYPTO_24_7', new Date('2026-12-12T16:00:00Z'))).toBe('always_open');
  });
  it('Tokyo pause méridienne, Hong Kong ouvert', () => {
    expect(sessionState('TSE', new Date('2026-12-08T03:00:00Z'))).toBe('break'); // 12:00 JST
    expect(sessionState('HKEX', new Date('2026-12-08T02:00:00Z'))).toBe('open'); // 10:00 HKT
  });
  it('Euronext : 8:30 UTC en hiver = 9:30 Paris → ouvert', () => {
    expect(sessionState('EURONEXT', new Date('2026-12-08T08:30:00Z'))).toBe('open');
    expect(localParts(new Date('2026-03-29T01:30:00Z'), 'Europe/Paris').minutes).toBe(3 * 60 + 30); // passage heure d'été
  });
  it('FX ferme vendredi 17h ET et rouvre dimanche 17h ET', () => {
    expect(sessionState('FX_24_5', new Date('2026-12-11T23:00:00Z'))).toBe('closed');
    expect(sessionState('FX_24_5', new Date('2026-12-13T23:00:00Z'))).toBe('open');
  });
});

describe('fraîcheur', () => {
  const base = { nowMs: 100_000, staleAfterMs: 10_000, providerConnected: true };
  it('fresh / stale / interrupted / closed', () => {
    expect(computeFreshness({ ...base, lastActivityMs: 95_000, session: 'open' })).toBe('fresh');
    expect(computeFreshness({ ...base, lastActivityMs: 50_000, session: 'open' })).toBe('stale');
    expect(computeFreshness({ ...base, lastActivityMs: 95_000, session: 'open', providerConnected: false })).toBe('interrupted');
    expect(computeFreshness({ ...base, lastActivityMs: 1, session: 'closed' })).toBe('closed_market');
    expect(computeFreshness({ ...base, lastActivityMs: null, session: 'open' })).toBe('no_data');
  });
  it('après-Bourse sans flux étendu = marché fermé, pas obsolète', () => {
    expect(computeFreshness({ ...base, lastActivityMs: 1, session: 'post' })).toBe('closed_market');
    expect(computeFreshness({ ...base, lastActivityMs: 1, session: 'post', extendedHours: true })).toBe('stale');
  });
});
