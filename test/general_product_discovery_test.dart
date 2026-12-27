import 'package:flutter_test/flutter_test.dart';
import 'package:lookout/services/source_discovery.dart';
import 'package:lookout_webreader/lookout_webreader.dart';

class _Search implements SourceSearchProvider {
  final List<SearchPage> pages;
  const _Search(this.pages);
  @override
  Future<List<SearchPage>> search(DiscoverySpec spec) async => pages;
}

class _Reader implements DiscoveryPageReader {
  final Map<String, ProductPage> pages;
  const _Reader(this.pages);
  @override
  Future<ProductPage> read(Uri url) async {
    final p = pages[url.toString()];
    if (p == null) throw const DiscoveryUnavailable('blocked');
    return p;
  }
}

void main() {
  final nordSpec = DiscoveryTaskParser.parse(
    'Tell me when One Plus Nord Ce 6 drops below ₹23000',
    country: 'IN',
    currency: 'INR',
  ).spec!;

  group('Spaced brand and model matching (all products)', () {
    test('One Plus Nord Ce 6 matches OnePlus Nord CE6 and CE 6 retailer titles', () {
      expect(
        DiscoveryTaskParser.visibleIdentityMatches(
          'OnePlus Nord CE6 5G 128 GB, 8 GB RAM, Fresh Blue, Mobile Phone',
          nordSpec,
        ),
        isTrue,
      );
      expect(
        DiscoveryTaskParser.visibleIdentityMatches(
          'OnePlus Nord CE 6 5G (8GB RAM, 128GB)',
          nordSpec,
        ),
        isTrue,
      );
      expect(
        DiscoveryTaskParser.visibleIdentityMatches('OnePlus Nord CE6', nordSpec),
        isTrue,
      );
    });

    test('rejects wrong variants, skins, cases, and Plus suffix even when brand has "Plus"', () {
      for (final bad in [
        'OnePlus Nord CE6 Lite 5G 128 GB',
        'OnePlus Nord CE 6 Pro 5G',
        'OnePlus Nord CE 6 Plus 5G',
        'OnePlus Nord CE 5 5G',
        'OnePlus Nord CE60 5G',
        'SHIVATRIX ONEPLUS NORD CE 6 5G 3D Carbon Fiber Mobile Skin',
        'OnePlus Nord CE 6 Back Cover Case',
      ]) {
        expect(
          DiscoveryTaskParser.visibleIdentityMatches(bad, nordSpec),
          isFalse,
          reason: 'must reject: $bad',
        );
      }
    });

    test('works for other spaced brand spellings (Mac Book, Air Pods)', () {
      final macSpec = DiscoveryTaskParser.parse(
        'Tell me when Mac Book Air M4 drops below ₹90000',
        country: 'IN',
        currency: 'INR',
      ).spec!;
      expect(
        DiscoveryTaskParser.visibleIdentityMatches(
          'Apple MacBook Air M4 (13-inch, 16GB RAM)',
          macSpec,
        ),
        isTrue,
      );
      expect(
        DiscoveryTaskParser.visibleIdentityMatches(
          'Apple MacBook Air M4 Case Cover',
          macSpec,
        ),
        isFalse,
      );
    });
  });

  group('Real-world JSON-LD handling', () {
    test('ignores duplicate unpriced Product block (JioMart pattern) and validates priced block with self-link ccTLD', () {
      const url = 'https://www.reliancedigital.in/product/oneplus-nord-ce6-5g-128gb';
      const html = '''
      <html><head>
        <script type="application/ld+json">
          {"@context":"http://schema.org","@type":"Product","name":"OnePlus Nord CE6 5G - One Plus","offers":{"@type":"Offer","price":"","priceCurrency":""}}
        </script>
        <script type="application/ld+json">
          {"@context":"https://schema.org","@type":"Product","name":"OnePlus Nord CE6 5G 128 GB","url":"$url","offers":{"@type":"Offer","price":"22,999","priceCurrency":"inr","availability":"https://schema.org/InStock"}}
        </script>
      </head><body></body></html>
      ''';
      final candidate = SourceCandidateValidator.validate(
        nordSpec,
        ProductPage(Uri.parse(url), 200, html),
      );
      expect(candidate, isNotNull);
      expect(candidate!.price, 22999);
      expect(candidate.currency, 'INR');
      expect(candidate.country, 'IN');
    });

    test('falls back to visible offer when all JSON-LD Product blocks have empty prices', () {
      const url = 'https://www.oneplus.in/product/oneplus-nord-ce6';
      const html = '''
      <html><head>
        <title>OnePlus Nord CE6 5G | OnePlus India</title>
        <script type="application/ld+json">
          {"@context":"http://schema.org","@type":"Product","name":"OnePlus Nord CE6","offers":{"@type":"Offer","price":"","priceCurrency":""}}
        </script>
        <script type="application/ld+json">
          {"@context":"https://schema.org","@type":"Product","name":"OnePlus Nord CE6","url":"$url","offers":null}
        </script>
      </head><body>
        <h1>OnePlus Nord CE6</h1>
        <span class="price">₹22,999</span>
        <span class="price">₹22,999</span>
        <span class="price">₹22,999</span>
        <button>Add to Cart</button>
      </body></html>
      ''';
      final candidate = SourceCandidateValidator.validate(
        nordSpec,
        ProductPage(Uri.parse(url), 200, html),
      );
      expect(candidate, isNotNull);
      expect(candidate!.price, 22999);
    });

    test('fixed colour regex matches product title when colour is specified', () {
      final blueSpec = DiscoveryTaskParser.parse(
        'Tell me when One Plus Nord Ce 6 Blue drops below ₹23000',
        country: 'IN',
        currency: 'INR',
      ).spec!;
      const url = 'https://www.oneplus.in/product/oneplus-nord-ce6-blue';
      const html = '''
      <html><head><title>OnePlus Nord CE6 Blue | OnePlus India</title></head>
      <body>
        <h1>OnePlus Nord CE6 Blue</h1>
        <span class="price">₹22,999</span>
        <button>Buy Now</button>
      </body></html>
      ''';
      final candidate = SourceCandidateValidator.validateVisibleOffer(
        blueSpec,
        ProductPage(Uri.parse(url), 200, html),
      );
      expect(candidate, isNotNull);
      expect(candidate!.price, 22999);
    });
  });

  group('WebView browser fallback in discovery and revalidation', () {
    test('discovers JS-rendered product page via browserFallback when HTTP returns blocked/empty', () async {
      const url = 'https://www.jiomart.com/product/oneplus-nord-ce6-5g-128gb';
      const renderedHtml = '''
      <html><head><title>Buy OnePlus Nord CE6 5G 128 GB Online in India</title></head>
      <body>
        <h1>OnePlus Nord CE6 5G 128 GB</h1>
        <div>₹22,999</div>
        <div>Enter pincode to check delivery</div>
        <button type="button">Add to Cart</button>
      </body></html>
      ''';
      final service = SourceDiscoveryService(
        searchProvider: _Search([
          SearchPage(Uri.parse('https://www.livemint.com/tech/oneplus-nord-ce6-news'), 'News'),
          SearchPage(Uri.parse(url), 'OnePlus Nord CE6 5G'),
        ]),
        pageReader: const _Reader({}),
        browserFallback: (requested) async {
          if (requested != url) return null;
          return const PageRead(
            status: 'ok',
            price: 22999,
            currency: 'INR',
            title: 'Buy OnePlus Nord CE6 5G 128 GB Online in India',
            finalUrl: url,
            httpStatus: 200,
            html: renderedHtml,
          );
        },
      );
      final result = await service.discover(nordSpec);
      expect(result.candidates, hasLength(1));
      final hit = result.candidates.single;
      expect(hit.url.toString(), url);
      expect(hit.price, 22999);
      expect(hit.currency, 'INR');
      expect(hit.visibleOffer, isTrue);

      final revalidated = await service.revalidate(nordSpec, hit);
      expect(revalidated, isNotNull);
      expect(revalidated!.price, 22999);
    });

    test('browserFallback rejects out-of-stock or wrong-currency reads', () {
      const url = 'https://www.oneplus.in/nord-ce6';
      expect(
        SourceCandidateValidator.validateBrowserRead(
          nordSpec,
          const PageRead(
            status: 'ok',
            price: 22999,
            currency: 'INR',
            outOfStock: true,
            title: 'OnePlus Nord CE6',
            finalUrl: url,
            httpStatus: 200,
            html: '<h1>OnePlus Nord CE6</h1><button>Add to Cart</button>',
          ),
        ),
        isNull,
      );
      expect(
        SourceCandidateValidator.validateBrowserRead(
          nordSpec,
          const PageRead(
            status: 'ok',
            price: 299,
            currency: 'USD',
            title: 'OnePlus Nord CE6',
            finalUrl: url,
            httpStatus: 200,
            html: '<h1>OnePlus Nord CE6</h1><button>Add to Cart</button>',
          ),
        ),
        isNull,
      );
    });

    test('deduplicates duplicate Amazon ref= links so unique retailers are checked', () async {
      final requested = <String>[];
      final service = SourceDiscoveryService(
        searchProvider: _Search([
          SearchPage(Uri.parse('https://www.amazon.in/OnePlus-Nord-CE6/dp/B0ABCDEF12/ref=sr_1_1?qid=1'), 'A1'),
          SearchPage(Uri.parse('https://amazon.in/OnePlus-Nord-CE6/dp/B0ABCDEF12?pd_rd_w=xyz'), 'A2'),
          SearchPage(Uri.parse('https://www.flipkart.com/oneplus-nord-ce6/p/itm123'), 'F1'),
        ]),
        pageReader: _Reader({}),
        browserFallback: (u) async {
          requested.add(u);
          return null;
        },
      );
      await service.discover(nordSpec);
      expect(requested.length, 2);
      expect(requested.any((u) => u.contains('amazon.in/OnePlus-Nord-CE6/dp/B0ABCDEF12')), isTrue);
      expect(requested.any((u) => u.contains('flipkart.com')), isTrue);
    });
  });

  group('Tavily rate-limit handling', () {
    test('parses Retry-After header first, then retry_after_seconds JSON field', () {
      expect(
        TavilyKeylessSearch.parseRetryAfterSeconds(
          headerValue: '600',
          body: '{"error":{"retry_after_seconds":60}}',
        ),
        600,
      );
      expect(
        TavilyKeylessSearch.parseRetryAfterSeconds(
          headerValue: null,
          body: '{"error":{"code":"ip_rate_limit_exceeded","retry_after_seconds":60}}',
        ),
        60,
      );
      expect(
        TavilyKeylessSearch.parseRetryAfterSeconds(headerValue: 'bad', body: 'nope'),
        isNull,
      );
    });

    test('formats wait durations and rate-limited message honestly', () {
      expect(TavilyKeylessSearch.formatWaitDuration(45), 'about 45 seconds');
      expect(TavilyKeylessSearch.formatWaitDuration(60), 'about 1 minute');
      expect(TavilyKeylessSearch.formatWaitDuration(150), 'about 3 minutes');
      expect(TavilyKeylessSearch.formatWaitDuration(600), 'about 10 minutes');
      expect(
        TavilyKeylessSearch.rateLimitedMessage(600),
        'Free source search is temporarily rate-limited. Try again in about 10 minutes, or paste a product page link directly. No watch was started.',
      );
      expect(
        TavilyKeylessSearch.rateLimitedMessage(null),
        'Free source search is temporarily rate-limited. Try later, or paste a product page link directly. No watch was started.',
      );
    });
  });
}
