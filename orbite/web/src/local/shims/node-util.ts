export const promisify = (fn: (...a: any[]) => void) => (...args: any[]) => new Promise((res, rej) => fn(...args, (e: unknown, v: unknown) => (e ? rej(e) : res(v))));
export default { promisify };
