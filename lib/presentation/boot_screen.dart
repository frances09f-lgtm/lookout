import 'package:flutter/material.dart';

import 'expressive.dart';

/// Shown while startup steps run. The first frame always renders: a slow
/// or stuck startup step can no longer leave the native splash up forever.
class LookoutBootScreen extends StatelessWidget {
  final String step;

  const LookoutBootScreen({super.key, required this.step});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: XColors.mintDeep,
                borderRadius: BorderRadius.circular(19),
                boxShadow: [
                  BoxShadow(
                    color: XColors.mintDeep.withValues(alpha: 0.25),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(
                Icons.radar_rounded,
                color: Colors.white,
                size: 30,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Lookout',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.7,
              ),
            ),
            const SizedBox(height: 20),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(height: 14),
            Text(
              step,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: xInkSoft(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown when a startup step actually failed: the exact step and the
/// redacted reason, selectable so it can be copied or screenshotted.
class LookoutBootErrorScreen extends StatelessWidget {
  final String step;
  final Object error;
  final VoidCallback onRetry;

  const LookoutBootErrorScreen({
    super.key,
    required this.step,
    required this.error,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final red = theme.colorScheme.error;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.error_outline_rounded, color: red, size: 28),
              ),
              const SizedBox(height: 18),
              Text(
                'Lookout could not start',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Startup failed while $step.',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: red,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: xPanel(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: xBorder(context)),
                ),
                child: SelectableText(
                  _redactDiagnostic('$error'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    color: xInk(context),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: xAccentSurface(
                    context,
                    XColors.sky,
                    const Color(0xFF0F2536),
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Your watches and history are still on this phone. Do not '
                  'uninstall the app or clear its data - that would delete '
                  'them. A screenshot of this screen tells us exactly what '
                  'went wrong.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: xInk(context),
                    height: 1.4,
                  ),
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onRetry,
                  child: const Text('Try again'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Redacts links and file paths from a diagnostic string before it is
/// shown: an error may contain a watched URL or a storage path, and a
/// screenshot of the screen must never leak those.
String _redactDiagnostic(String raw) {
  var out = raw.replaceAll(RegExp(r'https?://\S+'), '<link>');
  out = out.replaceAll(
    RegExp(r'(/[A-Za-z0-9_.-]+){2,}[A-Za-z0-9_/.-]*'),
    '<path>',
  );
  return out.length > 300 ? '${out.substring(0, 300)}...' : out;
}
