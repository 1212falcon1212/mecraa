import { defineConfig } from 'vitest/config';

export default defineConfig({
  resolve: { tsconfigPaths: true },
  test: {
    globals: true,
    root: './',
    include: ['**/*.e2e-spec.ts'],
    // The suites run side by side against one database; a test that
    // hashes several passwords needs more than the default 5 seconds then.
    testTimeout: 15_000,
  },
});
