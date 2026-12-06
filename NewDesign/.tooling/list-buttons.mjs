import { chromium } from 'playwright-core';
const [url] = process.argv.slice(2);
const browser = await chromium.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true, args:['--no-sandbox'] });
const page = await browser.newPage({ viewport: { width: 1440, height: 1200 } });
await page.goto(url, { waitUntil:'networkidle', timeout:60000 });
await page.waitForTimeout(1200);
for (const id of ['grid','scan','watch','calc']) {
  const p = page.locator(`[data-phone="${id}"]`).first();
  const btns = await p.locator('button').evaluateAll(els => els.map(e => ({t:(e.innerText||'').trim().replace(/\s+/g,' ').slice(0,34), a:e.getAttribute('aria-label'), v:!!(e.offsetWidth||e.offsetHeight)}))).catch(()=>[]);
  console.log(id, JSON.stringify(btns.filter(x=>x.v)));
}
await browser.close();
