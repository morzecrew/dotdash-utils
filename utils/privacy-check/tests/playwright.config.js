import {defineConfig, devices} from '@playwright/test';

// The page in Chromium and Firefox, in a browser set to Berlin and German:
// page.spec.js serves it as Caddy would and answers /where from fixtures.
export default defineConfig({
  testDir: '.',
  forbidOnly: !!process.env.CI,
  reporter: process.env.CI ? [['github'], ['list']] : 'list',
  use: {timezoneId: 'Europe/Berlin', locale: 'de-DE'},
  projects: [
    {name: 'chromium', use: {...devices['Desktop Chrome']}},
    {name: 'firefox', use: {...devices['Desktop Firefox']}},
  ],
});
