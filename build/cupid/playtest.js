const { chromium } = require('playwright');
const fs = require('fs');

const W = 1000, H = 800;
const SHOTS = '/tmp/shots';
const VIDEO = '/tmp/video';
fs.mkdirSync(SHOTS, { recursive: true });

(async () => {
  const browser = await chromium.launch({
    executablePath: '/usr/bin/chromium',
    headless: false,
    args: ['--no-sandbox', '--enable-unsafe-swiftshader', '--use-gl=angle',
      '--use-angle=swiftshader', '--autoplay-policy=no-user-gesture-required',
      '--window-size=1000,800', '--window-position=0,0'],
  });
  const context = await browser.newContext({
    viewport: { width: W, height: H },
    recordVideo: { dir: VIDEO, size: { width: W, height: H } },
  });
  const page = await context.newPage();
  const errors = [];
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push('console: ' + m.text());
  });
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  page.on('requestfailed', (r) => errors.push('request: ' + r.url()));

  const wait = (ms) => page.waitForTimeout(ms);
  const click = async (x, y, pause = 700) => {
    await page.mouse.move(x, y, { steps: 6 });
    await page.mouse.down();
    await page.mouse.up();
    await wait(pause);
  };
  const shot = (name) => page.screenshot({ path: `${SHOTS}/${name}.png` });

  await page.goto('http://127.0.0.1:3000/', { waitUntil: 'load' });
  await page.waitForSelector('canvas');
  await wait(9000);
  await shot('01-menu');
  await page.mouse.move(240, 280, { steps: 8 });
  await wait(600);

  // A short opening: e4, Nf3, Bc4. The bot answers each move.
  await click(240, 280, 1800);
  await shot('02-play');
  await click(365, 591, 300);
  await click(365, 441, 2200);
  await shot('03-after-e4');
  await click(515, 666, 300);
  await click(440, 516, 2200);
  await click(440, 666, 300);
  await click(290, 441, 1800);
  await page.mouse.move(800, 250, { steps: 8 });
  await wait(700);
  await shot('04-hand-hover');

  // Side screens.
  await page.keyboard.press('Escape');
  await wait(900);
  await click(153, 352, 1200);
  await shot('05-campaign');
  await click(84, 746, 900);
  await click(327, 352, 1000);
  await shot('06-puzzles');
  await click(870, 144, 2200);       // puzzle 1
  await shot('07-puzzle-open');
  await click(65, 666, 300);         // rook a1
  await click(65, 141, 1500);        // rook takes king a8
  await shot('08-puzzle-win');
  await page.keyboard.press('v');
  await wait(1200);
  await shot('09-replay');
  await page.keyboard.press('Escape');
  await wait(900);

  await click(426, 735, 1000);       // card codex
  await shot('10-codex');
  await click(660, 746, 900);        // next page
  await shot('11-codex-2');
  await click(84, 746, 900);
  await click(570, 735, 1000);       // settings
  await shot('12-settings');
  await click(770, 538, 900);        // next theme
  await shot('13-settings-theme');
  await click(84, 746, 900);
  await page.mouse.move(240, 280, { steps: 8 });
  await wait(900);
  await shot('14-menu-end');

  const video = page.video();
  await context.close();
  await browser.close();
  if (video) fs.renameSync(await video.path(), '/tmp/playtest.webm');
  console.log('VIDEO /tmp/playtest.webm');
  console.log('ERRORS', errors.length ? JSON.stringify(errors, null, 1) : 'none');
})();
