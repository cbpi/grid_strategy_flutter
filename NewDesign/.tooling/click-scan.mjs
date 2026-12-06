import { chromium } from 'playwright-core';
const [url] = process.argv.slice(2);
const browser = await chromium.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true, args:['--no-sandbox'] });
const page = await browser.newPage({ viewport: { width: 1440, height: 1200 } });
const errs=[]; page.on('pageerror', e=>errs.push(String(e)));
await page.goto(url, { waitUntil:'networkidle', timeout:60000 }); await page.waitForTimeout(1200);
const p = page.locator('[data-phone="scan"]').first();
const row = p.locator('[data-el="scan-row"]').first();
console.log('rows', await p.locator('[data-el="scan-row"]').count());
await row.click();
await page.waitForTimeout(500);
console.log('detail', await page.locator('[data-el="scan-detail"]').count(), 'add', await page.locator('[data-el="scan-add-detail"]').count());
const add = page.locator('[data-el="scan-add-detail"]').last();
if (await add.count()) { console.log('add text', await add.innerText()); await add.click(); await page.waitForTimeout(400); console.log('after', await page.locator('[data-el="scan-add-detail"]').last().innerText()); }
console.log('errs', JSON.stringify(errs));
await browser.close();
