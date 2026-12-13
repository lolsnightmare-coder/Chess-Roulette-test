const { chromium } = require('playwright');

(async () => {
  const browser = await chromium.launch({
    args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--autoplay-policy=no-user-gesture-required'],
  });
  const context = await browser.newContext({ viewport: { width: 1200, height: 900 } });
  const page = await context.newPage();
  page.on('console', (m) => console.log('CONSOLE', m.type(), m.text()));
  page.on('pageerror', (e) => console.log('PAGEERROR', e.message));
  page.on('requestfailed', (r) => console.log('REQFAIL', r.url(), r.failure() && r.failure().errorText));
  await page.goto('http://localhost:3000/', { waitUntil: 'load' });
  await page.waitForTimeout(15000);
  const info = await page.evaluate(() => {
    const c = document.querySelector('canvas');
    return { w: c && c.width, h: c && c.height, css: c && c.className, love: typeof love };
  });
  console.log('INFO', JSON.stringify(info));
  await page.screenshot({ path: '/tmp/pw/load.png' });
  await browser.close();
})();
