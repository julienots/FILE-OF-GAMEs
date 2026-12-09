/** Correspondance place (MIC / code fournisseur) → libellé, fuseau et modèle d'horaires. */
export interface VenueInfo { mic: string; name: string; timezone: string; session: string }

const V: VenueInfo[] = [
  { mic: 'XNGS', name: 'Nasdaq', timezone: 'America/New_York', session: 'US_EQUITY' },
  { mic: 'XNAS', name: 'Nasdaq', timezone: 'America/New_York', session: 'US_EQUITY' },
  { mic: 'XNCM', name: 'Nasdaq', timezone: 'America/New_York', session: 'US_EQUITY' },
  { mic: 'XNMS', name: 'Nasdaq', timezone: 'America/New_York', session: 'US_EQUITY' },
  { mic: 'XNYS', name: 'NYSE', timezone: 'America/New_York', session: 'US_EQUITY' },
  { mic: 'ARCX', name: 'NYSE Arca', timezone: 'America/New_York', session: 'US_EQUITY' },
  { mic: 'BATS', name: 'Cboe BZX', timezone: 'America/New_York', session: 'US_EQUITY' },
  { mic: 'XPAR', name: 'Euronext Paris', timezone: 'Europe/Paris', session: 'EURONEXT' },
  { mic: 'XAMS', name: 'Euronext Amsterdam', timezone: 'Europe/Amsterdam', session: 'EURONEXT' },
  { mic: 'XBRU', name: 'Euronext Bruxelles', timezone: 'Europe/Brussels', session: 'EURONEXT' },
  { mic: 'XETR', name: 'Xetra', timezone: 'Europe/Berlin', session: 'XETRA' },
  { mic: 'XLON', name: 'London Stock Exchange', timezone: 'Europe/London', session: 'LSE' },
  { mic: 'XJPX', name: 'Bourse de Tokyo', timezone: 'Asia/Tokyo', session: 'TSE' },
  { mic: 'XTKS', name: 'Bourse de Tokyo', timezone: 'Asia/Tokyo', session: 'TSE' },
  { mic: 'XHKG', name: 'Hong Kong Exchanges', timezone: 'Asia/Hong_Kong', session: 'HKEX' },
];
const BY_MIC = new Map(V.map((v) => [v.mic, v]));

export function venueFor(mic: string | undefined, fallbackTz?: string, fallbackName?: string): VenueInfo {
  const v = mic ? BY_MIC.get(mic) : undefined;
  if (v) return v;
  return { mic: mic || 'UNKNOWN', name: fallbackName || mic || 'Place inconnue', timezone: fallbackTz || 'UTC', session: 'UNKNOWN' };
}
