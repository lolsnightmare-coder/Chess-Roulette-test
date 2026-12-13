const { chromium } = require('playwright');

(async () => {
  const browser = await chromium.launch({
    executablePath: '/usr/bin/chromium',
    headless: true,
    args: ['--no-sandbox', '--enable-unsafe-swiftshader', '--use-gl=angle', '--use-angle=swiftshader'],
  });
  const page = await browser.newPage({ viewport: { width: 1000, height: 800 } });
  page.on('console', (m) => console.log('CONSOLE', m.type(), m.text()));
  page.on('pageerror', (e) => console.log('PAGEERROR', e.message));
  page.on('requestfailed', (r) => console.log('REQFAIL', r.url(), r.failure() && r.failure().errorText));
  await page.goto('http://127.0.0.1:3000/', { waitUntil: 'load' });
  for (const ms of [5000, 10000, 20000]) {
    await page.waitForTimeout(ms === 5000 ? 5000 : 5000);
    const state = await page.evaluate(() => {
      const spinner = document.querySelector('#spinner');
      const c = document.querySelector('canvas');
      return { spinner: spinner && spinner.className, cw: c && c.width, ch: c && c.height, love: typeof love };
    });
    console.log('STATE', ms, JSON.stringify(state));
    await page.screenshot({ path: `/tmp/probe-${ms}.png` });
  }
  await browser.close();
})();
