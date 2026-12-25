/// The WebView-based page reader Lookout's checks use.
///
/// Many store pages refuse a plain HTTP client (Flipkart answers 403, Amazon
/// answers a robot check, BookMyShow draws its prices with JavaScript). The
/// reader loads the page in a real Android WebView - the page's own scripts
/// run, cookies and redirects behave as they do for a person - then evaluates
/// the price extractor in [priceExtractorJs] and returns what it found.
///
/// It is the primary reader for checks; the plain HTTP read in page_fetch.dart
/// stays as the fallback for when the WebView cannot read a page at all.
library;

import 'package:lookout_webreader/lookout_webreader.dart';

import 'price_extract_js.dart';
import 'source_discovery.dart';

/// Reads a page in the app's WebView and returns the extractor's verdict.
///
/// Returns null when no browser is available (host tests, an unsupported
/// platform, a WebView that could not start), which tells the caller to use
/// the plain HTTP reader instead of pretending the page was read.
class BrowserPageReader {
  static const Duration defaultTimeout = Duration(seconds: 18);

  /// Test seam: widget tests substitute a fake so no platform channel is
  /// needed. Always null in production.
  static Future<PageRead?> Function(String url)? debugRead;

  static Future<PageRead?> read(
    String url, {
    Duration timeout = defaultTimeout,
  }) async {
    final fake = debugRead;
    if (fake != null) return fake(url);
    final uri = Uri.tryParse(url);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty) {
      return null;
    }
    return LookoutWebReader.read(
      url,
      extractorJs: priceExtractorJs,
      timeout: timeout,
    );
  }
}

/// A [DiscoveryPageReader] that reads the page the way a browser renders it.
///
/// It keeps the same address guard as the HTTP reader (public HTTPS only, no
/// user info, no odd ports): the browser must not become a way around it.
class BrowserDiscoveryPageReader implements DiscoveryPageReader {
  const BrowserDiscoveryPageReader();

  @override
  Future<ProductPage> read(Uri url) async {
    if (!SourceCandidateValidator.publicHttps(url)) {
      throw const DiscoveryUnavailable('Unsupported source address.');
    }
    final page = await BrowserPageReader.read(url.toString());
    if (page == null ||
        page.blocked ||
        page.html == null ||
        page.html!.isEmpty) {
      // No browser, a bot wall, or no rendered document: the plain reader may
      // still get a usable body (for example a JSON or text endpoint).
      return const HttpDiscoveryPageReader().read(url);
    }
    final finalUrl = Uri.tryParse(page.finalUrl ?? url.toString()) ?? url;
    return ProductPage(
      finalUrl,
      page.httpStatus ?? 200,
      page.html!,
    );
  }
}
