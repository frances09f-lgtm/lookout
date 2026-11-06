// Find-a-source fixes for the "Boat Nirvana Ion" report (1.1.24).
// The Shopify fixture is the public product page's own JSON-LD, trimmed to
// the offers; prices and variants are as read from the live page.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lookout/domain/agent.dart';
import 'package:lookout/presentation/source_review_screen.dart';
import 'package:lookout/presentation/theme.dart';
import 'package:lookout/services/source_discovery.dart';

const _query = 'Boat Nirvana Ion';
const _url =
    'https://www.boat-lifestyle.com/products/nirvana-ion-bluetooth-wireless-earbuds';

class _Search implements SourceSearchProvider {
  final List<SearchPage>? pages;
  final Object? error;
  _Search({this.pages, this.error});
  @override
  Future<List<SearchPage>> search(DiscoverySpec spec) async {
    if (error != null) throw error!;
    return pages ?? const [];
  }
}

class _Reader implements DiscoveryPageReader {
  final Map<String, ProductPage?> pages;
  _Reader(this.pages);
  @override
  Future<ProductPage> read(Uri url) async {
    final page = pages[url.toString()];
    if (page == null)
      throw const DiscoveryUnavailable('Source page is too large.');
    return page;
  }
}

String _shopifyHtml() =>
    File('test/fixtures/shopify_boat_nirvana_ion.html').readAsStringSync();

/// Same page, padded to the 2.5-3 MB real pages measure at.
String _padded(String html, int bytes) =>
    '$html<!-- ${'x' * (bytes - html.length - 12)} -->';

String _single({
  String name =
      'boAt Nirvana Ion | Bluetooth Wireless Earbuds with Crystal Bionic Sound',
  String url = _url,
  String region = 'IN',
}) =>
    '<html><head><title>$name</title><script type="application/ld+json">'
    '{"@context":"https://schema.org","@type":"Product","name":"$name","url":"$url",'
    '"offers":{"@type":"Offer","price":"1499.00","priceCurrency":"INR",'
    '"availability":"https://schema.org/InStock","itemCondition":"https://schema.org/NewCondition",'
    '"eligibleRegion":{"@type":"Country","name":"$region"}}}'
    '</script></head><body><main><h1>$name</h1><p>Add to cart Rs. 1,499.00</p></main></body></html>';

ProductPage _page(String html, {String url = _url}) =>
    ProductPage(Uri.parse(url), 200, html);

void main() {
  final india = DiscoveryTaskParser.parse(
    'Tell me when Boat Nirvana Ion drops below ₹2000',
    country: 'IN',
    currency: 'INR',
  ).spec!;

  test(
    'the exact task parses to the product, ₹2000, and the India/INR query',
    () {
      expect(india.model, _query);
      expect(india.target, 2000);
      expect(india.condition, WatchCondition.lessThan);
      expect(india.storageGb, 0);
      expect(india.query, 'Boat Nirvana Ion price INR');
    },
  );

  test('a 12-variant Shopify product block is not one price: review with the real blockers', () async {
    final page = _page(_padded(_shopifyHtml(), 2700000));
    expect(page.body.length, greaterThan(2500000));
    expect(SourceCandidateValidator.validate(india, page), isNull);
    final lead = SourceCandidateValidator.reviewOnly(india, page)!;
    expect(
      lead.blockers.any((s) => s.contains('Exact product identity')),
      false,
      reason: 'the page title names the product; identity is proven',
    );
    expect(lead.blockers.any((s) => s.contains('12 offers are listed')), true);
    expect(
      lead.blockers.any(
        (s) => s.contains('does not specify an eligible country'),
      ),
      true,
    );
    expect(lead.reportedOffers.length, 12);
    final result = await SourceDiscoveryService(
      searchProvider: _Search(pages: [SearchPage(Uri.parse(_url), 'x')]),
      pageReader: _Reader({_url: page}),
    ).discover(india);
    expect(result.candidates, isEmpty);
    expect(result.reviewOnly.length, 1);
    expect(result.issue, isNull);
  });

  test('a single in-stock offer with the country named is proven (descriptive title)', () {
    final page = _page(_single());
    final hit = SourceCandidateValidator.validate(india, page);
    expect(hit, isNotNull);
    expect(hit!.price, 1499);
    expect(hit.currency, 'INR');
  });

  test('ANC and Pro editions are different products from "Nirvana Ion"', () {
    for (final name in [
      'boAt Nirvana Ion ANC | Wireless Earbuds with ANC',
      'Nirvana Ion ANC Pro - Wireless Earbuds with 32dB ANC',
    ]) {
      final page = _page(_single(name: name));
      expect(
        SourceCandidateValidator.validate(india, page),
        isNull,
        reason: name,
      );
      final lead = SourceCandidateValidator.reviewOnly(india, page);
      if (lead != null) {
        expect(
          lead.blockers.first,
          contains('Exact product identity'),
          reason: name,
        );
      }
    }
  });

  test('a page 2.7 MB long is read; one over the cap is not', () {
    final big = _padded(_single(), 2700000);
    expect(SourceCandidateValidator.validate(india, _page(big)), isNotNull);
    final huge = _padded(_single(), kMaxSourcePageBytes + 1000);
    expect(SourceCandidateValidator.validate(india, _page(huge)), isNull);
  });

  test('no search results gives a specific reason', () async {
    final result = await SourceDiscoveryService(
      searchProvider: _Search(pages: const []),
      pageReader: _Reader({}),
    ).discover(india);
    expect(result.candidates, isEmpty);
    expect(
      result.issue,
      'Search returned no pages for “Boat Nirvana Ion”. Try the exact product name, or paste a product page link. No watch was started.',
    );
  });

  test('plain reasons: search empty, pages unreadable, rate limit', () async {
    final urls = [
      'https://a.example.in/p/one',
      'https://b.example.in/p/two',
      'https://c.example.in/p/three',
    ];
    final unreadable = await SourceDiscoveryService(
      searchProvider: _Search(
        pages: [for (final u in urls) SearchPage(Uri.parse(u), 'x')],
      ),
      pageReader: _Reader({}),
    ).discover(india);
    expect(
      unreadable.issue,
      startsWith(
        'Checked 3 of 3 search results for “Boat Nirvana Ion”: 3 could not be read',
      ),
    );

    final rate = await SourceDiscoveryService(
      searchProvider: _Search(
        error: const DiscoveryUnavailable(
          'Free source search is temporarily rate-limited. Try later; no watch was started.',
        ),
      ),
      pageReader: _Reader({}),
    ).discover(india);
    expect(rate.issue, contains('rate-limited'));
  });

  testWidgets('new watches start on India and INR', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: LookoutTheme.light(),
        home: SourceReviewScreen(
          task: 'Tell me when Boat Nirvana Ion drops below ₹2000',
          discovery: SourceDiscoveryService(
            searchProvider: _Search(pages: const []),
            pageReader: _Reader({}),
          ),
        ),
      ),
    );
    expect(find.text('India'), findsWidgets);
    expect(find.text('INR — ₹'), findsWidgets);
    expect(find.text('United States'), findsNothing);
  });

  testWidgets('a saved country and currency still win', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: LookoutTheme.light(),
        home: SourceReviewScreen(
          task: 'Tell me when Boat Nirvana Ion drops below ₹2000',
          discovery: SourceDiscoveryService(
            searchProvider: _Search(pages: const []),
            pageReader: _Reader({}),
          ),
          initialCountry: 'US',
          initialCurrency: 'USD',
        ),
      ),
    );
    expect(find.text('United States'), findsWidgets);
    expect(find.text('USD — \$'), findsWidgets);
  });
}
