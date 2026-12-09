// API « ws » (Node) au-dessus du WebSocket natif du navigateur, pour le connecteur Coinbase.
export default class NodeLikeWebSocket extends WebSocket {
  static readonly OPEN = 1;
  on(ev: 'open' | 'message' | 'error' | 'close', cb: (x?: any) => void) {
    if (ev === 'message') this.addEventListener('message', (e) => cb({ toString: () => String((e as MessageEvent).data) }));
    else if (ev === 'error') this.addEventListener('error', () => cb(new Error('erreur réseau')));
    else this.addEventListener(ev, () => cb());
    return this;
  }
  terminate() {
    this.close();
  }
}
