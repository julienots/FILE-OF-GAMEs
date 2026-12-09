import { fetchJson } from './providers/types';

/**
 * Actualités : flux RSS officiels sans clé, vérifiés le 2026-12-09 (HTTP 200).
 * Chaque élément conserve sa source, sa date de publication et son lien d'origine.
 */
export const NEWS_SOURCES = [
  { id: 'ecb', name: 'Banque centrale européenne — communiqués', url: 'https://www.ecb.europa.eu/rss/press.html' },
  { id: 'fed', name: 'Réserve fédérale américaine — communiqués', url: 'https://www.federalreserve.gov/feeds/press_all.xml' },
];

export interface NewsItem { source: string; sourceName: string; title: string; link: string; publishedAt: string | null }

let cache: { at: number; data: any } | null = null;

const decode = (s: string) =>
  s.replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, '$1').replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/<[^>]+>/g, '').trim();
const tag = (block: string, name: string) => {
  const m = block.match(new RegExp(`<${name}[^>]*>([\\s\\S]*?)</${name}>`));
  return m ? decode(m[1]) : null;
};

export function parseRss(xml: string, source: { id: string; name: string }): NewsItem[] {
  const items = xml.match(/<item[\s>][\s\S]*?<\/item>/g) ?? [];
  return items.slice(0, 20).map((b) => {
    const d = tag(b, 'pubDate') ?? tag(b, 'dc:date');
    const t = d ? Date.parse(d) : NaN;
    return { source: source.id, sourceName: source.name, title: tag(b, 'title') ?? '(sans titre)', link: tag(b, 'link') ?? '', publishedAt: isNaN(t) ? null : new Date(t).toISOString() };
  });
}

export async function fetchNews() {
  if (cache && Date.now() - cache.at < 10 * 60_000) return cache.data;
  const errors: { source: string; error: string }[] = [];
  const all: NewsItem[] = [];
  await Promise.all(
    NEWS_SOURCES.map(async (s) => {
      try {
        const ctl = new AbortController();
        const timer = setTimeout(() => ctl.abort(), 10_000);
        const r = await fetch(s.url, { signal: ctl.signal, headers: { 'User-Agent': 'orbite/0.1' } }).finally(() => clearTimeout(timer));
        if (!r.ok) throw new Error(`HTTP ${r.status}`);
        all.push(...parseRss(await r.text(), s));
      } catch (e) {
        errors.push({ source: s.name, error: (e as Error).message });
      }
    }),
  );
  all.sort((a, b) => (b.publishedAt ?? '').localeCompare(a.publishedAt ?? ''));
  const data = { fetchedAt: new Date().toISOString(), sources: NEWS_SOURCES, items: all.slice(0, 40), errors };
  if (!errors.length) cache = { at: Date.now(), data };
  return data;
}
void fetchJson;
