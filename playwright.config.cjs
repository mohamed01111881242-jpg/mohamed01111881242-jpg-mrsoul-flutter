const { defineConfig } = require('@playwright/test');
module.exports = defineConfig({
  testDir: './tests/playwright',
  fullyParallel: true,
  reporter: [['list']],
  timeout: 30000,
  expect: { timeout: 5000 },
  use: { baseURL: 'http://127.0.0.1:4173', browserName: 'chromium', headless: true },
  webServer: {
    command: 'python3 -m http.server 4173 --bind 127.0.0.1',
    url: 'http://127.0.0.1:4173/prototype/index.html',
    reuseExistingServer: false,
    timeout: 15000,
  },
});
