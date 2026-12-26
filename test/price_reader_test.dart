import 'package:flutter_test/flutter_test.dart';
import 'package:lookout/data/agent_repository.dart';
import 'package:lookout/domain/agent.dart';
import 'package:lookout/services/checker.dart';
import 'package:lookout/services/notifications.dart';
import 'package:lookout/services/page_fetch.dart';
import 'package:lookout/services/price_reader.dart';
import 'package:lookout/services/webview_page_reader.dart';
import 'package:lookout_webreader/lookout_webreader.dart';

const flipkart =
    'https://www.flipkart.com/apple-iphone-15-blue-128-gb/p/itm6ac9b0e4a1a2f';

Agent watch({String url = flipkart, int? id}) => Agent(
  id: id,
  title: 'iPhone 15',
  originalPrompt: 'Tell me when iPhone 15 is below 130000',
  type: AgentType.valueWatch,
  status: AgentStatus.active,
  createdAt: DateTime(2026, 12, 25),
  checkInterval: const Duration(minutes: 15),
  condition: WatchCondition.lessThan,
  target: 130000,
  currentValue: 149999,
  sourceUrl: url,
  nextCheckAt: DateTime(2026, 12, 25, 12),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    BrowserPageReader.debugRead = null;
    PriceReader.debugPlainReader = null;
    PageValueFetcher.debugFetchValue = null;
  });

  test('a page read in the browser is the price a watch records', () async {
    BrowserPageReader.debugRead = (url) async => const PageRead(
      status: 'ok',
      price: 129999,
      currency: 'INR',
      evidence: 'visible price "₹1,29,999" (.Nx9bqj)',
      finalUrl: flipkart,
      httpStatus: 200,
    );

    final outcome = await PriceReader.fetchValue(flipkart);

    expect(outcome.ok, isTrue);
    expect(outcome.value, 129999);
    expect(outcome.method, PriceReader.browserMethod);
    expect(outcome.detail, contains('Browser read'));
    expect(outcome.detail, contains('flipkart.com'));
  });

  test('a captcha page is a blocked check, never a price', () async {
    BrowserPageReader.debugRead = (url) async => const PageRead(
      status: 'blocked',
      blocked: true,
      blockedReason: 'the page shows a verification wall ("robot check")',
      httpStatus: 200,
    );

    final outcome = await PriceReader.fetchValue(flipkart);

    expect(outcome.ok, isFalse);
    expect(outcome.value, isNull);
    expect(outcome.detail, startsWith('Site blocked the check'));
    expect(outcome.detail, contains('No price was recorded'));
  });

  test('a blocked page pauses automatic checks instead of polling the wall',
      () async {
    final repo = InMemoryAgentRepository();
    final id = await repo.insertAgent(watch());
    BrowserPageReader.debugRead = (url) async => const PageRead(
      status: 'blocked',
      blocked: true,
      blockedReason: 'the page shows a captcha / verification widget',
    );
    final checker = AgentChecker(
      repo: repo,
      notifier: RecordingNotifier(),
      clock: () => DateTime(2026, 12, 25, 12, 5),
      fetcher: PriceReader.fetchValue,
    );

    for (var i = 0; i < 3; i++) {
      await checker.checkAgent((await repo.agentById(id))!);
    }

    final stored = (await repo.agentById(id))!;
    expect(stored.consecutiveSourceBlocks, 3);
    expect(stored.sourceBlocked, isTrue);
    // The last known value is kept, and nothing was evaluated against it.
    expect(stored.currentValue, 149999);
    final log = await repo.activityFor(id);
    expect(
      log.map((e) => e.message),
      contains(
        startsWith('Unable to check: Site blocked the check'),
      ),
    );
  });

  test('the rendered markup is read when the extractor is not confident',
      () async {
    const html = '''
<html><body><h1>Phone X</h1>
<script type="application/ld+json">
{"@context":"https://schema.org","@type":"Product","name":"Phone X",
 "offers":{"@type":"Offer","price":"45999","priceCurrency":"INR"}}
</script></body></html>''';
    BrowserPageReader.debugRead = (url) async => const PageRead(
      status: 'no_price',
      evidence: 'no price-like text was found',
      html: html,
    );

    final outcome = await PriceReader.fetchValue(
      'https://www.example-shop.in/phone-x',
    );

    expect(outcome.ok, isTrue);
    expect(outcome.value, 45999);
    expect(outcome.method, PriceReader.browserMethod);
  });

  test('without a browser the plain read still answers', () async {
    BrowserPageReader.debugRead = (url) async => null;
    PriceReader.debugPlainReader = (url) async =>
        FetchOutcome.found(1999, 'Found 1999 on shop.example.in');

    final outcome = await PriceReader.fetchValue(
      'https://shop.example.in/item',
    );

    expect(outcome.ok, isTrue);
    expect(outcome.value, 1999);
    expect(outcome.method, PriceReader.plainMethod);
  });

  test('both readers failing says what each of them saw', () async {
    BrowserPageReader.debugRead = (url) async => const PageRead(
      status: 'no_price',
      evidence: 'prices on the page looked like MRP, EMI, per-unit amounts',
    );
    PriceReader.debugPlainReader = (url) async =>
        FetchOutcome.failed('Could not fetch page (HTTP 403) from flipkart.com');

    final outcome = await PriceReader.fetchValue(flipkart);

    expect(outcome.ok, isFalse);
    expect(outcome.value, isNull);
    expect(outcome.detail, contains('the browser found no current selling price'));
    expect(outcome.detail, contains('HTTP 403'));
  });

  test('an ambiguous page is reported, not guessed', () async {
    BrowserPageReader.debugRead = (url) async => const PageRead(
      status: 'ambiguous',
      evidence: 'several different prices look equally plausible',
    );

    final outcome = await PriceReader.fetchValue(flipkart);

    expect(outcome.ok, isFalse);
    expect(outcome.value, isNull);
    expect(outcome.detail, contains('several different prices'));
  });

  test('an out-of-stock page never reports the old price as current', () async {
    BrowserPageReader.debugRead = (url) async => const PageRead(
      status: 'ok',
      price: 129999,
      outOfStock: true,
    );

    final outcome = await PriceReader.fetchValue(flipkart);

    expect(outcome.ok, isFalse);
    expect(outcome.detail, contains('out of stock'));
  });

  test('a BookMyShow show keeps its own feed instead of a page render',
      () async {
    var browserCalls = 0;
    BrowserPageReader.debugRead = (url) async {
      browserCalls++;
      return null;
    };
    PriceReader.debugPlainReader = (url) async =>
        FetchOutcome.found(180, 'BookMyShow ticket prices: CLUB ₹180');

    final tomorrow = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 5, minutes: 30, days: 1));
    final dateCode =
        '${tomorrow.year.toString().padLeft(4, '0')}'
        '${tomorrow.month.toString().padLeft(2, '0')}'
        '${tomorrow.day.toString().padLeft(2, '0')}';

    final outcome = await PriceReader.fetchValue(
      'https://in.bookmyshow.com/movies/ichalkaranji/seat-layout/ET00507738/frts/33328/$dateCode',
    );

    expect(browserCalls, 0);
    expect(outcome.ok, isTrue);
    expect(outcome.value, 180);
  });
}
