import { Capacitor, CapacitorHttp } from '@capacitor/core';

/**
 * Dans l'APK, les appels vers les fournisseurs (Coinbase REST, Twelve Data, flux RSS) passent par la
 * pile HTTP native d'Android : pas de restriction CORS, comme sur un serveur. Les ressources locales
 * de l'application (wasm de la base, etc.) restent servies par le fetch de la WebView.
 */
export function installNativeFetch() {
  if (!Capacitor.isNativePlatform()) return;
  const original = globalThis.fetch.bind(globalThis);
  globalThis.fetch = async (input: RequestInfo | URL, init?: RequestInit) => {
    const url = typeof input === 'string' ? input : input instanceof URL ? input.href : input.url;
    if (!/^https?:\/\//.test(url) || url.startsWith(location.origin)) return original(input, init);
    const headers: Record<string, string> = {};
    new Headers(init?.headers).forEach((v, k) => (headers[k] = v));
    const r = await CapacitorHttp.request({
      url,
      method: init?.method ?? 'GET',
      headers,
      data: typeof init?.body === 'string' ? init.body : undefined,
      responseType: 'text',
      connectTimeout: 10_000,
      readTimeout: 15_000,
    });
    const text = typeof r.data === 'string' ? r.data : JSON.stringify(r.data);
    return new Response(text, { status: r.status, headers: r.headers });
  };
}
