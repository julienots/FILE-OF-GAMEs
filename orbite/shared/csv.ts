/** CSV RFC 4180 minimal (séparateur virgule ou point-virgule détecté), sans dépendance. */
export function toCsv(rows: (string | number | null | undefined)[][]): string {
  const esc = (v: string | number | null | undefined) => {
    const s = v == null ? '' : String(v);
    // Neutralise les formules (injection CSV dans un tableur).
    const safe = /^[=+\-@\t\r]/.test(s) && !/^-?\d/.test(s) ? `'${s}` : s;
    return /[",;\n\r]/.test(safe) ? `"${safe.replace(/"/g, '""')}"` : safe;
  };
  return rows.map((r) => r.map(esc).join(',')).join('\r\n') + '\r\n';
}

export function parseCsv(text: string): string[][] {
  const src = text.replace(/^﻿/, '');
  const firstLine = src.split(/\r?\n/)[0] ?? '';
  const sep = (firstLine.match(/;/g)?.length ?? 0) > (firstLine.match(/,/g)?.length ?? 0) ? ';' : ',';
  const rows: string[][] = [];
  let row: string[] = [];
  let cell = '';
  let q = false;
  for (let i = 0; i < src.length; i++) {
    const ch = src[i];
    if (q) {
      if (ch === '"') {
        if (src[i + 1] === '"') {
          cell += '"';
          i++;
        } else q = false;
      } else cell += ch;
    } else if (ch === '"') q = true;
    else if (ch === sep) {
      row.push(cell);
      cell = '';
    } else if (ch === '\n' || ch === '\r') {
      if (ch === '\r' && src[i + 1] === '\n') i++;
      row.push(cell);
      if (row.some((c) => c !== '')) rows.push(row);
      row = [];
      cell = '';
    } else cell += ch;
  }
  row.push(cell);
  if (row.some((c) => c !== '')) rows.push(row);
  return rows;
}

export const JOURNAL_COLUMNS = ['date_execution_utc', 'instrument', 'sens', 'quantite', 'prix', 'devise', 'frais', 'motif_entree', 'scenario', 'resultat', 'tags', 'source'] as const;

export interface JournalImportRow {
  line: number;
  executedAt: string | null;
  instrument: string;
  side: 'buy' | 'sell' | null;
  qty: string;
  price: string;
  currency: string;
  fee: string;
  entryReason: string;
  scenario: string;
  outcome: string;
  tags: string[];
  errors: string[];
}

const SIDE: Record<string, 'buy' | 'sell'> = { buy: 'buy', achat: 'buy', sell: 'sell', vente: 'sell', b: 'buy', s: 'sell' };
const num = (s: string) => s.trim().replace(/\s/g, '').replace(',', '.');

export function validateJournalCsv(text: string): { header: string[]; rows: JournalImportRow[] } {
  const all = parseCsv(text);
  if (!all.length) return { header: [], rows: [] };
  const header = all[0].map((h) => h.trim().toLowerCase());
  const idx = (n: string) => header.indexOf(n);
  const missing = ['date_execution_utc', 'instrument', 'sens', 'quantite', 'prix', 'devise'].filter((c) => idx(c) < 0);
  if (missing.length) return { header, rows: [{ line: 1, executedAt: null, instrument: '', side: null, qty: '', price: '', currency: '', fee: '0', entryReason: '', scenario: '', outcome: '', tags: [], errors: [`Colonnes manquantes : ${missing.join(', ')}`] }] };
  return {
    header,
    rows: all.slice(1).map((r, k) => {
      const g = (n: string) => (idx(n) >= 0 ? (r[idx(n)] ?? '').trim() : '');
      const errors: string[] = [];
      const t = Date.parse(g('date_execution_utc'));
      if (isNaN(t)) errors.push('date invalide (ISO 8601 attendu)');
      const side = SIDE[g('sens').toLowerCase()] ?? null;
      if (!side) errors.push('sens invalide (achat/vente)');
      const qty = num(g('quantite'));
      const price = num(g('prix'));
      const fee = num(g('frais') || '0');
      if (!/^\d+(\.\d+)?$/.test(qty) || Number(qty) <= 0) errors.push('quantité invalide');
      if (!/^\d+(\.\d+)?$/.test(price) || Number(price) <= 0) errors.push('prix invalide');
      if (!/^\d+(\.\d+)?$/.test(fee)) errors.push('frais invalides');
      const cur = g('devise').toUpperCase();
      if (!/^[A-Z]{3,5}$/.test(cur)) errors.push('devise invalide');
      if (!g('instrument')) errors.push('instrument manquant');
      return {
        line: k + 2,
        executedAt: isNaN(t) ? null : new Date(t).toISOString(),
        instrument: g('instrument').slice(0, 120),
        side,
        qty,
        price,
        currency: cur,
        fee,
        entryReason: g('motif_entree').slice(0, 1000),
        scenario: g('scenario').slice(0, 1000),
        outcome: g('resultat').slice(0, 1000),
        tags: g('tags').split(/[|#]/).map((x) => x.trim()).filter(Boolean).slice(0, 20),
        errors,
      };
    }),
  };
}
