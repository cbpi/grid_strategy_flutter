import { chromium } from 'playwright-core';
const args = process.argv.slice(2);
const url = args[0];
const out = args[1] || 'out.png';
const width = parseInt(args[2] || '1440', 10);
const height = parseInt(args[3] || '2000', 10);
const browser = await chromium.launch({
  executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  headless: true,
  args: ['--no-sandbox', '--disable-gpu'],
});
const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: 1 });
const errors = [];
page.on('pageerror', e => errors.push(String(e)));
page.on('console', m => { if (m.type() === 'error') errors.push('console: ' + m.text()); });
await page.goto(url, { waitUntil: 'networkidle', timeout: 60000 });
await page.waitForTimeout(1200);
const dims = await page.evaluate(() => ({ w: document.documentElement.scrollWidth, h: document.documentElement.scrollHeight }));
console.log(JSON.stringify({ dims, errors }));
await page.screenshot({ path: out, fullPage: true });
await browser.close();
