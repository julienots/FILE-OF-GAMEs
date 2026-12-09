import type { DataStatus, Freshness, SessionState } from '../../shared/types';
import { DATA_STATUS_LABEL, FRESHNESS_LABEL, SESSION_LABEL } from '../../shared/types';

export const tzDefault = () => Intl.DateTimeFormat().resolvedOptions().timeZone || 'Europe/Paris';

export function fmtPrice(v: string | number | null | undefined, decimals = 2): string {
  if (v == null || v === '') return '—';
  const n = Number(v);
  if (!isFinite(n)) return '—';
  const d = Math.min(Math.max(decimals, 0), 10);
  return n.toLocaleString('fr-FR', { minimumFractionDigits: d, maximumFractionDigits: d });
}

export function fmtNum(v: string | number | null | undefined, max = 4): string {
  if (v == null || v === '') return '—';
  const n = Number(v);
  return isFinite(n) ? n.toLocaleString('fr-FR', { maximumFractionDigits: max }) : '—';
}

export function fmtPct(v: number | null | undefined): string {
  if (v == null || !isFinite(v)) return '—';
  return `${v > 0 ? '+' : ''}${v.toLocaleString('fr-FR', { minimumFractionDigits: 2, maximumFractionDigits: 2 })} %`;
}

export function fmtTime(iso: string | null | undefined, tz: string, withDate = false): string {
  if (!iso || iso.startsWith('1970')) return '—';
  const d = new Date(iso);
  return d.toLocaleString('fr-FR', { timeZone: tz, hour: '2-digit', minute: '2-digit', second: '2-digit', ...(withDate ? { day: '2-digit', month: '2-digit', year: 'numeric' } : {}) });
}

export function fmtAge(iso: string | null | undefined, now = Date.now()): string {
  if (!iso || iso.startsWith('1970')) return '';
  const s = Math.max(0, Math.round((now - Date.parse(iso)) / 1000));
  if (s < 60) return `il y a ${s} s`;
  if (s < 3600) return `il y a ${Math.round(s / 60)} min`;
  if (s < 86400) return `il y a ${Math.round(s / 3600)} h`;
  return `il y a ${Math.round(s / 86400)} j`;
}

export const statusLabel = (s: DataStatus) => DATA_STATUS_LABEL[s] ?? s;
export const freshLabel = (f: Freshness) => FRESHNESS_LABEL[f] ?? f;
export const sessionLabel = (s: SessionState) => SESSION_LABEL[s] ?? s;

export const CLASS_LABEL: Record<string, string> = {
  equity: 'Action',
  etf: 'ETF',
  index: 'Indice (consultable)',
  fx: 'Devise',
  crypto_pair: 'Crypto (paire plateforme)',
  crypto_aggregate: 'Crypto (cotation fournisseur)',
  commodity_spot: 'Matière première (spot)',
  future: 'Future',
  option: 'Option',
  bond: 'Obligation',
  rate: 'Taux',
};

export const ORDER_STATUS: Record<string, string> = {
  pending: 'En attente',
  partially_filled: 'Partiellement exécuté',
  filled: 'Exécuté',
  cancelled: 'Annulé',
  expired: 'Expiré',
  rejected: 'Rejeté',
};

export const ORDER_TYPE: Record<string, string> = { market: 'Au marché', limit: 'À cours limité', stop: 'Stop', stop_limit: 'Stop limite' };
export const ALERT_KIND: Record<string, string> = {
  price_above: 'Prix ≥ seuil',
  price_below: 'Prix ≤ seuil',
  cross_up: 'Franchissement à la hausse',
  cross_down: 'Franchissement à la baisse',
  pct_change: 'Variation en % sur fenêtre',
  volume_above: 'Volume ≥ seuil',
};
