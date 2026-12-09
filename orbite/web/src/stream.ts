import { serverUrl, token } from './api';

export type StreamState = 'connecting' | 'open' | 'reconnecting' | 'offline' | 'paused';
export interface StreamHandlers {
  onEvent: (type: string, data: any, seq: number) => void;
  onState: (s: StreamState, info?: string) => void;
}

/**
 * Client SSE basé sur fetch (permet l'en-tête Authorization). Reprise avec `after=<dernier seq>`,
 * backoff exponentiel, pause quand l'écran est masqué (économie batterie / données) et reprise
 * automatique au retour. `throttle` : coalescence côté serveur (plus élevé sur mobile).
 */
export class MarketStream {
  private ctl: AbortController | null = null;
  private lastSeq: number | null = null;
  private ids: string[] = [];
  private backoff = 1000;
  private timer: number | null = null;
  private stopped = false;
  private hidden = false;

  constructor(private h: StreamHandlers, private throttle: number) {
    document.addEventListener('visibilitychange', this.onVis);
    window.addEventListener('online', this.onOnline);
  }

  private onVis = () => {
    this.hidden = document.visibilityState === 'hidden';
    if (this.hidden) {
      this.ctl?.abort();
      this.h.onState('paused', 'Écran masqué : flux suspendu');
    } else this.connect();
  };
  private onOnline = () => this.connect();

  setIds(ids: string[]) {
    const next = [...new Set(ids)].sort();
    if (next.join() === this.ids.join() && this.ctl) return;
    this.ids = next;
    this.lastSeq = null; // nouvel ensemble → instantané complet
    this.connect();
  }

  close() {
    this.stopped = true;
    this.ctl?.abort();
    if (this.timer) clearTimeout(this.timer);
    document.removeEventListener('visibilitychange', this.onVis);
    window.removeEventListener('online', this.onOnline);
  }

  private connect() {
    if (this.stopped || this.hidden || !token()) return;
    this.ctl?.abort();
    if (this.timer) clearTimeout(this.timer);
    const ctl = new AbortController();
    this.ctl = ctl;
    void this.run(ctl);
  }

  private async run(ctl: AbortController) {
    if (!navigator.onLine) {
      this.h.onState('offline', 'Hors ligne');
      return;
    }
    this.h.onState(this.lastSeq == null ? 'connecting' : 'reconnecting');
    const qs = new URLSearchParams({ ids: this.ids.join(','), throttle: String(this.throttle) });
    if (this.lastSeq != null) qs.set('after', String(this.lastSeq));
    try {
      const r = await fetch(`${serverUrl()}/api/stream?${qs}`, { headers: { Authorization: `Bearer ${token()}`, Accept: 'text/event-stream' }, signal: ctl.signal });
      if (!r.ok || !r.body) throw new Error(`HTTP ${r.status}`);
      this.h.onState('open');
      this.backoff = 1000;
      const reader = r.body.getReader();
      const dec = new TextDecoder();
      let buf = '';
      let watchdog = window.setTimeout(() => ctl.abort(), 40_000);
      for (;;) {
        const { value, done } = await reader.read();
        if (done) break;
        clearTimeout(watchdog);
        watchdog = window.setTimeout(() => ctl.abort(), 40_000); // heartbeat serveur toutes les 15 s
        buf += dec.decode(value, { stream: true });
        let idx;
        while ((idx = buf.indexOf('\n\n')) >= 0) {
          const block = buf.slice(0, idx);
          buf = buf.slice(idx + 2);
          let ev = 'message', data = '', id: number | null = null;
          for (const line of block.split('\n')) {
            if (line.startsWith('event: ')) ev = line.slice(7);
            else if (line.startsWith('data: ')) data += line.slice(6);
            else if (line.startsWith('id: ')) id = Number(line.slice(4));
          }
          if (!data) continue;
          if (id != null && isFinite(id)) this.lastSeq = id;
          try {
            this.h.onEvent(ev, JSON.parse(data), id ?? 0);
          } catch {
            /* message illisible ignoré */
          }
        }
      }
      clearTimeout(watchdog);
      throw new Error('Flux terminé par le serveur');
    } catch (e) {
      if (ctl.signal.aborted && (this.hidden || this.stopped || this.ctl !== ctl)) return;
      const delay = this.backoff;
      this.backoff = Math.min(this.backoff * 2, 30_000);
      this.h.onState(navigator.onLine ? 'reconnecting' : 'offline', `${(e as Error).message} — nouvelle tentative dans ${Math.round(delay / 1000)} s`);
      this.timer = window.setTimeout(() => this.connect(), delay);
    }
  }
}
