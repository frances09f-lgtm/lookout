import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lookout/services/price_extract_js.dart';
import 'package:lookout/services/source_discovery.dart';
import 'package:lookout/services/webview_page_reader.dart';
import 'package:lookout_webreader/lookout_webreader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final channel = LookoutWebReader.channel;

  void answer(Future<Object?> Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, handler);
  }

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    BrowserPageReader.debugRead = null;
  });

  test('the extractor result is parsed into a page read', () async {
    answer((call) async {
      expect(call.method, 'read');
      expect(call.arguments['url'], 'https://www.flipkart.com/p/itm1');
      expect(call.arguments['js'], priceExtractorJs);
      return <Object?, Object?>{
        'status': 'ok',
        'price': 129999,
        'currency': 'INR',
        'evidence': 'visible price "₹1,29,999" (.Nx9bqj)',
        'blocked': false,
        'title': 'Apple iPhone 15',
        'finalUrl': 'https://www.flipkart.com/p/itm1',
        'httpStatus': 200,
        'html': '<html><body>₹1,29,999</body></html>',
        'htmlTruncated': false,
      };
    });

    final page = await LookoutWebReader.read(
      'https://www.flipkart.com/p/itm1',
      extractorJs: priceExtractorJs,
    );

    expect(page, isNotNull);
    expect(page!.hasPrice, isTrue);
    expect(page.price, 129999);
    expect(page.currency, 'INR');
    expect(page.html, contains('1,29,999'));
    expect(page.blocked, isFalse);
  });

  test('a blocked page keeps its reason and carries no price', () async {
    answer((call) async => <Object?, Object?>{
      'status': 'blocked',
      'blocked': true,
      'blockedReason': 'the page shows a verification wall ("robot check")',
      'price': null,
    });

    final page = await LookoutWebReader.read(
      'https://www.amazon.in/dp/B0CHX1W1XY',
      extractorJs: priceExtractorJs,
    );

    expect(page!.blocked, isTrue);
    expect(page.hasPrice, isFalse);
    expect(page.blockedReason, contains('verification wall'));
  });

  test('a native refusal comes back as an error, not a price', () async {
    answer((call) async => throw PlatformException(
          code: 'busy',
          message: 'Another page read is already running',
        ));

    final page = await LookoutWebReader.read(
      'https://shop.example.in/item',
      extractorJs: priceExtractorJs,
    );

    expect(page!.status, 'error');
    expect(page.code, 'busy');
    expect(page.hasPrice, isFalse);
  });

  test('no platform side reports null so the plain reader can be used',
      () async {
    final page = await LookoutWebReader.read(
      'https://shop.example.in/item',
      extractorJs: priceExtractorJs,
    );
    expect(page, isNull);
  });

  test('the reviewed-source reader returns the rendered document', () async {
    answer((call) async => <Object?, Object?>{
      'status': 'ok',
      'price': 2499,
      'html': '<html><body><span class="price">₹2,499</span></body></html>',
      'finalUrl': 'https://shop.example.in/earbuds',
      'httpStatus': 200,
    });

    final page = await const BrowserDiscoveryPageReader().read(
      Uri.parse('https://shop.example.in/earbuds'),
    );

    expect(page.finalUrl, Uri.parse('https://shop.example.in/earbuds'));
    expect(page.status, 200);
    expect(page.body, contains('2,499'));
  });

  test('the reviewed-source reader refuses a non-public address', () async {
    expect(
      () => const BrowserDiscoveryPageReader().read(
        Uri.parse('http://localhost:8080/price'),
      ),
      throwsA(isA<DiscoveryUnavailable>()),
    );
  });

  test('the embedded extractor is the file the JS tests exercise', () {
    final source = File('assets/js/price_extract.js').readAsStringSync();
    // The embed tool writes the file verbatim inside a raw Dart string; if the
    // two drift apart, the app would run an extractor no test has seen.
    expect(priceExtractorJs.trim(), source.trim());
    expect(priceExtractorJs, contains('JSON.stringify'));
  });
}
