// Runs the exact extractor the app injects (assets/js/price_extract.js) against
// saved page snippets, in a real DOM (jsdom). These are the pages Lookout's
// plain HTTP reader gets wrong, so the checks are about honesty as much as
// about finding the number.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { JSDOM } from 'jsdom';

const here = path.dirname(new URL(import.meta.url).pathname);
const extractorSource = fs.readFileSync(path.join(here, '..', '..', 'assets', 'js', 'price_extract.js'), 'utf8');

function run(fixture, url = 'https://www.example-shop.in/product/123') {
  const html = fs.readFileSync(path.join(here, 'fixtures', fixture), 'utf8');
  const dom = new JSDOM(html, { url, runScripts: 'outside-only', pretendToBeVisual: true });
  const raw = vm.runInContext(extractorSource, dom.getInternalVMContext());
  return JSON.parse(raw);
}

test('Amazon page: buy-box price, not MRP or the EMI instalment', () => {
  const r = run('amazon.html', 'https://www.amazon.in/dp/B0CHX1W1XY');
  assert.equal(r.status, 'ok', JSON.stringify(r));
  assert.equal(r.price, 129900);
  assert.equal(r.currency, 'INR');
});

test('Flipkart page: selling price, not the struck-through MRP or a similar product', () => {
  const r = run('flipkart.html', 'https://www.flipkart.com/apple-iphone-15-blue-128-gb/p/itm123');
  assert.equal(r.status, 'ok', JSON.stringify(r));
  assert.equal(r.price, 129999);
});

test('generic shop: sale price, not the struck-through compare-at price', () => {
  const r = run('generic_shop.html');
  assert.equal(r.status, 'ok', JSON.stringify(r));
  assert.equal(r.price, 2499);
});

test('Flipkart page as it renders today: the selling price, not the "Lowest price for you" card or its EMI', () => {
  // Recorded from a live page on 2026-12-25: the selling price is 27px, the
  // conditional offer card shows a 20px price beside a 6-month EMI amount.
  const r = run('flipkart_live_price_block.html', 'https://www.flipkart.com/apple-iphone-15-black-128-gb/p/itm3234701b0863a');
  assert.equal(r.status, 'ok', JSON.stringify(r));
  assert.equal(r.price, 69999);
  assert.equal(r.jsonLd.price, 69999);
});

test('MRP-only page: no price is invented', () => {
  const r = run('mrp_only.html');
  assert.equal(r.status, 'no_price', JSON.stringify(r));
  assert.equal(r.price, null);
});

test('EMI and delivery amounts are not a price', () => {
  const r = run('emi_trap.html');
  assert.equal(r.status, 'no_price', JSON.stringify(r));
  assert.equal(r.price, null);
});

test('per-unit rate does not beat the pack price', () => {
  const r = run('per_unit.html');
  assert.equal(r.status, 'ok', JSON.stringify(r));
  assert.equal(r.price, 1299);
});

test('captcha page is reported as blocked, never priced', () => {
  const r = run('captcha.html', 'https://www.amazon.in/dp/B0CHX1W1XY');
  assert.equal(r.blocked, true, JSON.stringify(r));
  assert.equal(r.status, 'blocked');
  assert.equal(r.price, null);
  assert.match(r.blockedReason, /verification|captcha/);
});

test('JSON-LD offer is used when the visible page has no price', () => {
  const r = run('jsonld_only.html');
  assert.equal(r.status, 'ok', JSON.stringify(r));
  assert.equal(r.price, 45999);
  assert.equal(r.jsonLd.price, 45999);
});

test('every result carries the rendered HTML for the Dart fallback', () => {
  const r = run('flipkart.html');
  assert.ok(typeof r.html === 'string' && r.html.includes('Nx9bqj'));
  assert.equal(r.htmlTruncated, false);
});
