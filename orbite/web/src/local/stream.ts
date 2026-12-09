import type { StreamHandlers } from '../stream';
import type { StreamEnvelope } from '../../../shared/types';
/** Même forme que les données reçues en SSE (JSON). */
const wire = <T,>(d: T): T => (d === undefined ? d : JSON.parse(JSON.stringify(d)));
const localRuntime = () => import('./runtime').then((m) => m.localRuntime());

/**
 * Équivalent embarqué du flux SSE : abonnement direct au hub de marché de l'application.
 * Même contrat que MarketStream : instantané à la connexion, événements filtrés, coalescence,
 * resynchronisation complète au retour au premier plan (le système a pu suspendre l'application).
 */
export class LocalStream {
  private ids: string[] = [];
  private idSet = new Set<string>();
  private consumer = `local:${crypto.randomUUID()}`;
  private pending = new Map<string, StreamEnvelope>();
  private timer: number | null = null;
  private off: (() => void) | null = null;
  private closed = false;

  constructor(private h: StreamHandlers, private throttle: number) {
    h.onState('connecting', 'Démarrage du moteur embarqué');
    document.addEventListener('visibilitychange', this.onVis);
    void this.start();
  }

  private onVis = () => {
    if (document.visibilityState === 'visible') void this.snapshot('Retour au premier plan : instantané complet');
  };

  private async start() {
    try {
      const rt = await localRuntime();
      if (this.closed) return;
      const onEvent = (e: StreamEnvelope & { instrumentId?: string }) => {
        if (!this.relevant(e, rt.userId)) return;
        if (this.throttle > 0 && (e.type === 'quote' || e.type === 'candle') && e.instrumentId) {
          this.pending.set(`${e.type}:${e.instrumentId}`, e);
          if (!this.timer)
            this.timer = window.setTimeout(() => {
              this.timer = null;
              for (const p of this.pending.values()) this.h.onEvent(p.type, wire(p.data), p.seq);
              this.pending.clear();
            }, this.throttle);
        } else this.h.onEvent(e.type, wire(e.data), e.seq);
      };
      rt.hub.on('event', onEvent);
      this.off = () => rt.hub.off('event', onEvent);
      rt.hub.acquire(this.consumer, this.ids);
      this.h.onState('open');
      await this.snapshot('Connexion');
    } catch (e) {
      console.error('[orbite] moteur embarqué', e);
      this.h.onState('offline', `Moteur embarqué indisponible : ${(e as Error).message}`);
    }
  }

  private relevant(e: StreamEnvelope & { instrumentId?: string }, userId: string) {
    if (e.type === 'alert' || e.type === 'order') return (e.data as any)?.userId === userId;
    if (e.type === 'provider') return true;
    if (e.type === 'resync') return ((e.data as any).instrumentIds as string[]).some((i) => this.idSet.has(i));
    return e.instrumentId ? this.idSet.has(e.instrumentId) : false;
  }

  private async snapshot(reason: string) {
    const rt = await localRuntime();
    this.h.onEvent('snapshot', wire({ quotes: this.ids.map((id) => rt.hub.view(id)), providers: rt.hub.providerInfos(), reason }), rt.hub.currentSeq());
  }

  setIds(ids: string[]) {
    const next = [...new Set(ids)].sort();
    if (next.join() === this.ids.join()) return;
    this.ids = next;
    this.idSet = new Set(next);
    void localRuntime().then((rt) => {
      if (this.closed) return;
      rt.hub.release(this.consumer);
      rt.hub.acquire(this.consumer, this.ids.filter((id) => rt.ctx.catalog.get(id)));
      void this.snapshot('Connexion');
    });
  }

  close() {
    this.closed = true;
    document.removeEventListener('visibilitychange', this.onVis);
    if (this.timer) clearTimeout(this.timer);
    this.off?.();
    void localRuntime().then((rt) => rt.hub.release(this.consumer));
  }
}
