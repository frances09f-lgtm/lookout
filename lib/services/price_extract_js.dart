// GENERATED FILE - do not edit by hand.
//
// Source: assets/js/price_extract.js (tested by test/js/extractor.test.mjs with
// real page snippets in a real DOM). Regenerate with:
//     python3 tool/embed_extractor.py
//
// The extractor is embedded instead of loaded from the asset bundle because a
// background check runs in a separate Flutter isolate, where the asset bundle
// is not reliably available.
library;

const String priceExtractorJs = r'''
/*
 * Lookout rendered-page price extractor.
 *
 * Runs INSIDE the Android WebView, after the page's own JavaScript has built
 * the page (injected by packages/lookout_webreader). It returns one JSON
 * string; the Dart side parses it.
 *
 * Rules it follows, learned from real store pages:
 *  - the price must be a current selling price, never a struck-through MRP,
 *    an EMI instalment, a per-unit rate, a delivery fee or a saving;
 *  - a bot wall or captcha is reported as a block, never as a price;
 *  - when two very different prices look equally plausible it says so
 *    instead of picking one;
 *  - structured data (JSON-LD Product/offers, itemprop=price, price meta) is
 *    a second path when the visible scan is not confident.
 *
 * ES5 only: it has to run on older WebView builds too.
 */
(function () {
  'use strict';

  var MAX_HTML = 2500000;
  var MAX_TEXT = 80;
  var MAX_NODES = 20000;
  var SHORTLIST = 80;

  var out = {
    status: 'ok',
    price: null,
    currency: null,
    confidence: 0,
    evidence: '',
    blocked: false,
    blockedReason: '',
    outOfStock: false,
    title: '',
    url: '',
    candidates: [],
    jsonLd: null,
    html: null,
    htmlTruncated: false,
    visibleTextLength: 0
  };

  var SYMBOLS = [
    ['\u20B9', 'INR'], ['rs.', 'INR'], ['rs', 'INR'], ['inr', 'INR'],
    ['\u20AC', 'EUR'], ['eur', 'EUR'], ['\u00A3', 'GBP'], ['gbp', 'GBP'],
    ['us$', 'USD'], ['usd', 'USD'], ['$', 'USD'], ['aed', 'AED'],
    ['sar', 'SAR'], ['\u20A9', 'KRW'], ['\u00A5', 'JPY']
  ];

  function clean(text) {
    return String(text == null ? '' : text).replace(/\s+/g, ' ').trim();
  }

  function innerText(el) {
    var t = '';
    try { t = el.innerText || ''; } catch (e) { t = ''; }
    if (!t) t = el.textContent || '';
    return clean(t);
  }

  function currencyOf(text) {
    var lower = String(text || '').toLowerCase();
    for (var i = 0; i < SYMBOLS.length; i++) {
      if (lower.indexOf(SYMBOLS[i][0]) !== -1) return SYMBOLS[i][1];
    }
    return null;
  }

  // 1,29,999.00 / 1299 / 1.299,00 -> number
  function numberFrom(raw) {
    var s = String(raw == null ? '' : raw).replace(/[^0-9.,]/g, '');
    if (!s) return null;
    var lastComma = s.lastIndexOf(',');
    var lastDot = s.lastIndexOf('.');
    if (lastComma !== -1 && lastDot !== -1) {
      s = lastComma > lastDot
        ? s.replace(/\./g, '').replace(',', '.')
        : s.replace(/,/g, '');
    } else if (lastComma !== -1) {
      s = s.replace(/,/g, '');
    }
    var v = parseFloat(s);
    if (!isFinite(v)) return null;
    return v;
  }

  var PRICE_RE = /(?:₹|rs\.?|inr|\$|us\$|usd|€|eur|£|gbp|aed|sar|¥)\s*([0-9][0-9,\u00A0 ]*(?:\.[0-9]{1,2})?)/i;
  var BARE_RE = /(^|[^0-9.,])([0-9]{1,3}(?:,[0-9]{2,3})+(?:\.[0-9]{1,2})?|[0-9]{2,9}(?:\.[0-9]{1,2})?)([^0-9]|$)/;

  function priceInText(text) {
    var m = PRICE_RE.exec(text);
    if (m) return { raw: m[1], withSymbol: true };
    var b = BARE_RE.exec(text);
    if (b) return { raw: b[2], withSymbol: false };
    return null;
  }

  function classChain(el, depth) {
    var parts = [];
    var node = el;
    var d = 0;
    while (node && node.nodeType === 1 && d <= depth) {
      var cls = '';
      try { cls = String(node.className || ''); } catch (e) { cls = ''; }
      var itemprop = '';
      try { itemprop = node.getAttribute ? String(node.getAttribute('itemprop') || '') : ''; } catch (e2) { itemprop = ''; }
      parts.push(cls + ' ' + (node.id || '') + ' ' + itemprop);
      node = node.parentElement;
      d++;
    }
    return parts.join(' ').toLowerCase();
  }

  // Only the text the price itself sits in, plus one small parent. A whole
  // product container also holds the EMI line, the delivery line and the
  // MRP, so using it as context marked every price on the page as an EMI.
  function localContext(el) {
    var own = clean(el.textContent || '');
    var parent = el.parentElement;
    if (parent && parent.nodeType === 1) {
      var pt = clean(parent.textContent || '');
      if (pt.length <= 120) return (own + ' ' + pt).slice(0, 200);
    }
    return own.slice(0, 200);
  }

  function struckThrough(el) {
    var node = el;
    var d = 0;
    while (node && node.nodeType === 1 && d <= 3) {
      var tag = String(node.tagName || '').toLowerCase();
      if (tag === 'del' || tag === 's' || tag === 'strike') return true;
      var style = '';
      try { style = String(node.getAttribute('style') || '').toLowerCase(); } catch (e) { style = ''; }
      if (style.indexOf('line-through') !== -1) return true;
      try {
        var cs = window.getComputedStyle(node);
        if (cs) {
          var line = String(cs.textDecorationLine || '');
          var deco = String(cs.textDecoration || '');
          if (line.indexOf('line-through') !== -1 || deco.indexOf('line-through') !== -1) return true;
        }
      } catch (e2) { /* computed style unavailable */ }
      node = node.parentElement;
      d++;
    }
    return false;
  }

  function fontSize(el) {
    try {
      var cs = window.getComputedStyle(el);
      var px = parseFloat(cs && cs.fontSize ? cs.fontSize : '0');
      return isFinite(px) ? px : 0;
    } catch (e) { return 0; }
  }

  function geometry(el) {
    try {
      var r = el.getBoundingClientRect();
      return { top: r.top, size: Math.max(0, r.width) * Math.max(0, r.height) };
    } catch (e) { return { top: 99999, size: 0 }; }
  }

  var EMI_RE = /(emi|per month|monthly|\/month|\/mo\b|no cost emi|instal?lment|x\s*[0-9]+\s*months?|x\s*[0-9]+\s*m\b|[0-9]+\s*months?\s*(emi|plan)|\bpay\s*₹)/i;
  // A price that only applies with a bank card, a coupon or an exchange is not
  // the price on the page: Flipkart's "Lowest price for you" sits beside the
  // real one.
  var CONDITIONAL_RE = /(lowest price|bank offer|coupon|with\s+.*card|special price|offer price|exchange offer|on exchange|only with|apply offer)/i;
  var FEE_RE = /(delivery|shipping|handling|platform fee|installation|tax|gst|coupon|wallet|cashback|exchange)/i;
  var UNIT_RE = /(\/kg|\/g\b|per kg|per gram|per 100|per piece|\/piece|\/unit|per unit|\/ml|\/l\b|per litre|per liter|\/ltr|per pack)/i;
  var SAVE_RE = /(you save|savings|% off|\boff\b|discount|deal price|special price|was\b|m\.?r\.?p|list price|maximum retail|strike)/i;
  var PRICE_HINT_RE = /(price|amount|cost|selling|offer|deal|sale|payable|final|current|now)/i;
  var MRP_HINT_RE = /(mrp|strike|list|compare|old|original|was|unit)/i;

  function hintScore(el) {
    var chain = classChain(el, 2);
    var score = 0;
    if (PRICE_HINT_RE.test(chain)) score += 3;
    if (chain.indexOf('itemprop price') !== -1) score += 4;
    if (MRP_HINT_RE.test(chain)) score -= 5;
    return score;
  }

  function fullScore(el, text, withSymbol, structuredPrice) {
    var score = 0;
    var lower = text.toLowerCase();
    var chain = classChain(el, 2);
    var ctx = localContext(el).toLowerCase();

    if (withSymbol) score += 2;
    if (currencyOf(text)) score += 1;
    if (PRICE_HINT_RE.test(chain)) score += 3;
    if (chain.indexOf('itemprop price') !== -1) score += 4;
    if (MRP_HINT_RE.test(chain)) score -= 5;
    if (SAVE_RE.test(lower)) score -= 4;
    if (EMI_RE.test(ctx)) score -= 6;
    if (FEE_RE.test(ctx)) score -= 4;
    if (UNIT_RE.test(lower) || UNIT_RE.test(ctx)) score -= 3;
    if (CONDITIONAL_RE.test(ctx)) score -= 2;

    var fs = fontSize(el);
    if (fs >= 26) score += 3;
    else if (fs >= 19) score += 2;
    else if (fs >= 14) score += 1;

    // A visible price that agrees with the page's own structured data is the
    // page's real price; one that does not is a variant, an offer or a fee.
    if (structuredPrice != null &&
        Math.abs(structuredPrice - parseFloat(text.replace(/[^0-9.]/g, ''))) === 0) {
      score += 3;
    }

    var box = geometry(el);
    if (box.size > 4000) score += 1;
    if (box.top >= 0 && box.top < 900) score += 1;

    // A price right beside the product title is the product price.
    var near = el.parentElement;
    var d = 0;
    while (near && near.nodeType === 1 && d < 4) {
      var heading = null;
      try { heading = near.querySelector ? near.querySelector('h1') : null; } catch (e) { heading = null; }
      if (heading) { score += 1; break; }
      near = near.parentElement;
      d++;
    }
    return score;
  }

  function collectCandidates() {
    var nodes = [];
    try { nodes = document.body ? document.body.querySelectorAll('*') : []; } catch (e) { nodes = []; }
    var limit = Math.min(nodes.length, MAX_NODES);
    var byKey = {};
    var list = [];
    for (var i = 0; i < limit; i++) {
      var el = nodes[i];
      var text = clean(el.textContent || '');
      if (!text || text.length > MAX_TEXT) continue;
      var parsed = priceInText(text);
      if (!parsed) continue;
      var value = numberFrom(parsed.raw);
      if (value == null || value <= 0 || value > 100000000) continue;
      var key = value + '|' + text;
      if (byKey[key]) continue;
      var hint = hintScore(el) + (parsed.withSymbol ? 2 : 0);
      byKey[key] = true;
      list.push({ el: el, text: text, price: value, withSymbol: parsed.withSymbol, hint: hint });
    }
    list.sort(function (a, b) { return b.hint - a.hint; });
    return list.slice(0, SHORTLIST);
  }

  function scoreShortlist(shortlist, structuredPrice) {
    var scored = [];
    for (var i = 0; i < shortlist.length; i++) {
      var c = shortlist[i];
      if (struckThrough(c.el)) continue;
      var s = fullScore(c.el, c.text, c.withSymbol, structuredPrice);
      var cls = '';
      try { cls = clean(String(c.el.className || '')).slice(0, 60); } catch (e) { cls = ''; }
      scored.push({
        price: c.price,
        currency: currencyOf(c.text) || currencyOf(localContext(c.el)),
        score: s,
        size: fontSize(c.el),
        order: i,
        text: c.text.slice(0, 60),
        cls: cls,
        tag: String(c.el.tagName || '').toLowerCase()
      });
    }
    // Equal scores: the bigger type, then the earlier element in the page.
    scored.sort(function (a, b) {
      if (b.score !== a.score) return b.score - a.score;
      if (b.size !== a.size) return b.size - a.size;
      return a.order - b.order;
    });
    return scored;
  }

  function readJsonLd() {
    var result = { price: null, currency: null, availability: '', name: '', prices: [] };
    var scripts = [];
    try { scripts = document.querySelectorAll('script[type="application/ld+json"]'); } catch (e) { scripts = []; }
    var products = [];
    function walk(node) {
      if (!node) return;
      if (Object.prototype.toString.call(node) === '[object Array]') {
        for (var i = 0; i < node.length; i++) walk(node[i]);
        return;
      }
      if (typeof node !== 'object') return;
      var type = node['@type'];
      var isProduct = type === 'Product' ||
        (Object.prototype.toString.call(type) === '[object Array]' && type.indexOf('Product') !== -1);
      if (isProduct) products.push(node);
      if (node['@graph']) walk(node['@graph']);
      if (node.mainEntity) walk(node.mainEntity);
    }
    for (var i = 0; i < scripts.length; i++) {
      try { walk(JSON.parse(scripts[i].textContent || '')); } catch (e2) { /* not JSON */ }
    }
    var prices = [];
    var currency = null;
    var availability = '';
    for (var p = 0; p < products.length; p++) {
      var product = products[p];
      if (!result.name && product.name) result.name = clean(product.name).slice(0, 120);
      var offers = product.offers;
      if (!offers) continue;
      var list = Object.prototype.toString.call(offers) === '[object Array]' ? offers : [offers];
      for (var o = 0; o < list.length; o++) {
        var offer = list[o];
        if (!offer || typeof offer !== 'object') continue;
        var raw = offer.price;
        if (raw == null) raw = offer.lowPrice;
        if (raw == null && offer.priceSpecification) raw = offer.priceSpecification.price;
        var v = numberFrom(raw);
        if (v == null || v <= 0) continue;
        var av = String(offer.availability || '');
        if (av.indexOf('OutOfStock') !== -1) { availability = 'OutOfStock'; continue; }
        if (av.indexOf('InStock') !== -1) availability = 'InStock';
        if (offer.priceCurrency) currency = String(offer.priceCurrency).toUpperCase();
        prices.push(v);
      }
    }
    var distinct = [];
    for (var k = 0; k < prices.length; k++) {
      if (distinct.indexOf(prices[k]) === -1) distinct.push(prices[k]);
    }
    if (distinct.length === 1) result.price = distinct[0];
    result.prices = distinct.slice(0, 6);
    result.currency = currency;
    result.availability = availability;
    return result;
  }

  function readMeta() {
    var value = null;
    var currency = null;
    var selectors = [
      'meta[property="product:price:amount"]',
      'meta[property="og:price:amount"]',
      'meta[itemprop="price"]',
      'meta[name="twitter:data1"]'
    ];
    for (var i = 0; i < selectors.length; i++) {
      var el = null;
      try { el = document.querySelector(selectors[i]); } catch (e) { el = null; }
      if (!el) continue;
      var v = numberFrom(el.getAttribute('content'));
      if (v != null && v > 0) { value = v; break; }
    }
    var cur = null;
    try { cur = document.querySelector('meta[property="product:price:currency"], meta[property="og:price:currency"]'); } catch (e2) { cur = null; }
    if (cur) currency = String(cur.getAttribute('content') || '').toUpperCase();
    return { price: value, currency: currency };
  }

  try {
    out.title = clean(document.title).slice(0, 160);
    out.url = String(location.href || '').slice(0, 400);
    var bodyText = innerText(document.body);
    out.visibleTextLength = bodyText.length;

    // ---- bot wall / captcha ------------------------------------------------
    var markers = [
      'enter the characters you see below',
      'type the characters you see',
      'robot check',
      'verify you are human',
      'verify you are a human',
      'are you a robot',
      'are you a human',
      'unusual traffic from your computer',
      'checking your browser before accessing',
      'enable javascript and cookies to continue',
      'pardon our interruption',
      'request unsuccessful. incapsula',
      'attention required! | cloudflare',
      'complete the security check',
      'why do i have to complete a captcha',
      'please complete the captcha',
      'access to this page has been denied',
      'press & hold'
    ];
    var head = bodyText.toLowerCase().slice(0, 8000);
    var titleLower = out.title.toLowerCase();
    var reason = '';
    for (var m = 0; m < markers.length; m++) {
      if (head.indexOf(markers[m]) !== -1 || titleLower.indexOf(markers[m]) !== -1) {
        reason = markers[m];
        break;
      }
    }
    var captchaNodes = 0;
    try {
      captchaNodes = document.querySelectorAll(
        '#captcha, #px-captcha, #challenge-form, #cf-challenge-running, ' +
        'iframe[src*="recaptcha"], iframe[src*="hcaptcha"], iframe[src*="captcha"], ' +
        'form[action*="validateCaptcha"], [data-testid*="captcha"], .g-recaptcha'
      ).length;
      if (!captchaNodes) {
        var images = document.querySelectorAll('img');
        for (var im = 0; im < images.length && im < 60; im++) {
          var src = String(images[im].getAttribute('src') || '').toLowerCase();
          if (src.indexOf('captcha') !== -1) { captchaNodes++; break; }
        }
      }
    } catch (e3) { captchaNodes = 0; }

    if (reason || (captchaNodes > 0 && bodyText.length < 4000)) {
      out.blocked = true;
      out.blockedReason = reason
        ? ('the page shows a verification wall ("' + reason + '")')
        : 'the page shows a captcha / verification widget';
      out.status = 'blocked';
      out.evidence = 'no price was read';
      return JSON.stringify(out);
    }

    // ---- structured data (second path) -------------------------------------
    var ld = readJsonLd();
    out.jsonLd = {
      price: ld.price,
      currency: ld.currency,
      availability: ld.availability,
      name: ld.name,
      prices: ld.prices
    };

    var meta = readMeta();
    var structured = ld.price != null ? ld.price : meta.price;
    var structuredCurrency = ld.currency || meta.currency;

    // ---- visible scan (first path) -----------------------------------------
    var scored = scoreShortlist(collectCandidates(), structured);
    out.candidates = scored.slice(0, 6);

    var best = scored.length ? scored[0] : null;
    var second = null;
    if (best) {
      for (var c = 1; c < scored.length; c++) {
        if (Math.abs(scored[c].price - best.price) > Math.max(0.5, best.price * 0.005)) {
          second = scored[c];
          break;
        }
      }
    }

    // A number with no currency anywhere near it is not a price ("iPhone 15"
    // scored like one). Only a currency-bearing candidate, or a structured
    // offer, can become the read value.
    if (best && best.score >= 3 && best.currency) {
      var gap = second ? best.score - second.score : 99;
      var consistent = structured != null &&
        Math.abs(structured - best.price) <= Math.max(0.5, structured * 0.01);
      if (gap >= 1.5 || consistent || best.score >= 7) {
        out.price = best.price;
        out.currency = best.currency || structuredCurrency;
        out.confidence = Math.min(1, Math.max(0.3, best.score / 10));
        out.evidence = 'visible price "' + best.text + '"' +
          (best.cls ? ' (.' + best.cls.split(' ')[0] + ')' : '');
        if (consistent) out.evidence += '; matches the page structured data';
        out.status = 'ok';
      } else {
        out.status = 'ambiguous';
        out.evidence = 'several different prices look equally plausible ("' +
          best.text + '" vs "' + second.text + '")';
      }
    } else if (structured != null) {
      out.price = structured;
      out.currency = structuredCurrency;
      out.confidence = 0.55;
      out.evidence = ld.price != null
        ? 'structured Product offer in the page data'
        : 'page price metadata';
      out.status = 'ok';
    } else {
      out.status = 'no_price';
      out.evidence = scored.length
        ? 'prices on the page looked like MRP, EMI, per-unit or delivery amounts'
        : 'no price-like text was found';
    }

    if (ld.availability === 'OutOfStock') out.outOfStock = true;

    try {
      var html = document.documentElement ? document.documentElement.outerHTML : '';
      if (html) {
        out.htmlTruncated = html.length > MAX_HTML;
        out.html = out.htmlTruncated ? html.slice(0, MAX_HTML) : html;
      }
    } catch (e4) { out.html = null; }

    return JSON.stringify(out);
  } catch (err) {
    out.status = 'error';
    out.evidence = 'the extractor failed: ' + String(err && err.message ? err.message : err);
    try { return JSON.stringify(out); } catch (e5) { return '{"status":"error","evidence":"extractor failed"}'; }
  }
})()
''';
