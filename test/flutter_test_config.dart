import 'dart:async';

import 'package:lookout/services/source_discovery.dart';

/// Recorded source pages in test/fixtures carry the date they were read (29 Oct
/// 2026). The app rightly refuses a quote page whose date is not today, so the
/// test clock is pinned to that recording day. Production keeps the device clock.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  discoveryClock = () => DateTime(2026, 10, 29, 18);
  await testMain();
}
