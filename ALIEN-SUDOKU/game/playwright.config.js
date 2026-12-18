import { defineConfig, devices } from '@playwright/test';

// PW_PORT lets several checkouts run their browser tests at the same time.
const port = Number(process.env.PW_PORT) || 4174;

export default defineConfig({
  testDir: 'tests/e2e',
  timeout: 60_000,
  retries: 0,
  reporter: [['list']],
  use: {
    baseURL: `http://localhost:${port}/`,
    trace: 'off',
    // Set PW_CHROMIUM to use a preinstalled Chromium instead of `npx playwright install`.
    // Strict autoplay, as on phones: sound may only start during a real tap or click.
    launchOptions: { args: ['--autoplay-policy=user-gesture-required'], ...(process.env.PW_CHROMIUM ? { executablePath: process.env.PW_CHROMIUM } : {}) },
  },
  webServer: {
    command: `npx vite build && npx vite preview --port ${port} --strictPort`,
    url: `http://localhost:${port}/`,
    reuseExistingServer: false,
    timeout: 120_000,
    // Tests never talk to Sentry: the test build leaves the DSN out even when .env.local has it
    // (an existing VITE_ variable wins over .env files). tools/sentry-check.mjs checks Sentry.
    env: { VITE_SENTRY_DSN: '' },
  },
  projects: [
    { name: 'phone', use: { ...devices['Pixel 7'] } },
    { name: 'desktop', use: { viewport: { width: 1280, height: 800 } } },
  ],
});
