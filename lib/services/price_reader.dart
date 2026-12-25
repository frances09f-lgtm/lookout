/// The reader a watch's check uses.
///
/// Order, and why:
///  1. the page in a real WebView, with the price extractor injected - this is
///     what gets past the bot walls and JavaScript-only store pages that made
///     Flipkart and Amazon unreadable;
///  2. the same extraction on the HTML the browser rendered, for pages where
///     the extractor is not confident but the page's own markup is readable;
///  3. the plain HTTP reader, unchanged, as the fallback when no browser could
///     read the page at all.
///
/// A page that shows a captcha or a bot wall is reported as a block. No price
/// is recorded for it, and the watch's own history says so.
library;

import 'package:lookout_webreader/lookout_webreader.dart';

import 'page_fetch.dart';
import 'webview_page_reader.dart';

class PriceReader {
  static const String browserMethod = 'Browser page read';
  static const String plainMethod = 'Plain page read';

  /// Test seam for the plain HTTP fallback: tests must not touch the network.
  /// Always null in production.
  static Future<FetchOutcome> Function(String url)? debugPlainReader;

  /// Reads [url] and returns the value, or an honest reason why there is none.
  /// Never throws.
  static Future<FetchOutcome> fetchValue(String url) async {
    // Test seam: widget tests substitute a fake reader.
    final debug = PageValueFetcher.debugFetchValue;
    if (debug != null) return debug(url);

    final issue = PageValueFetcher.sourceIssue(url);
    if (issue != null) return FetchOutcome.failed(issue);
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return FetchOutcome.failed('The page link "$url" is not a valid URL');
    }

    // BookMyShow draws ticket prices with JavaScript and publishes the exact
    // price for the watched show in its own JSON feed; that path already reads
    // it, so it is not replaced by a page render.
    if (PageValueFetcher.bookMyShowApiUrl(url) != null) {
      final plain = debugPlainReader ?? PageValueFetcher.fetchValue;
      return plain(url);
    }

    final browser = await BrowserPageReader.read(url);
    if (browser != null) {
      final outcome = outcomeFromBrowser(browser, uri);
      if (outcome != null) return outcome;
    }
    return _plainFallback(uri, browser);
  }

  /// What a browser read means for a watch, or null when the plain reader
  /// should be tried as well.
  static FetchOutcome? outcomeFromBrowser(PageRead page, Uri uri) {
    final host = uri.host;
    final status = page.httpStatus;

    if (page.blocked) {
      return FetchOutcome.failed(
        'Site blocked the check: ${page.blockedReason ?? 'the page showed a verification wall'}'
        '${status != null && status >= 400 ? ' (HTTP $status)' : ''} on $host. '
        'No price was recorded and the last value was kept.',
        method: browserMethod,
      );
    }
    if (page.status == 'timeout') {
      return FetchOutcome.failed(
        'The browser could not finish loading $host in time; no price was read.',
        method: browserMethod,
      );
    }
    if (page.outOfStock) {
      return FetchOutcome.failed(
        'The page on $host says this item is out of stock; no current price confirmed.',
        method: browserMethod,
      );
    }
    if (page.hasPrice) {
      final evidence = (page.evidence ?? '').trim();
      return FetchOutcome.found(
        page.price!,
        'Browser read ${_money(page.price!)} on $host'
        '${evidence.isEmpty ? '' : ' ($evidence)'}',
        method: browserMethod,
      );
    }
    if (page.status == 'ambiguous') {
      return FetchOutcome.failed(
        'The page on $host shows several different prices that look equally '
        'plausible${page.evidence == null ? '' : ' (${page.evidence})'}. No price was picked.',
        method: browserMethod,
      );
    }
    // The extractor was not confident: the page's own markup may still be
    // readable by the extractors that already exist for it.
    final html = page.html;
    if (html != null && html.isNotEmpty) {
      final fromHtml = PageValueFetcher.extractFromHtml(html, uri.toString());
      if (fromHtml.ok) {
        return FetchOutcome.found(
          fromHtml.value!,
          'Browser read ${_money(fromHtml.value!)} on $host (${fromHtml.detail})',
          method: browserMethod,
        );
      }
    }
    if (page.status == 'error') {
      return null; // The plain read may still get through.
    }
    return null;
  }

  /// The existing HTTP read, with the browser's own reason kept in the message
  /// so a failure says what both readers saw.
  static Future<FetchOutcome> _plainFallback(Uri uri, PageRead? browser) async {
    final plain = debugPlainReader ?? PageValueFetcher.fetchValue;
    final http = await plain(uri.toString());
    if (http.ok) {
      return FetchOutcome.found(http.value!, http.detail, method: plainMethod);
    }
    if (browser == null) return http;
    final why = browser.blocked
        ? 'the site blocked the browser check'
        : browser.status == 'no_price'
        ? 'the browser found no current selling price (${browser.evidence ?? 'no price-like text'})'
        : browser.status == 'ambiguous'
        ? 'the browser found several prices that look equally plausible'
        : 'the browser could not read the page'
            '${browser.message == null ? '' : ' (${browser.message})'}';
    final status = browser.httpStatus;
    return FetchOutcome.failed(
      'Could not read a price on ${uri.host}: $why'
      '${status != null && status >= 400 ? ' (HTTP $status)' : ''}. '
      'The plain read also failed: ${http.detail}',
      method: browserMethod,
    );
  }

  static String _money(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2);
}
