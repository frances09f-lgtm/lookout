import 'dart:async';

import 'press_feedback.dart';
import 'expressive.dart';
import '../../update/app_update.dart';

import 'package:flutter/material.dart';

import '../data/agent_repository.dart';
import '../domain/agent.dart';
import '../domain/time_format.dart';
import '../services/checker.dart';
import 'activity_screen.dart';
import 'agent_details_screen.dart';
import 'create_agent_screen.dart';

class HomeScreen extends StatefulWidget {
  final AgentRepository repo;
  final AgentChecker checker;
  final bool isDark;
  final ValueChanged<bool> onToggleTheme;

  static void _noopTheme(bool _) {}

  const HomeScreen({
    super.key,
    required this.repo,
    required this.checker,
    this.isDark = false,
    this.onToggleTheme = _noopTheme,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<Agent> _agents = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) maybePromptUpdate(context);
    });
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final agents = await widget.repo.allAgents();
    if (mounted) {
      setState(() {
        _agents = agents;
        _loading = false;
      });
    }
  }

  bool _staysOnWatchlist(Agent a) => a.status != AgentStatus.completed;

  int _count(AgentStatus s) => _agents
      .where(
        (a) =>
            a.status == s &&
            !(s == AgentStatus.active && a.needsSourceResolution),
      )
      .length;

  Future<void> _createAgent() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CreateAgentScreen(repo: widget.repo)),
    );
    _refresh();
    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task created')),
      );
    }
  }

  Future<void> _openActivity() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ActivityScreen(repo: widget.repo)),
    );
    _refresh();
  }

  Widget _headerIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Container(
      margin: const EdgeInsets.only(left: 8),
      decoration: BoxDecoration(
        color: xPanel(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: xBorder(context)),
      ),
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 20, color: xInkSoft(context)),
      ),
    );
  }

  Widget _statCard({
    required String label,
    required int count,
    required Color dotColor,
    required Color lightTint,
    required Color darkTint,
    required Color lightFg,
    required Color darkFg,
  }) {
    final dark = xIsDark(context);
    final fg = dark ? darkFg : lightFg;
    final tint = dark ? darkTint : lightTint;
    return Container(
      constraints: const BoxConstraints(minWidth: 96),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: xPanel(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: xBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: xInkSoft(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                height: 1.15,
                letterSpacing: -0.5,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = xIsDark(context);
    final needsSource = _agents
        .where((a) => a.status == AgentStatus.active && a.needsSourceResolution)
        .length;
    final visible = _agents.where(_staysOnWatchlist).toList();
    final failedCount = _count(AgentStatus.failed);
    final countSummary = visible.length == _agents.length
        ? '${_agents.length} total'
        : '${visible.length} shown · ${_agents.length} total';

    return Scaffold(
      bottomNavigationBar: XDock(
        selected: 0,
        onSelect: (i) {
          if (i == 1) _openActivity();
        },
        onCreate: _createAgent,
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 132),
                      children: [
                        // Brand header
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: XColors.mintDeep,
                                borderRadius: BorderRadius.circular(13),
                                boxShadow: [
                                  BoxShadow(
                                    color: XColors.mintDeep.withValues(alpha: dark ? 0.35 : 0.22),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.radar_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'Lookout',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                ),
                              ),
                            ),
                            _headerIconButton(
                              onPressed: () =>
                                  widget.onToggleTheme(!widget.isDark),
                              tooltip: widget.isDark
                                  ? 'Switch to light mode'
                                  : 'Switch to dark mode',
                              icon: widget.isDark
                                  ? Icons.wb_sunny_rounded
                                  : Icons.dark_mode_rounded,
                            ),
                            _headerIconButton(
                              onPressed: () => checkUpdateManually(context),
                              tooltip: 'Check for updates',
                              icon: Icons.system_update_alt_rounded,
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),

                        // Hero banner
                        Text(
                          'Your watchlist.',
                          style: theme.textTheme.headlineLarge?.copyWith(
                            fontSize: 32,
                            height: 1.08,
                            letterSpacing: -1.1,
                            fontWeight: FontWeight.w800,
                            color: xInk(context),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Live price monitors and reminders, quiet until triggered.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: xInkSoft(context),
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Summary stat cards
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _statCard(
                              label: 'Active',
                              count: _count(AgentStatus.active),
                              dotColor: dark ? const Color(0xFF34D399) : XColors.mintDeep,
                              lightTint: XColors.mint,
                              darkTint: const Color(0xFF112922),
                              lightFg: XColors.mintDeep,
                              darkFg: const Color(0xFF6EE7B7),
                            ),
                            _statCard(
                              label: 'Paused',
                              count: _count(AgentStatus.paused),
                              dotColor: dark ? const Color(0xFFFBBF24) : XColors.peachDeep,
                              lightTint: XColors.peach,
                              darkTint: const Color(0xFF2B2112),
                              lightFg: XColors.peachDeep,
                              darkFg: const Color(0xFFFCD34D),
                            ),
                            _statCard(
                              label: 'Done',
                              count: _count(AgentStatus.completed),
                              dotColor: dark ? const Color(0xFF818CF8) : XColors.lavenderDeep,
                              lightTint: XColors.lavender,
                              darkTint: const Color(0xFF1E1F3A),
                              lightFg: XColors.lavenderDeep,
                              darkFg: const Color(0xFFC7D2FE),
                            ),
                            if (needsSource > 0)
                              _statCard(
                                label: 'Needs source',
                                count: needsSource,
                                dotColor: dark ? const Color(0xFFFACC15) : XColors.lemonDeep,
                                lightTint: XColors.lemon,
                                darkTint: const Color(0xFF2B2610),
                                lightFg: XColors.lemonDeep,
                                darkFg: const Color(0xFFFDE047),
                              ),
                            if (failedCount > 0)
                              _statCard(
                                label: 'Failed',
                                count: failedCount,
                                dotColor: theme.colorScheme.error,
                                lightTint: theme.colorScheme.errorContainer,
                                darkTint: theme.colorScheme.errorContainer,
                                lightFg: theme.colorScheme.onErrorContainer,
                                darkFg: theme.colorScheme.onErrorContainer,
                              ),
                          ],
                        ),
                        const SizedBox(height: 26),

                        // Section header
                        Row(
                          children: [
                            Expanded(
                              child: xSectionLabel(
                                'Watching now',
                                xMintOnCanvas(context),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                countSummary,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: xInkSoft(context),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Empty state or cards
                        if (visible.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 34,
                            ),
                            decoration: BoxDecoration(
                              color: xPanel(context),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: xBorder(context)),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: xAccentSurface(
                                      context,
                                      XColors.mint,
                                      const Color(0xFF112922),
                                    ),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Icon(
                                    Icons.radar_rounded,
                                    size: 28,
                                    color: xMintOnCanvas(context),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _agents.isEmpty
                                      ? 'No agents yet.'
                                      : 'All caught up.',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: xInk(context),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _agents.isEmpty
                                      ? 'Start with a price to watch or a reminder. Tap + below to set it up.'
                                      : 'Completed watches moved to Activity history. Tap + below to add another.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: xInkSoft(context),
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          ...visible.map(
                            (a) => AgentCard(
                              agent: a,
                              onTap: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AgentDetailsScreen(
                                      repo: widget.repo,
                                      checker: widget.checker,
                                      agentId: a.id!,
                                    ),
                                  ),
                                );
                                _refresh();
                              },
                              onHistory: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ActivityScreen(
                                    repo: widget.repo,
                                    agentId: a.id!,
                                  ),
                                ),
                              ),
                              onRunNow: () async {
                                await widget.checker.checkAgent(a);
                                _refresh();
                              },
                              onPauseResume: () async {
                                await widget.repo.updateAgent(
                                  a.copyWith(
                                    status: a.status == AgentStatus.paused
                                        ? AgentStatus.active
                                        : AgentStatus.paused,
                                  ),
                                );
                                _refresh();
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class AgentCard extends StatelessWidget {
  final Agent agent;
  final VoidCallback onTap;
  final VoidCallback onRunNow;
  final VoidCallback onHistory;
  final VoidCallback onPauseResume;
  const AgentCard({
    super.key,
    required this.agent,
    required this.onTap,
    required this.onRunNow,
    required this.onHistory,
    required this.onPauseResume,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final running = agent.status == AgentStatus.active;
    final paused = agent.status == AgentStatus.paused;
    final toggleable = running || paused;
    final isDark = xIsDark(context);
    final seed = agent.id ?? agent.title.hashCode;
    final pastel = XColors.pastelFor(seed);
    final darkAccent = XColors.darkAccentFor(seed);

    final Color stripeColor;
    final Color badgeBg;
    final Color badgeFg;
    final Color valueColor;

    if (running) {
      stripeColor = isDark ? darkAccent.$2 : pastel.$2;
      badgeBg = isDark ? darkAccent.$1 : pastel.$1;
      badgeFg = isDark ? darkAccent.$2 : pastel.$2;
      valueColor = isDark ? XColors.darkInk : XColors.ink;
    } else if (paused) {
      stripeColor = isDark ? const Color(0xFFFBBF24) : XColors.peachDeep;
      badgeBg = isDark ? const Color(0xFF2B2112) : XColors.peach;
      badgeFg = isDark ? const Color(0xFFFCD34D) : XColors.peachDeep;
      valueColor = xInkSoft(context);
    } else {
      stripeColor = isDark ? XColors.darkBorder : const Color(0xFFCBD5E1);
      badgeBg = xTrack(context);
      badgeFg = xInkSoft(context);
      valueColor = xInkSoft(context);
    }

    final number = agent.currentValue;
    final showPriceRow = agent.type == AgentType.valueWatch && number != null;
    final double? gapRatio = _targetGapRatio(agent);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: xPanel(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: xBorder(context)),
        boxShadow: [
          if (!isDark)
            const BoxShadow(
              color: Color(0x0A0F172A),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: LookoutPressFeedback(
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Crisp left signal bar
                Container(width: 4, color: stripeColor),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top row: icon + title + switch/badge
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: badgeBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    agent.type == AgentType.reminder
                                        ? Icons.alarm_rounded
                                        : Icons.show_chart_rounded,
                                    size: 19,
                                    color: badgeFg,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        agent.displayName,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15.5,
                                          height: 1.25,
                                          letterSpacing: -0.2,
                                          color: xInk(context),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: badgeBg.withValues(
                                            alpha: running ? 1.0 : 0.75,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          agent.targetLabel ??
                                              '${agent.typeLabel} · ${agent.conditionLabel}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: badgeFg,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                                if (toggleable)
                                  xSwitch(
                                    value: running,
                                    accent: pastel.$2,
                                    accentDark: pastel.$2,
                                    onChanged: (_) => onPauseResume(),
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: xTrack(context),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      agent.statusLabel,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: xInkSoft(context),
                                      ),
                                    ),
                                  ),
                              ],
                            ),

                            // Value readout + proximity bar
                            if (showPriceRow) ...[
                              const SizedBox(height: 14),
                              Text(
                                _fmtValue(number),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.9,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: valueColor,
                                ),
                              ),
                              if (gapRatio != null) ...[
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value: gapRatio,
                                    minHeight: 5,
                                    backgroundColor: xTrack(context),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      stripeColor,
                                    ),
                                  ),
                                ),
                              ],
                              if (agent.lastCheckedAt != null) ...[
                                const SizedBox(height: 7),
                                Text(
                                  'last checked ${_fmt(agent.lastCheckedAt!)}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: xInkSoft(context),
                                  ),
                                ),
                              ],
                            ] else if (agent.lastCheckedAt != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                'Last checked ${_fmt(agent.lastCheckedAt!)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: xInkSoft(context),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      // Subtle hairline footer action row
                      Divider(height: 1, color: xBorder(context)),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Wrap(
                          spacing: 4,
                          children: [
                            TextButton.icon(
                              onPressed: agent.status == AgentStatus.completed
                                  ? null
                                  : onRunNow,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor:
                                    running ? badgeFg : xInk(context),
                                disabledForegroundColor: xInkSoft(context),
                              ),
                              icon: const Icon(Icons.play_arrow_rounded, size: 17),
                              label: const Text('Run now'),
                            ),
                            TextButton.icon(
                              onPressed: onHistory,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: xInkSoft(context),
                              ),
                              icon: const Icon(Icons.history_rounded, size: 16),
                              label: const Text('History'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Rough 0..1 proximity bar showing how close currentValue is to target.
  static double? _targetGapRatio(Agent a) {
    final cur = a.currentValue;
    if (a.type != AgentType.valueWatch || cur == null || a.target <= 0 || cur <= 0) {
      return null;
    }
    if (a.condition == WatchCondition.lessThan) {
      if (cur <= a.target) return 1.0;
      return (a.target / cur).clamp(0.08, 0.98);
    }
    if (a.condition == WatchCondition.greaterThan) {
      if (cur >= a.target) return 1.0;
      return (cur / a.target).clamp(0.08, 0.98);
    }
    return null;
  }

  /// Thousands-grouped, at most 2 decimals: 80199.0223364612 -> 80,199.02.
  static String _fmtValue(double v) {
    final neg = v < 0;
    final abs = v.abs();
    final text =
        abs == abs.roundToDouble() ? '${abs.toInt()}' : abs.toStringAsFixed(2);
    final dot = text.indexOf('.');
    final intPart = dot < 0 ? text : text.substring(0, dot);
    final grouped = intPart.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'),
      (m) => '${m[1]},',
    );
    return '${neg ? '-' : ''}$grouped${dot < 0 ? '' : text.substring(dot)}';
  }

  static String _fmt(DateTime t) => fmtAppTime(t);
}
