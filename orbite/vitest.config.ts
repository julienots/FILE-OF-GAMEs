import { defineConfig } from 'vitest/config';
export default defineConfig({
  test: {
    include: ['tests/**/*.test.ts'],
    exclude: process.env.LIVE ? [] : ['tests/live/**'],
    testTimeout: 30000,
    hookTimeout: 30000,
    fileParallelism: false,
  },
});
