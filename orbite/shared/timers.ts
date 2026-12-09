/** setTimeout qui n'empêche pas l'arrêt du processus Node (unref) et fonctionne aussi dans le navigateur. */
export function later(fn: () => void, ms: number) {
  const t = setTimeout(fn, ms) as unknown as { unref?: () => void };
  t.unref?.();
  return t;
}
