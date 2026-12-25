/// Reads a page the way a phone browser reads it.
///
/// Lookout's plain HTTP reader gets blocked or served a JavaScript-only shell
/// on many store pages. This plugin loads the page in a real Android WebView -
/// the page's own scripts run, cookies and redirects behave as they do for a
/// person - then evaluates the price extractor the caller supplies and returns
/// its JSON result.
///
/// It is a Flutter plugin (not an app-module class) on purpose: background
/// checks run in a separate Flutter engine (WorkManager and the exact-alarm
/// engine), and only a registered plugin is reachable from those engines.
library;

import 'dart:async';

import 'package:flutter/services.dart';

/// One page read, as the extractor described it.
///
/// [status] is one of:
///  - `ok`        a price was read ([price] is set)
///  - `blocked`   the site showed a bot wall or captcha; no price was read
///  - `no_price`  the page has no current selling price (MRP-only, EMI-only)
///  - `ambiguous` several very different prices looked equally plausible
///  - `error`     the page could not be loaded or read
///  - `timeout`   the page did not settle in time
class PageRead {
  final String status;
  final double? price;
  final String? currency;
  final String? evidence;
  final bool blocked;
  final String? blockedReason;
  final bool outOfStock;
  final String? html;
  final bool htmlTruncated;
  final String? finalUrl;
  final int? httpStatus;
  final String? title;
  final String? message;
  final String? code;

  const PageRead({
    required this.status,
    this.price,
    this.currency,
    this.evidence,
    this.blocked = false,
    this.blockedReason,
    this.outOfStock = false,
    this.html,
    this.htmlTruncated = false,
    this.finalUrl,
    this.httpStatus,
    this.title,
    this.message,
    this.code,
  });

  bool get hasPrice => status == 'ok' && price != null && price! > 0;

  factory PageRead.fromMap(Map<Object?, Object?> map) {
    double? number(Object? v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v);
      return null;
    }

    return PageRead(
      status: (map['status'] as String?) ?? 'error',
      price: number(map['price']),
      currency: map['currency'] as String?,
      evidence: map['evidence'] as String?,
      blocked: map['blocked'] == true,
      blockedReason: map['blockedReason'] as String?,
      outOfStock: map['outOfStock'] == true,
      html: map['html'] as String?,
      htmlTruncated: map['htmlTruncated'] == true,
      finalUrl: map['finalUrl'] as String?,
      httpStatus: (map['httpStatus'] as num?)?.toInt(),
      title: map['title'] as String?,
      message: map['message'] as String?,
      code: map['code'] as String?,
    );
  }

  factory PageRead.failed(String status, {String? message, String? code}) =>
      PageRead(status: status, message: message, code: code);

  @override
  String toString() =>
      'PageRead($status, price: $price, currency: $currency, '
      'evidence: $evidence${blocked ? ', blocked: $blockedReason' : ''})';
}

/// The Android side of the reader. Never throws.
class LookoutWebReader {
  static const MethodChannel channel = MethodChannel('lookout/webreader');

  /// How long the native side may spend loading and reading one page.
  static const Duration defaultTimeout = Duration(seconds: 18);

  /// Reads [url] with [extractorJs] evaluated in the loaded page.
  ///
  /// Returns null when the platform side is not available at all (host tests,
  /// an unsupported platform): the caller then falls back to a plain HTTP
  /// read instead of pretending the page was read.
  static Future<PageRead?> read(
    String url, {
    required String extractorJs,
    Duration timeout = defaultTimeout,
  }) async {
    try {
      final raw = await channel
          .invokeMethod<Map<Object?, Object?>>('read', <String, Object?>{
            'url': url,
            'js': extractorJs,
            'timeoutMs': timeout.inMilliseconds,
          })
          .timeout(timeout + const Duration(seconds: 8));
      if (raw == null) {
        return PageRead.failed(
          'error',
          code: 'empty_result',
          message: 'The page reader returned nothing',
        );
      }
      return PageRead.fromMap(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      return PageRead.failed(
        e.code == 'timeout' ? 'timeout' : 'error',
        code: e.code,
        message: e.message,
      );
    } on TimeoutException {
      return PageRead.failed(
        'timeout',
        code: 'timeout',
        message: 'The page did not settle in time',
      );
    } catch (e) {
      return PageRead.failed('error', code: 'channel_failed', message: '$e');
    }
  }
}
