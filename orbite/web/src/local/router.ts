import { ZodError } from 'zod';

/**
 * Sous-ensemble de l'API Fastify utilisé par server/routes/*.ts, pour exécuter EXACTEMENT les mêmes
 * routes dans l'application, sans serveur HTTP : get/post/put/patch/delete, préfixes, paramètres
 * « :id », hooks preHandler, reply.code().send(), reply.header(), gestion d'erreurs identique.
 */
type Handler = (req: any, reply: any) => any;
interface Route { method: string; parts: string[]; handler: Handler; hooks: Handler[] }

export interface LocalResponse { status: number; body: unknown; headers: Record<string, string> }

export class LocalRouter {
  private routes: Route[] = [];

  /** Équivalent de app.register(fn, { prefix }). */
  async register(prefix: string, fn: (r: any) => unknown | Promise<unknown>) {
    const hooks: Handler[] = [];
    const add = (method: string) => (path: string, a: any, b?: any) => {
      const handler: Handler = typeof a === 'function' ? a : b;
      const full = (prefix + (path === '/' ? '' : path)).replace(/\/+$/, '') || '/';
      this.routes.push({ method, parts: full.split('/').filter(Boolean), handler, hooks });
    };
    const r = {
      get: add('GET'), post: add('POST'), put: add('PUT'), patch: add('PATCH'), delete: add('DELETE'),
      addHook: (name: string, h: Handler) => {
        if (name === 'preHandler') hooks.push(h);
      },
    };
    await fn(r);
  }

  private match(method: string, path: string) {
    const parts = path.split('/').filter(Boolean);
    for (const r of this.routes) {
      if (r.method !== method || r.parts.length !== parts.length) continue;
      const params: Record<string, string> = {};
      let ok = true;
      for (let i = 0; i < parts.length; i++) {
        const p = r.parts[i];
        if (p.startsWith(':')) params[p.slice(1)] = decodeURIComponent(parts[i]);
        else if (p !== parts[i]) {
          ok = false;
          break;
        }
      }
      if (ok) return { route: r, params };
    }
    return null;
  }

  async handle(method: string, url: string, body?: unknown): Promise<LocalResponse> {
    const u = new URL(url, 'http://orbite.local');
    const m = this.match(method.toUpperCase(), u.pathname);
    if (!m) return { status: 404, body: { error: 'Route inconnue' }, headers: {} };
    const out: LocalResponse = { status: 200, body: undefined, headers: {} };
    let sent = false;
    const reply: any = {
      code(n: number) {
        out.status = n;
        return reply;
      },
      status(n: number) {
        out.status = n;
        return reply;
      },
      header(k: string, v: string) {
        out.headers[k.toLowerCase()] = v;
        return reply;
      },
      type(v: string) {
        out.headers['content-type'] = v;
        return reply;
      },
      send(p: unknown) {
        out.body = p;
        sent = true;
        return reply;
      },
    };
    const req: any = {
      method: method.toUpperCase(),
      url: u.pathname + u.search,
      params: m.params,
      query: Object.fromEntries(u.searchParams.entries()),
      body: body === undefined ? undefined : JSON.parse(JSON.stringify(body)),
      headers: {},
      ip: '127.0.0.1',
      user: null,
    };
    try {
      for (const h of m.route.hooks) {
        await h(req, reply);
        if (sent) return out;
      }
      const v = await m.route.handler(req, reply);
      if (!sent && v !== reply) out.body = v;
      // Sérialisation identique à HTTP (dates → ISO, décimaux → texte) : l'interface reçoit
      // exactement les mêmes formes que d'un serveur distant.
      if (out.body !== undefined && typeof out.body !== 'string') out.body = JSON.parse(JSON.stringify(out.body));
      return out;
    } catch (err: any) {
      // Même traitement que setErrorHandler dans server/app.ts.
      if (err instanceof ZodError) return { status: 400, body: { error: 'Entrée invalide', details: err.issues.map((i) => `${i.path.join('.')}: ${i.message}`) }, headers: {} };
      if (err?.provider) return { status: 502, body: { error: err.message, provider: err.provider }, headers: {} };
      if (err?.statusCode && err.statusCode < 500) return { status: err.statusCode, body: { error: err.message }, headers: {} };
      console.error('[orbite local]', err);
      return { status: 500, body: { error: 'Erreur interne' }, headers: {} };
    }
  }
}
