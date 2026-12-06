import { chromium } from 'playwright-core';
const [url] = process.argv.slice(2);
const browser = await chromium.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true, args:['--no-sandbox'] });
const page = await browser.newPage({ viewport: { width: 1440, height: 1200 } });
const errs=[]; page.on('pageerror', e=>errs.push(String(e)));
await page.goto(url, { waitUntil:'networkidle', timeout:60000 });
await page.waitForTimeout(1300);
const results = {};
for (const id of ['grid','scan','watch','calc']) {
  const phone = page.locator(`[data-phone="${id}"]`).first();
  if (!(await phone.count())) { results[id] = 'missing'; continue; }
  const menu = phone.locator('button[aria-label*="菜单"], button[aria-label*="目录"], button:has-text("目录")').first();
  try {
    await menu.click({ timeout: 3000 });
    await page.waitForTimeout(500);
    const drawerText = await phone.locator('text=本地数据').count() + await page.locator('text=本地数据').count();
    results[id] = { menuClicked: true, drawerText };
    // close via Escape or click mask/close
    const close = phone.locator('button[aria-label*="关闭"]').first();
    if (await close.count()) await close.click();
    else await page.keyboard.press('Escape');
    await page.waitForTimeout(300);
  } catch (e) {
    results[id] = { menuClicked: false, error: String(e).split('\n')[0] };
  }
}
console.log(JSON.stringify({results, errs}, null, 2));
await browser.close();
