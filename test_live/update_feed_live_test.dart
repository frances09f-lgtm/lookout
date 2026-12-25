import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:lookout/update/app_update.dart';

/// Live network check of the published update feed. It lives in test_live/ on
/// purpose: the deterministic suite must not fail because a page is down or the
/// feed has been bumped to a newer version.
void main() {
  test('LIVE: the published update feed is reachable and well formed', () async {
    final res = await http.get(Uri.parse(kUpdateFeedUrl));
    expect(res.statusCode, 200);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final entry = body[kFeedKey];
    expect(entry, isA<Map>());
    final version = (entry as Map)['version'] as String? ?? '';
    final apk = entry['apk'] as String? ?? '';
    expect(version, isNotEmpty);
    expect(RegExp(r'^v?[0-9]+\.[0-9]+\.[0-9]+$').hasMatch(version), isTrue,
        reason: 'feed version "$version" is not a version number');
    expect(apk, startsWith('https://'));
  });
}
