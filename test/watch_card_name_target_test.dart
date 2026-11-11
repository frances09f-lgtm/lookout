import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lookout/domain/agent.dart';
import 'package:lookout/presentation/home_screen.dart';
import 'package:lookout/presentation/theme.dart';
import 'test_fonts.dart';

Agent _watch({
  int id = 1,
  required String title,
  String originalPrompt = 'p',
  WatchCondition condition = WatchCondition.lessThan,
  required double target,
  double? currentValue,
  String? sourceIdentity,
}) => Agent(
  id: id,
  title: title,
  originalPrompt: originalPrompt,
  type: AgentType.valueWatch,
  status: AgentStatus.active,
  createdAt: DateTime(2026, 11, 11),
  checkInterval: const Duration(minutes: 30),
  condition: condition,
  target: target,
  currentValue: currentValue,
  lastCheckedAt: DateTime(2026, 11, 11, 15, 3),
  sourceIdentity: sourceIdentity,
);

void main() {
  group('displayName', () {
    test('strips command and drops-below condition', () {
      final a = _watch(
        title:
            'Tell me when Vivo X300 FE 5G (Moonlight Titanium, 12GB RAM, 256GB Storage) drops below ₹70000',
        target: 80000,
      );
      expect(
        a.displayName,
        'Vivo X300 FE 5G (Moonlight Titanium, 12GB RAM, 256GB Storage)',
      );
    });

    test('strips becomes-cheaper condition', () {
      final a = _watch(
        title:
            'Tell me when iPhone 17 Pro Max 256GB: Deep Blue becomes cheaper than ₹60,000',
        target: 69999,
      );
      expect(a.displayName, 'iPhone 17 Pro Max 256GB: Deep Blue');
    });

    test('strips urls and watch command', () {
      final a = _watch(
        title: 'Watch https://www.amazon.in/dp/B0XYZ Poco Buds X6 below 2000',
        target: 2000,
      );
      expect(a.displayName, 'Poco Buds X6');
    });

    test('strips rises-above condition', () {
      final a = _watch(
        title: 'Tell me when crude oil rises above \$150',
        condition: WatchCondition.greaterThan,
        target: 150,
      );
      expect(a.displayName, 'crude oil');
    });

    test('handles truncated titles without a condition phrase', () {
      // Parser caps titles at 60 chars; a long product name can lose the
      // condition entirely. The name must still come through.
      final a = _watch(
        title: 'Tell me when a very long product name that just keeps going...',
        target: 5,
      );
      expect(a.displayName, 'a very long product name that just keeps going');
    });

    test('falls back to the full title when nothing useful remains', () {
      final a = _watch(title: 'Tell me when below 5', target: 5);
      expect(a.displayName, a.title);
    });

    test('reminders keep their full title', () {
      final r = Agent(
        title: 'Remind me to call mom',
        originalPrompt: 'p',
        type: AgentType.reminder,
        status: AgentStatus.active,
        createdAt: DateTime(2026, 11, 11),
        checkInterval: const Duration(minutes: 30),
        condition: WatchCondition.remindAt,
        target: 0,
      );
      expect(r.displayName, 'Remind me to call mom');
    });

    test('text watches keep their full title', () {
      final a = _watch(
        title: 'Tell me when this page contains "back in stock"',
        target: .5,
        sourceIdentity: '{"kind":"textPresence","phrase":"back in stock"}',
      );
      expect(a.displayName, a.title);
    });
  });

  group('targetLabel', () {
    test('shows the live stored target, not the frozen title number', () {
      final a = _watch(
        title: 'Tell me when Vivo X300 FE drops below ₹70000',
        target: 80000,
      );
      expect(a.targetLabel, 'Target: below ₹80,000');
    });

    test('shows direction and unit for greater-than with dollars', () {
      final a = _watch(
        title: 'Tell me when crude oil rises above \$150',
        condition: WatchCondition.greaterThan,
        target: 150,
      );
      expect(a.targetLabel, 'Target: above \$150');
    });

    test('no unit in the prompt means a bare number', () {
      final a = _watch(
        title: 'Tell me when my weight drops below 70',
        target: 70,
      );
      expect(a.targetLabel, 'Target: below 70');
    });

    test('reminders and text watches have no target label', () {
      final r = Agent(
        title: 'Remind me to call mom',
        originalPrompt: 'p',
        type: AgentType.reminder,
        status: AgentStatus.active,
        createdAt: DateTime(2026, 11, 11),
        checkInterval: const Duration(minutes: 30),
        condition: WatchCondition.remindAt,
        target: 0,
      );
      expect(r.targetLabel, isNull);
      final t = _watch(
        title: 'Tell me when this page contains "back in stock"',
        target: .5,
        sourceIdentity: '{"kind":"textPresence","phrase":"back in stock"}',
      );
      expect(t.targetLabel, isNull);
    });
  });

  testWidgets('cards show product name and live target', (t) async {
    await t.runAsync(() async {
      await Directory('/tmp/lookout-shots').create(recursive: true);
      await loadTestFonts();
    });
    // Mirrors the user's actual dark-mode screenshot: the title sentences
    // carry the creation-time targets (70000 / 60,000) while the stored
    // targets read 80000 / 69999 on the card subtitles. Cards must show
    // the name plus the live stored target.
    final vivo = _watch(
      id: 1,
      title: 'Tell me when Vivo X300 FE drops below ₹70000',
      target: 80000,
      currentValue: 94999,
    );
    final iphone = _watch(
      id: 2,
      title: 'Tell me when iphone 15 128gb becomes cheaper than ₹60,000',
      target: 69999,
      currentValue: 69999,
    );
    await t.binding.setSurfaceSize(const Size(390, 760));
    final key = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        theme: LookoutTheme.dark(),
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  AgentCard(
                    agent: vivo,
                    onTap: () {},
                    onRunNow: () {},
                    onHistory: () {},
                    onPauseResume: () {},
                  ),
                  AgentCard(
                    agent: iphone,
                    onTap: () {},
                    onRunNow: () {},
                    onHistory: () {},
                    onPauseResume: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Tell me when'), findsNothing);
    expect(find.text('Vivo X300 FE'), findsOneWidget);
    expect(find.text('iphone 15 128gb'), findsOneWidget);
    expect(find.text('Target: below ₹80,000'), findsOneWidget);
    expect(find.text('Target: below ₹69,999'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.runAsync(() async {
      final im =
          await (key.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage();
      final d = await im.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '/tmp/lookout-shots/name-target-preview-dark.png',
      ).writeAsBytes(d!.buffer.asUint8List());
    });
  });
}
