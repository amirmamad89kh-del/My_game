import { chromium } from 'playwright';

const browser = await chromium.launch({ headless: true });
const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
const errors = [];
page.on('pageerror', error => errors.push(error.message));
page.on('console', message => {
  if (message.type() === 'error' && !/favicon\.ico/i.test(message.text())) errors.push(message.text());
});

try {
  const baseURL = process.env.BASE_URL || 'http://127.0.0.1:4173/';
  await page.goto(baseURL, { waitUntil: 'load', timeout: 20000 });
  await page.locator('#menu').waitFor({ state: 'visible', timeout: 5000 });
  if (!(await page.locator('#enter').isVisible())) throw new Error('Enter button is not visible');

  await page.locator('#garageBtn').click();
  await page.locator('#garage').waitFor({ state: 'visible', timeout: 3000 });
  await page.locator('#car206').click();
  await page.locator('#back').click();
  await page.locator('#menu').waitFor({ state: 'visible', timeout: 3000 });

  await page.locator('#enter').click();
  await page.locator('#hud').waitFor({ state: 'visible', timeout: 3000 });
  if (await page.locator('#menu').isVisible()) throw new Error('Main menu did not close after entering');
  const canvasState = await page.locator('#view').evaluate(canvas => ({
    width: canvas.width,
    height: canvas.height,
    context: !!canvas.getContext('2d')
  }));
  if (!canvasState.context || canvasState.width < 1 || canvasState.height < 1) {
    throw new Error('Canvas did not initialize correctly');
  }

  const gas = page.locator('[data-control="gas"]');
  await gas.dispatchEvent('pointerdown', { pointerId: 1, pointerType: 'touch', isPrimary: true, button: 0 });
  await page.waitForTimeout(900);
  await gas.dispatchEvent('pointerup', { pointerId: 1, pointerType: 'touch', isPrimary: true, button: 0 });
  const speed = await page.locator('#speed').innerText();
  if (!/[1-9۰-۹]/.test(speed)) throw new Error('Gas control did not increase speed');

  await page.locator('#menuBtn').click();
  await page.locator('#menu').waitFor({ state: 'visible', timeout: 3000 });
  if (errors.length) throw new Error('Browser errors: ' + errors.join(' | '));
  console.log('PASS: load, garage, car selection, enter, canvas, gas, return-to-menu, and browser error checks.');
} finally {
  await browser.close();
}
