import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    include: ['test/**/*.test.ts'],
    // Each file boots its own Miniflare instance with a real SQLite D1. Running files
    // in parallel multiplies that cost on the 1-core build machine and makes the
    // millisecond-sensitive device-ordering tests flaky, so keep it serial.
    fileParallelism: false,
    testTimeout: 30_000,
    hookTimeout: 30_000,
  },
});
