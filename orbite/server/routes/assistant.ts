import type { FastifyInstance, preHandlerHookHandler } from 'fastify';
import { z } from 'zod';
import Anthropic from '@anthropic-ai/sdk';
import type { Ctx } from '../app';
import { journalStats } from './journal';
import { COVERAGE } from '../coverage';
import { audit } from '../auth';

/**
 * Assistant IA en LECTURE SEULE. Il reçoit uniquement : la matrice de couverture, l'état des
 * fournisseurs, les statistiques du journal de l'utilisateur et (optionnellement) les titres
 * d'actualités sourcés. Aucun outil ne lui est fourni : il ne peut ni passer, ni modifier, ni annuler
 * un ordre. Sans ANTHROPIC_API_KEY, une analyse déterministe du journal est renvoyée.
 */
const SYSTEM = `Tu es l'assistant d'ORBITE, un terminal de marchés en mode SIMULATION.
Règles impératives :
- Réponds en français, de façon concise.
- Tu n'as AUCUN moyen de passer, modifier ou annuler un ordre ; si on te le demande, dis-le.
- Appuie-toi uniquement sur le CONTEXTE fourni. Si le contexte ne permet pas de répondre, écris « Données insuffisantes » et précise ce qui manque.
- Sépare clairement « Faits (d'après le contexte) » et « Hypothèses / interprétations ».
- Cite la source (fournisseur, flux d'actualité, journal) pour chaque fait.
- Ne donne aucune recommandation d'investissement personnalisée et aucune promesse de rendement.`;

export async function assistantRoutes(r: FastifyInstance, ctx: Ctx, auth: preHandlerHookHandler) {
  r.addHook('preHandler', auth);

  r.get('/status', async () => ({ configured: !!ctx.cfg.anthropic.apiKey, model: ctx.cfg.anthropic.apiKey ? ctx.cfg.anthropic.model : null, canTrade: false }));

  r.post('/ask', { config: { rateLimit: { max: 10, timeWindow: '1 minute' } } }, async (req) => {
    const b = z.object({ question: z.string().trim().min(3).max(2000), includeNews: z.boolean().default(false) }).parse(req.body);
    const rows = (await ctx.db.query('SELECT j.*, a.kind FROM journal_entries j LEFT JOIN sim_accounts a ON a.id = j.account_id WHERE j.user_id = $1 ORDER BY executed_at', [req.user!.id])).rows;
    const stats = journalStats(rows);
    const context = {
      providers: ctx.hub.providerInfos().map((p) => ({ id: p.id, name: p.name, connected: p.connected, error: p.error, notes: p.notes })),
      coverage: COVERAGE.map((c) => ({ categorie: c.category, place: c.venue, fournisseur: c.provider, verification: c.verified, donnees: c.dataType, latence: c.latency })),
      journal: { ...stats, recent: rows.slice(-30).map((e) => ({ date: e.executed_at, instrument: e.instrument_label, sens: e.side, qte: e.qty, prix: e.price, devise: e.currency, motif: e.entry_reason, scenario: e.scenario, resultat: e.outcome, tags: e.tags, source: e.source })) },
      news: b.includeNews ? ((await import('../news')).fetchNews().then((n: any) => n.items.slice(0, 15)).catch(() => [])) : undefined,
    };
    if (context.news) context.news = await context.news;
    if (!ctx.cfg.anthropic.apiKey) {
      return { configured: false, answer: localSummary(stats), note: 'Assistant IA non configuré (ANTHROPIC_API_KEY absente) : résumé déterministe du journal.' };
    }
    const client = new Anthropic({ apiKey: ctx.cfg.anthropic.apiKey, timeout: 60_000 });
    const resp = await client.beta.messages.create({
      model: ctx.cfg.anthropic.model,
      max_tokens: 4000,
      betas: ['server-side-fallback-2026-07-01'],
      fallbacks: 'default',
      output_config: { effort: 'low' },
      system: SYSTEM,
      messages: [{ role: 'user', content: `CONTEXTE (JSON) :\n${JSON.stringify(context)}\n\nQUESTION : ${b.question}` }],
    } as any);
    await audit(ctx.db, req.user!.id, 'assistant_ask', { chars: b.question.length }, req.ip);
    if (resp.stop_reason === 'refusal') return { configured: true, answer: 'La demande a été refusée par le modèle.', model: resp.model };
    const text = resp.content.filter((x: any) => x.type === 'text').map((x: any) => x.text).join('\n');
    return { configured: true, answer: text, model: resp.model };
  });
}

export function localSummary(s: ReturnType<typeof journalStats>): string {
  if (s.entries < 3) return `Données insuffisantes : ${s.entries} entrée(s) au journal. Au moins 3 exécutions sont nécessaires pour un résumé.`;
  const lines = [`Faits (journal ORBITE) : ${s.entries} exécution(s), dont ${s.annotated} annotée(s).`];
  for (const i of s.instruments) lines.push(`- ${i.instrument} : ${i.closedTrades} vente(s) clôturant une position, P&L réalisé ${i.realizedPnl} ${i.currency}, position ouverte ${i.openQty}.`);
  if (Object.keys(s.tags).length) lines.push(`Tags : ${Object.entries(s.tags).map(([k, v]) => `${k} (${v})`).join(', ')}.`);
  lines.push('Hypothèses : aucune (analyse sans IA). Les montants sont dans la devise de chaque instrument, non convertis.');
  return lines.join('\n');
}
