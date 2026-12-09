import type { Freshness, SessionState } from './types';
import { expectsUpdates } from './sessions';

export interface FreshnessInput {
  /** Dernière activité confirmée pour l'instrument (cotation OU heartbeat fournisseur), ms epoch. */
  lastActivityMs: number | null;
  nowMs: number;
  session: SessionState;
  /** Délai au-delà duquel l'absence de mise à jour rend la donnée obsolète. */
  staleAfterMs: number;
  /** Le connecteur fournisseur est-il connecté ? (false = coupure détectée) */
  providerConnected: boolean;
  /** Le flux fournit-il les cotations hors séance (pré/après-Bourse) ? */
  extendedHours?: boolean;
}

/**
 * Règles :
 * 1. pas de donnée → no_data
 * 2. connecteur déconnecté alors que la séance attend des mises à jour → interrupted
 * 3. séance fermée (ou pause) → closed_market : l'absence de mise à jour est normale
 * 4. âge > staleAfter pendant une séance active → stale
 * 5. sinon fresh
 */
export function computeFreshness(i: FreshnessInput): Freshness {
  if (i.lastActivityMs == null) return i.providerConnected ? 'no_data' : 'interrupted';
  const active =
    expectsUpdates(i.session) || i.session === 'unknown' || (!!i.extendedHours && (i.session === 'pre' || i.session === 'post'));
  if (!i.providerConnected && active) return 'interrupted';
  if (!active) return 'closed_market';
  if (i.nowMs - i.lastActivityMs > i.staleAfterMs) return 'stale';
  return 'fresh';
}

/** Une cotation est-elle exploitable pour exécuter un ordre simulé ? */
export function isExecutable(f: Freshness): boolean {
  return f === 'fresh';
}
