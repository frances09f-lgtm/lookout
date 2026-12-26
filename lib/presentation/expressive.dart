import 'package:flutter/material.dart';

/// Lookout's crisp modern signal palette: cool porcelain light canvas,
/// midnight slate dark mode, hairline surfaces, and high-contrast emerald,
/// indigo, sapphire, amber, and gold accents.
class XColors {
  // Light canvas & ink
  static const bg = Color(0xFFF4F6F9);
  static const ink = Color(0xFF0F172A);
  static const inkSoft = Color(0xFF526075);

  // Signal accent pairs (soft tint, deep readable accent)
  static const mint = Color(0xFFDCFCE7);
  static const mintDeep = Color(0xFF047857);
  static const lavender = Color(0xFFE0E7FF);
  static const lavenderDeep = Color(0xFF4338CA);
  static const peach = Color(0xFFFEF3C7);
  static const peachDeep = Color(0xFFB45309);
  static const sky = Color(0xFFE0F2FE);
  static const skyDeep = Color(0xFF0369A1);
  static const lemon = Color(0xFFFEF9C3);
  static const lemonDeep = Color(0xFFA16207);
  static const white = Colors.white;

  // Dark surfaces & accents
  static const darkBg = Color(0xFF0B1017);
  static const darkPanel = Color(0xFF131A24);
  static const darkPanelAlt = Color(0xFF1B2432);
  static const darkBorder = Color(0xFF232F40);
  static const darkInk = Color(0xFFF1F5F9);
  static const darkInkSoft = Color(0xFF94A3B8);

  // Light borders & tracks
  static const lightBorder = Color(0xFFE2E7EF);
  static const lightTrack = Color(0xFFE8EDF4);

  /// Accent pairs cycled across watch cards so watches stay visually distinct.
  static const List<(Color, Color)> cardPastels = [
    (mint, mintDeep),
    (lavender, lavenderDeep),
    (sky, skyDeep),
    (peach, peachDeep),
  ];

  /// Brighter accents calibrated for dark panels.
  static const List<(Color, Color)> cardDarkAccents = [
    (Color(0xFF112922), Color(0xFF34D399)),
    (Color(0xFF1E1F3A), Color(0xFF818CF8)),
    (Color(0xFF0F2536), Color(0xFF38BDF8)),
    (Color(0xFF2B2112), Color(0xFFFBBF24)),
  ];

  static (Color, Color) pastelFor(int seed) =>
      cardPastels[seed.abs() % cardPastels.length];

  static (Color, Color) darkAccentFor(int seed) =>
      cardDarkAccents[seed.abs() % cardDarkAccents.length];
}

bool xIsDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color xInk(BuildContext context) =>
    xIsDark(context) ? XColors.darkInk : XColors.ink;

Color xInkSoft(BuildContext context) =>
    xIsDark(context) ? XColors.darkInkSoft : XColors.inkSoft;

Color xPanel(BuildContext context) =>
    xIsDark(context) ? XColors.darkPanel : XColors.white;

Color xPanelAlt(BuildContext context) =>
    xIsDark(context) ? XColors.darkPanelAlt : const Color(0xFFF8FAFC);

Color xBorder(BuildContext context) =>
    xIsDark(context) ? XColors.darkBorder : XColors.lightBorder;

Color xTrack(BuildContext context) =>
    xIsDark(context) ? XColors.darkPanelAlt : XColors.lightTrack;

Color xMintOnCanvas(BuildContext context) =>
    xIsDark(context) ? const Color(0xFF34D399) : XColors.mintDeep;

Color xAccentSurface(BuildContext context, Color lightTint, Color darkTint) =>
    xIsDark(context) ? darkTint : lightTint;

/// Crisp accent switch used across cards and toggle tiles.
Widget xSwitch({
  required bool value,
  required Color accent,
  required ValueChanged<bool> onChanged,
  Color? accentDark,
}) {
  return Transform.scale(
    scale: 1.05,
    child: Builder(
      builder: (context) => Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: Colors.white,
        activeTrackColor:
            xIsDark(context) && accentDark != null ? accentDark : accent,
        inactiveThumbColor: xInkSoft(context),
        inactiveTrackColor: xTrack(context),
        trackOutlineColor: WidgetStatePropertyAll(
          value ? Colors.transparent : xBorder(context),
        ),
      ),
    ),
  );
}

/// Small uppercase section label with crisp tracking.
Widget xSectionLabel(String text, Color color) => Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.4,
        color: color,
      ),
    );

/// Clean bordered card tile with leading icon badge, label, subtitle, and switch.
class XToggleTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color bg;
  final Color accent;
  final bool value;
  final ValueChanged<bool> onChanged;

  const XToggleTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.bg,
    required this.accent,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final dark = xIsDark(context);
    final activeBg = dark ? Color.alphaBlend(accent.withValues(alpha: 0.16), XColors.darkPanel) : bg.withValues(alpha: 0.65);
    final activeBorder = dark ? accent.withValues(alpha: 0.45) : accent.withValues(alpha: 0.30);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: value ? activeBg : xPanel(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: value ? activeBorder : xBorder(context)),
      ),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: value ? accent : xTrack(context),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              size: 20,
              color: value ? Colors.white : xInkSoft(context),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: xInk(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: xInkSoft(context),
                  ),
                ),
              ],
            ),
          ),
          xSwitch(
            value: value,
            accent: accent,
            accentDark: accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// Detached pill dock bottom navigation with hairline border and emerald + button.
class XDock extends StatelessWidget {
  final int selected;
  final void Function(int index) onSelect;
  final VoidCallback onCreate;

  const XDock({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context) {
    final dark = xIsDark(context);
    Widget item(int i, IconData icon, String label, String tooltip) {
      final sel = i == selected;
      final activeBg = dark ? XColors.darkInk : XColors.ink;
      final activeFg = dark ? XColors.ink : Colors.white;
      return Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => onSelect(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.symmetric(
              horizontal: sel ? 12 : 10,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: sel ? activeBg : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: sel ? activeFg : xInkSoft(context),
                ),
                if (sel) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: activeFg,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF151D28) : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: xBorder(context)),
            boxShadow: [
              BoxShadow(
                color: dark
                    ? const Color(0x66000000)
                    : const Color(0x180F172A),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: item(0, Icons.radar_rounded, 'Watches', 'Your watches'),
                    ),
                    const SizedBox(width: 2),
                    item(1, Icons.history_rounded, 'Activity', 'Task histories'),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: 'Create Agent',
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onCreate,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: XColors.mintDeep,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
