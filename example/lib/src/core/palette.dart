import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

/// Colors of the app shell, plus the matching chart theme.
class Palette {
  const Palette._({
    required this.isDark,
    required this.chartTheme,
    required this.page,
    required this.card,
    required this.surface,
    required this.border,
    required this.fg,
    required this.muted,
  });

  // Shared instances: a new chart theme would make every chart drop its
  // cached drawing and repaint its history.
  static final Palette dark = Palette._(
    isDark: true,
    chartTheme: FintechChartTheme.charcoalDark(),
    page: const Color(0xFF000000),
    card: const Color(0xFF171717),
    surface: const Color(0xFF242424),
    border: const Color(0xFF2E2E2E),
    fg: const Color(0xFFEEEEEE),
    muted: const Color(0xFF9CA3AF),
  );

  static final Palette light = Palette._(
    isDark: false,
    chartTheme: FintechChartTheme.light(),
    page: const Color(0xFFF1F5F9),
    card: const Color(0xFFFFFFFF),
    surface: const Color(0xFFF1F5F9),
    border: const Color(0xFFD5DCE6),
    fg: const Color(0xFF0F172A),
    muted: const Color(0xFF64748B),
  );

  final bool isDark;
  final FintechChartTheme chartTheme;
  final Color page;
  final Color card;
  final Color surface;
  final Color border;
  final Color fg;
  final Color muted;

  Color get accent => const Color(0xFF38BDF8);
  Color get bull => const Color(0xFF0B9981);
  Color get bear => const Color(0xFFF23645);
  Color get amber => const Color(0xFFF59E0B);
  Color get violet => const Color(0xFFA855F7);

  static Palette of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaletteScope>()!.palette;
}

/// Provides a [Palette]; only a theme switch rebuilds the widgets using it.
class PaletteScope extends InheritedWidget {
  const PaletteScope({super.key, required this.palette, required super.child});

  final Palette palette;

  @override
  bool updateShouldNotify(PaletteScope oldWidget) =>
      palette != oldWidget.palette;
}
