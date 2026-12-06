import { chromium } from 'playwright-core';
import fs from 'node:fs';
import path from 'node:path';
const [url, outDir, prefix = 'dir'] = process.argv.slice(2);
if (!url || !outDir) { console.error('usage: node crop-phones.mjs <file-url> <out-dir> [prefix]'); process.exit(1); }
fs.mkdirSync(outDir, { recursive: true });
const browser = await chromium.launch({
  executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  headless: true,
  args: ['--no-sandbox', '--disable-gpu'],
});
const page = await browser.newPage({ viewport: { width: 1440, height: 2000 }, deviceScaleFactor: 1 });
const errors = [];
page.on('pageerror', e => errors.push(String(e)));
page.on('console', m => { if (m.type() === 'error') errors.push('console: ' + m.text()); });
await page.goto(url, { waitUntil: 'networkidle', timeout: 60000 });
await page.waitForTimeout(1500);
const phones = await page.locator('[data-phone]').all();
console.log('phones:', phones.length);
for (const [i, loc] of phones.entries()) {
  const name = (await loc.getAttribute('data-phone')) || String(i + 1);
  const box = await loc.boundingBox();
  if (!box) { console.log('no box for', name); continue; }
  const file = path.join(outDir, `${prefix}-${name}.png`);
  await loc.screenshot({ path: file });
  console.log(name, Math.round(box.width) + 'x' + Math.round(box.height), '→', file);
}
console.log('errors:', JSON.stringify(errors));
await browser.close();
