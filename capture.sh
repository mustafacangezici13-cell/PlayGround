#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "$0")" && pwd)}"
cd "$PROJECT_DIR"
: "${CAPTURE_URL:?Set CAPTURE_URL to the exact preview URL}"
: "${CAPTURE_DIR:?Set CAPTURE_DIR to the evidence output directory}"

/usr/bin/time -p mkdir -p "$CAPTURE_DIR"
/usr/bin/time -p node --input-type=module <<'NODE'
import { createRequire } from 'node:module';
import { mkdirSync } from 'node:fs';
import { join, resolve } from 'node:path';

const runtime = resolve(process.env.HOME, '.local/share/omgithub-playwright');
const require = createRequire(join(runtime, 'package.json'));
const { chromium } = require('playwright');
const config = require(join(runtime, process.platform === 'darwin' ? 'metal.json' : 'linux.json'));
const url = process.env.CAPTURE_URL;
const output = resolve(process.env.CAPTURE_DIR);
mkdirSync(output, { recursive: true });
if (!/^https?:\/\//i.test(url)) throw new Error('CAPTURE_URL must be an HTTP(S) URL.');
if (process.platform === 'linux') process.env.DISPLAY ||= `:${require('node:fs').readFileSync(join(runtime, 'display'), 'utf8').trim()}`;

let browser;
let exitCode = 0;
try {
  try {
    browser = await chromium.launch({ ...config.browser.launchOptions, timeout: 30000 });
  } catch (error) {
    error.exitCode = 75;
    throw error;
  }

  for (const [name, width, height] of [['desktop', 1440, 900], ['mobile', 390, 844]]) {
    let page;
    try {
      page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: 1 });
    } catch (error) {
      error.exitCode = 75;
      throw error;
    }
    const pageErrors = [];
    page.on('pageerror', error => pageErrors.push(error.message));
    let response;
    try {
      response = await page.goto(url, { waitUntil: 'load', timeout: 45000 });
    } catch (error) {
      error.exitCode = 75;
      throw error;
    }
    if (!response) {
      const error = new Error(`No navigation response for ${url}`);
      error.exitCode = 75;
      throw error;
    }
    if (!response.ok()) {
      const error = new Error(`HTTP ${response.status()} loading ${url}`);
      error.exitCode = [408, 425, 429, 500, 502, 503, 504].includes(response.status()) ? 75 : 1;
      throw error;
    }

    await page.locator('.logo').waitFor({ state: 'visible', timeout: 12000 });
    await page.locator('.producer-credit').waitFor({ state: 'visible', timeout: 5000 });
    await page.waitForFunction(() => document.fonts.status === 'loaded', { timeout: 10000 });
    const rendered = await page.evaluate(() => {
      const canvas = document.querySelector('#c');
      const logo = document.querySelector('.logo');
      return Boolean(canvas && canvas.getBoundingClientRect().width > 0 && canvas.getBoundingClientRect().height > 0 && logo?.innerText.includes('NOVA'));
    });
    if (!rendered) throw new Error(`The game did not render correctly in ${name} view.`);
    await page.screenshot({ path: join(output, `final-${name}.png`), fullPage: false, timeout: 30000 });
    await page.close();
    if (pageErrors.length) throw new Error(`JavaScript rendering error in ${name} view: ${pageErrors.join('; ')}`);
    console.log(`Captured ${name} (${width}x${height}) from ${url}`);
  }
} catch (error) {
  console.error(error);
  exitCode = error.exitCode || 1;
} finally {
  if (browser) {
    try {
      await browser.close();
    } catch (error) {
      console.error(`Browser cleanup failed: ${error.message}`);
      if (!exitCode) exitCode = 75;
    }
  }
}
process.exitCode = exitCode;
NODE
