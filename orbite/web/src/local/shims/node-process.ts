const p = ((globalThis as any).process ??= { env: {} });
export default p;
