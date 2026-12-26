/// Shared "one card per check cycle" history model and card.
///
/// Used by both the dedicated history screen and the task detail screen's
/// inline history so every surface groups the same way. A check cycle's log
/// lines all share one exact timestamp (the checker passes a single `at` to
/// every logActivity call of a cycle), so identical timestamps define a cycle.
import 'package:flutter/material.dart';

import '../domain/activity.dart';
import '../domain/time_format.dart';
import 'expressive.dart';

List<HistoryCycle> groupHistoryCycles(List<ActivityEntry> items) {
  final byStamp = <int, List<ActivityEntry>>{};
  for (final e in items) {
    byStamp.putIfAbsent(e.timestamp.millisecondsSinceEpoch, () => []).add(e);
  }
  return [
    for (final entries in byStamp.values)
      HistoryCycle(
        entries: entries..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0)),
      ),
  ];
}

String fmtHistoryTime(DateTime t) => fmtAppTime(t);

enum CycleState { updated, noResult, failed, notMet, met }

class HistoryCycle {
  final List<ActivityEntry> entries;
  HistoryCycle({required this.entries});

  DateTime get at => entries.first.timestamp;

  bool _has(String prefix) => entries.any((e) => e.message.startsWith(prefix));

  bool get _isCreation =>
      entries.length == 1 && entries.first.message == 'Task created';

  static const _checkMarkers = [
    'Started check',
    'Fetched data',
    'Clock checked',
    'Manual value checked',
    'Unable to check',
    'Condition met',
    'Condition not met',
  ];

  CycleState get state {
    if (!_checkMarkers.any(_has)) return CycleState.updated;
    if (_has('Unable to check')) return CycleState.failed;
    if (_has('Condition met')) return CycleState.met;
    if (_has('Condition not met')) return CycleState.notMet;
    return CycleState.noResult;
  }

  bool get looksInterrupted =>
      state == CycleState.noResult &&
      _has('Started check') &&
      DateTime.now().difference(at).inMinutes > 2;

  String get title {
    if (_isCreation) return 'Task created';
    return switch (state) {
      CycleState.updated => 'Task updated',
      CycleState.failed => 'Unable to check',
      CycleState.met => 'Condition met',
      CycleState.notMet => 'Condition not met',
      CycleState.noResult => 'Started check',
    };
  }

  String get badge {
    if (_isCreation) return 'Created';
    return switch (state) {
      CycleState.updated => 'Saved',
      CycleState.failed => 'Failed',
      CycleState.met => 'Done',
      CycleState.notMet => 'Not yet',
      CycleState.noResult => 'No result',
    };
  }

  (Color, Color) get colors => switch (state) {
        CycleState.updated => (XColors.sky, XColors.skyDeep),
        CycleState.failed => (XColors.peach, XColors.peachDeep),
        CycleState.met => (XColors.mint, XColors.mintDeep),
        CycleState.notMet => (XColors.sky, XColors.skyDeep),
        CycleState.noResult => (XColors.lavender, XColors.lavenderDeep),
      };

  (Color, Color) get darkColors => switch (state) {
        CycleState.updated => (const Color(0xFF0F2536), const Color(0xFF38BDF8)),
        CycleState.failed => (const Color(0xFF2B2112), const Color(0xFFFBBF24)),
        CycleState.met => (const Color(0xFF112922), const Color(0xFF34D399)),
        CycleState.notMet => (const Color(0xFF0F2536), const Color(0xFF38BDF8)),
        CycleState.noResult => (const Color(0xFF1E1F3A), const Color(0xFF818CF8)),
      };

  IconData get icon {
    if (_isCreation) return Icons.add_circle_outline_rounded;
    return switch (state) {
      CycleState.updated => Icons.edit_outlined,
      CycleState.failed => Icons.warning_amber_rounded,
      CycleState.met => Icons.check_circle_outline_rounded,
      CycleState.notMet => Icons.check_rounded,
      CycleState.noResult => Icons.bolt_rounded,
    };
  }

  List<CycleStep> get steps {
    final out = <CycleStep>[];
    for (final e in entries) {
      final m = e.message;
      if (m == 'Condition met' || m == 'Condition not met') continue;
      if (m == 'Task created') continue;
      if (m == 'Started check' && state == CycleState.noResult) continue;
      if (m.startsWith('Unable to check: ')) {
        out.add(
          CycleStep(m.substring('Unable to check: '.length), CycleStepKind.value),
        );
      } else if (m.startsWith('Next check due') ||
          m.startsWith('Next check scheduled')) {
        out.add(CycleStep(m, CycleStepKind.next));
      } else if (m.startsWith('Read retry due') ||
          m.startsWith('Read retry scheduled')) {
        out.add(CycleStep(m, CycleStepKind.retry));
      } else if (m.startsWith('Fetched data') ||
          m.startsWith('Clock checked') ||
          m.startsWith('Manual value checked')) {
        out.add(CycleStep(m, CycleStepKind.value));
      } else {
        out.add(CycleStep(m, CycleStepKind.normal));
      }
    }
    if (state == CycleState.noResult && out.isEmpty) {
      out.add(
        const CycleStep('No result recorded for this cycle', CycleStepKind.normal),
      );
    }
    return out;
  }
}

enum CycleStepKind { normal, value, next, retry }

class CycleStep {
  final String text;
  final CycleStepKind kind;
  const CycleStep(this.text, this.kind);
}

class CycleCard extends StatelessWidget {
  final HistoryCycle cycle;
  const CycleCard({super.key, required this.cycle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = xIsDark(context);
    final (tint, accent) = dark ? cycle.darkColors : cycle.colors;
    final nextColor = dark ? const Color(0xFF38BDF8) : XColors.skyDeep;
    final retryColor = dark ? const Color(0xFFFBBF24) : XColors.peachDeep;
    final isNoResult = cycle.state == CycleState.noResult;
    final badgeBg = isNoResult ? xTrack(context) : tint;
    final badgeFg = isNoResult ? xInkSoft(context) : accent;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
      decoration: BoxDecoration(
        color: xPanel(context),
        border: Border.all(color: xBorder(context)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(cycle.icon, size: 18, color: accent),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cycle.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: xInk(context),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      fmtHistoryTime(cycle.at),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: xInkSoft(context),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  cycle.badge.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: xBorder(context)),
          const SizedBox(height: 9),
          for (final step in cycle.steps)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: switch (step.kind) {
                          CycleStepKind.value => accent,
                          CycleStepKind.next => nextColor,
                          CycleStepKind.retry => retryColor,
                          CycleStepKind.normal => xInkSoft(context),
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      step.text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        height: 1.38,
                        color: switch (step.kind) {
                          CycleStepKind.value => xInk(context),
                          CycleStepKind.next => nextColor,
                          CycleStepKind.retry => retryColor,
                          CycleStepKind.normal => xInkSoft(context),
                        },
                        fontWeight: switch (step.kind) {
                          CycleStepKind.value => FontWeight.w600,
                          CycleStepKind.next => FontWeight.w700,
                          CycleStepKind.retry => FontWeight.w700,
                          CycleStepKind.normal => FontWeight.w400,
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
