import * as webpush from 'web-push';
import type { Db } from './db/pool';
import type { Config } from './config';

/**
 * Notifications Web Push (VAPID). Fonctionnent PWA fermée sur Android/Chrome et navigateurs
 * compatibles. Dans l'APK (WebView Capacitor), Web Push n'est pas disponible : il faudrait
 * Firebase Cloud Messaging (non configuré) → les alertes restent visibles dans l'historique et
 * en notification in-app quand l'application est ouverte.
 */
export class Notifier {
  readonly enabled: boolean;
  constructor(private db: Db, private cfg: Config) {
    this.enabled = !!(cfg.vapid.publicKey && cfg.vapid.privateKey);
    if (this.enabled) webpush.setVapidDetails(cfg.vapid.subject, cfg.vapid.publicKey!, cfg.vapid.privateKey!);
  }

  publicKey() {
    return this.cfg.vapid.publicKey;
  }

  async send(userId: string, payload: { title: string; body: string; url?: string; tag?: string }): Promise<string> {
    if (!this.enabled) return 'push non configuré (VAPID absent) ; notification in-app uniquement';
    const subs = (await this.db.query('SELECT id, endpoint, keys FROM push_subscriptions WHERE user_id = $1', [userId])).rows;
    if (!subs.length) return 'aucun appareil abonné aux notifications push';
    let ok = 0;
    for (const s of subs) {
      try {
        await webpush.sendNotification({ endpoint: s.endpoint, keys: s.keys }, JSON.stringify(payload), { TTL: 3600, urgency: 'high' });
        ok++;
      } catch (e: any) {
        if (e.statusCode === 404 || e.statusCode === 410) await this.db.query('DELETE FROM push_subscriptions WHERE id = $1', [s.id]);
      }
    }
    return `push envoyé à ${ok}/${subs.length} appareil(s)`;
  }
}
