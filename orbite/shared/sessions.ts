import type { SessionState } from './types';

/**
 * Horaires de séance réguliers par place, exprimés en heure LOCALE de la place.
 * Les changements d'heure (DST) sont gérés en convertissant l'instant UTC dans le fuseau
 * IANA de la place via Intl. LIMITE CONNUE : les jours fériés et séances écourtées ne sont
 * pas modélisés (aucun calendrier officiel intégré) : le statut affiché est alors « ouverte »
 * selon l'horaire théorique, et la fraîcheur du flux permet de détecter l'absence de cotation.
 */
export interface SessionWindow {
  start: string; // HH:MM local
  end: string; // HH:MM local (exclusif)
  state: Exclude<SessionState, 'closed' | 'always_open' | 'unknown' | 'break'>;
}

export interface SessionTemplate {
  key: string;
  timezone: string;
  days: number[]; // 1 = lundi … 7 = dimanche
  windows: SessionWindow[];
  alwaysOpen?: boolean;
  source: string;
}

export const SESSION_TEMPLATES: Record<string, SessionTemplate> = {
  CRYPTO_24_7: { key: 'CRYPTO_24_7', timezone: 'UTC', days: [1, 2, 3, 4, 5, 6, 7], windows: [], alwaysOpen: true, source: 'Plateformes crypto : négociation continue' },
  US_EQUITY: {
    key: 'US_EQUITY',
    timezone: 'America/New_York',
    days: [1, 2, 3, 4, 5],
    windows: [
      { start: '04:00', end: '09:30', state: 'pre' },
      { start: '09:30', end: '16:00', state: 'open' },
      { start: '16:00', end: '20:00', state: 'post' },
    ],
    source: 'NYSE / Nasdaq : séance régulière 9:30–16:00 ET, étendue 4:00–20:00 ET',
  },
  EURONEXT: {
    key: 'EURONEXT',
    timezone: 'Europe/Paris',
    days: [1, 2, 3, 4, 5],
    windows: [
      { start: '07:15', end: '09:00', state: 'pre' },
      { start: '09:00', end: '17:30', state: 'open' },
      { start: '17:30', end: '17:40', state: 'post' },
    ],
    source: 'Euronext Paris/Amsterdam/Bruxelles : continu 9:00–17:30 CET',
  },
  XETRA: {
    key: 'XETRA',
    timezone: 'Europe/Berlin',
    days: [1, 2, 3, 4, 5],
    windows: [
      { start: '08:00', end: '09:00', state: 'pre' },
      { start: '09:00', end: '17:30', state: 'open' },
    ],
    source: 'Xetra : continu 9:00–17:30 CET',
  },
  LSE: {
    key: 'LSE',
    timezone: 'Europe/London',
    days: [1, 2, 3, 4, 5],
    windows: [
      { start: '07:50', end: '08:00', state: 'pre' },
      { start: '08:00', end: '16:30', state: 'open' },
      { start: '16:30', end: '16:35', state: 'post' },
    ],
    source: 'LSE SETS : continu 8:00–16:30 heure de Londres',
  },
  TSE: {
    key: 'TSE',
    timezone: 'Asia/Tokyo',
    days: [1, 2, 3, 4, 5],
    windows: [
      { start: '09:00', end: '11:30', state: 'open' },
      { start: '12:30', end: '15:30', state: 'open' },
    ],
    source: 'Bourse de Tokyo : 9:00–11:30 et 12:30–15:30 JST',
  },
  HKEX: {
    key: 'HKEX',
    timezone: 'Asia/Hong_Kong',
    days: [1, 2, 3, 4, 5],
    windows: [
      { start: '09:00', end: '09:30', state: 'pre' },
      { start: '09:30', end: '12:00', state: 'open' },
      { start: '13:00', end: '16:00', state: 'open' },
      { start: '16:00', end: '16:10', state: 'post' },
    ],
    source: 'HKEX : 9:30–12:00 et 13:00–16:00 HKT',
  },
  CME_GLOBEX: {
    key: 'CME_GLOBEX',
    timezone: 'America/New_York',
    days: [1, 2, 3, 4, 5, 7],
    windows: [
      { start: '00:00', end: '17:00', state: 'open' },
      { start: '18:00', end: '24:00', state: 'open' },
    ],
    source: 'CME Globex (métaux, énergie, futures d’indices) : dimanche 18:00 → vendredi 17:00 ET, pause quotidienne 17:00–18:00 ; jours fériés non modélisés',
  },
  CBOT_GRAINS: {
    key: 'CBOT_GRAINS',
    timezone: 'America/Chicago',
    days: [1, 2, 3, 4, 5, 7],
    windows: [
      { start: '00:00', end: '07:45', state: 'open' },
      { start: '08:30', end: '13:20', state: 'open' },
      { start: '19:00', end: '24:00', state: 'open' },
    ],
    source: 'CBOT céréales : 19:00–07:45 et 8:30–13:20 CT, du dimanche soir au vendredi 13:20 ; jours fériés non modélisés',
  },
  ICE_SOFTS: {
    key: 'ICE_SOFTS',
    timezone: 'America/New_York',
    days: [1, 2, 3, 4, 5],
    windows: [{ start: '03:30', end: '13:30', state: 'open' }],
    source: 'ICE US « softs » (café, sucre, cacao) : environ 3:30–13:30 ET selon le contrat (fenêtre englobante approximative)',
  },
  SIX: { key: 'SIX', timezone: 'Europe/Zurich', days: [1, 2, 3, 4, 5], windows: [{ start: '09:00', end: '17:30', state: 'open' }], source: 'SIX Swiss Exchange : continu 9:00–17:30 heure de Zurich' },
  BME: { key: 'BME', timezone: 'Europe/Madrid', days: [1, 2, 3, 4, 5], windows: [{ start: '09:00', end: '17:30', state: 'open' }], source: 'Bolsa de Madrid : continu 9:00–17:30 heure de Madrid' },
  BORSA_IT: { key: 'BORSA_IT', timezone: 'Europe/Rome', days: [1, 2, 3, 4, 5], windows: [{ start: '09:00', end: '17:30', state: 'open' }], source: 'Borsa Italiana : continu 9:00–17:30 heure de Rome' },
  SSE: {
    key: 'SSE',
    timezone: 'Asia/Shanghai',
    days: [1, 2, 3, 4, 5],
    windows: [
      { start: '09:30', end: '11:30', state: 'open' },
      { start: '13:00', end: '15:00', state: 'open' },
    ],
    source: 'Bourse de Shanghai : 9:30–11:30 et 13:00–15:00 heure de Pékin',
  },
  BSE_IN: { key: 'BSE_IN', timezone: 'Asia/Kolkata', days: [1, 2, 3, 4, 5], windows: [{ start: '09:15', end: '15:30', state: 'open' }], source: 'BSE / NSE : 9:15–15:30 IST' },
  KRX: { key: 'KRX', timezone: 'Asia/Seoul', days: [1, 2, 3, 4, 5], windows: [{ start: '09:00', end: '15:30', state: 'open' }], source: 'Korea Exchange : 9:00–15:30 KST' },
  ASX: { key: 'ASX', timezone: 'Australia/Sydney', days: [1, 2, 3, 4, 5], windows: [{ start: '10:00', end: '16:00', state: 'open' }], source: 'ASX : 10:00–16:00 heure de Sydney' },
  TSX: { key: 'TSX', timezone: 'America/Toronto', days: [1, 2, 3, 4, 5], windows: [{ start: '09:30', end: '16:00', state: 'open' }], source: 'Bourse de Toronto : 9:30–16:00 ET' },
  B3: { key: 'B3', timezone: 'America/Sao_Paulo', days: [1, 2, 3, 4, 5], windows: [{ start: '10:00', end: '18:00', state: 'open' }], source: 'B3 São Paulo : environ 10:00–18:00 heure de Brasília (fenêtre approximative)' },
  FX_24_5: {
    key: 'FX_24_5',
    timezone: 'America/New_York',
    days: [1, 2, 3, 4, 5, 7],
    windows: [{ start: '00:00', end: '24:00', state: 'open' }],
    source: 'Marché des changes : dimanche 17:00 ET → vendredi 17:00 ET (approximation par jour)',
  },
};

const WEEKDAY: Record<string, number> = { Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6, Sun: 7 };

/** Décompose un instant UTC dans un fuseau IANA (gère l'heure d'été). */
export function localParts(date: Date, timeZone: string): { weekday: number; minutes: number; ymd: string } {
  const fmt = new Intl.DateTimeFormat('en-US', {
    timeZone,
    weekday: 'short',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  });
  const parts: Record<string, string> = {};
  for (const p of fmt.formatToParts(date)) parts[p.type] = p.value;
  const hour = Number(parts.hour) % 24;
  return {
    weekday: WEEKDAY[parts.weekday] ?? 0,
    minutes: hour * 60 + Number(parts.minute),
    ymd: `${parts.year}-${parts.month}-${parts.day}`,
  };
}

const toMin = (hhmm: string) => {
  const [h, m] = hhmm.split(':').map(Number);
  return h * 60 + m;
};

export function sessionState(templateKey: string, at: Date = new Date()): SessionState {
  const tpl = SESSION_TEMPLATES[templateKey];
  if (!tpl) return 'unknown';
  if (tpl.alwaysOpen) return 'always_open';
  const { weekday, minutes } = localParts(at, tpl.timezone);
  if (tpl.key === 'FX_24_5') {
    // Ouverture dimanche 17:00 ET, fermeture vendredi 17:00 ET.
    if (weekday === 6) return 'closed';
    if (weekday === 7) return minutes >= 17 * 60 ? 'open' : 'closed';
    if (weekday === 5) return minutes < 17 * 60 ? 'open' : 'closed';
    return 'open';
  }
  if (!tpl.days.includes(weekday)) return 'closed';
  // Futures CME/CBOT : la semaine s'ouvre le dimanche soir et se ferme le vendredi à la clôture du jour.
  if (tpl.key === 'CME_GLOBEX' || tpl.key === 'CBOT_GRAINS') {
    const reopen = tpl.key === 'CME_GLOBEX' ? 18 * 60 : 19 * 60;
    const fridayClose = tpl.key === 'CME_GLOBEX' ? 17 * 60 : 13 * 60 + 20;
    if (weekday === 7) return minutes >= reopen ? 'open' : 'closed';
    if (weekday === 5 && minutes >= fridayClose) return 'closed';
  }
  for (const w of tpl.windows) {
    if (minutes >= toMin(w.start) && minutes < toMin(w.end)) return w.state;
  }
  // Pause méridienne : entre deux fenêtres "open".
  const opens = tpl.windows.filter((w) => w.state === 'open');
  if (opens.length > 1 && minutes >= toMin(opens[0].end) && minutes < toMin(opens[opens.length - 1].start)) return 'break';
  return 'closed';
}

/** Une mise à jour est-elle attendue dans cet état de séance ? */
export function expectsUpdates(state: SessionState): boolean {
  return state === 'open' || state === 'always_open';
}

/** Convertit une date-heure LOCALE "YYYY-MM-DD[ HH:MM[:SS]]" d'un fuseau IANA en epoch secondes UTC (DST inclus). */
export function localToUtcSeconds(local: string, timeZone: string): number {
  const [d, t = '00:00:00'] = local.trim().split(/[ T]/);
  const [Y, M, Dd] = d.split('-').map(Number);
  const [h, mi, se = 0] = t.split(':').map(Number);
  const asUtc = Date.UTC(Y, M - 1, Dd, h, mi, se);
  // Décalage du fuseau à cet instant, itéré deux fois pour les transitions.
  let guess = asUtc;
  for (let k = 0; k < 2; k++) {
    const p = new Intl.DateTimeFormat('en-US', { timeZone, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit', hourCycle: 'h23' }).formatToParts(new Date(guess));
    const g: Record<string, number> = {};
    for (const x of p) if (x.type !== 'literal') g[x.type] = Number(x.value);
    const shown = Date.UTC(g.year, g.month - 1, g.day, g.hour % 24, g.minute, g.second);
    guess = guess + (asUtc - shown);
  }
  return Math.floor(guess / 1000);
}
