import { chromium } from 'playwright-core';
const [url, dir] = process.argv.slice(2);
const browser = await chromium.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true, args:['--no-sandbox'] });
const page = await browser.newPage({ viewport: { width: 1440, height: 1200 } });
const errs=[]; page.on('pageerror', e=>errs.push(String(e)));
await page.goto(url, { waitUntil:'networkidle', timeout:60000 });
await page.waitForTimeout(1300);
const log=[];
const phone = (id) => page.locator(`[data-phone="${id}"]`).first();
const visibleText = async (id, txt) => (await phone(id).locator(`text=${txt}`).count()) + (await page.locator(`text=${txt}`).count());

// grid: records
try {
  const p = phone('grid');
  const rec = p.locator('button:has-text("记录与快照")').first();
  await rec.click({timeout:3000});
  await page.waitForTimeout(500);
  log.push({step:'grid records', sheet: await page.locator('text=成交').count() + await page.locator('text=快照').count(), visible: await page.locator('text=最近三条').count()});
  await page.keyboard.press('Escape');
  await page.waitForTimeout(300);
} catch(e){ log.push({step:'grid records', error:String(e).split('\n')[0]}); }

// scan: row -> detail -> add
try {
  const p = phone('scan');
  const row = p.locator('button').filter({hasText:'常山北明'}).first();
  await row.click({timeout:3000});
  await page.waitForTimeout(500);
  const add = page.locator('button:has-text("加入观察")').last();
  const addCount = await add.count();
  log.push({step:'scan detail', detail: await page.locator('text=量比').count(), addCount});
  if (addCount) { await add.click(); await page.waitForTimeout(400); log.push({step:'scan add', added: await page.locator('text=已在观察').count()}); }
  await page.keyboard.press('Escape');
  await page.waitForTimeout(300);
} catch(e){ log.push({step:'scan detail', error:String(e).split('\n')[0]}); }

// watch: refresh
try {
  const p = phone('watch');
  await p.locator('button:has-text("刷新信号")').first().click({timeout:3000});
  await page.waitForTimeout(1800);
  log.push({step:'watch refresh', nav: await p.locator('text=刷新').count(), time: await p.locator('text=09:47').count()});
} catch(e){ log.push({step:'watch refresh', error:String(e).split('\n')[0]}); }

// calc: change input
try {
  const p = phone('calc');
  const inputs = p.locator('input');
  const n = await inputs.count();
  log.push({step:'calc inputs', n});
  if (n >= 2) {
    await inputs.nth(3).fill('2000');
    await page.waitForTimeout(600);
    log.push({step:'calc change', text: await p.locator('text=3,200').count(), text2: await p.locator('text=4,200').count()});
  }
} catch(e){ log.push({step:'calc', error:String(e).split('\n')[0]}); }

console.log(JSON.stringify({dir, log, errs}, null, 2));
await browser.close();
