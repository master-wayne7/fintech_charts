import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../core/select.dart';
import '../data/market_catalog.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';
import '../widgets/line_icon.dart';

/// Desktop toolbar row: ranges and timeframes, then chart options.
class ChartToolbar extends StatelessWidget {
  const ChartToolbar({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      height: 30,
      decoration: BoxDecoration(
        color: p.card,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) => Row(
          children: <Widget>[
            const Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: _RangesAndTimeframes(),
              ),
            ),
            // Scrolls when too narrow, always leaving room for the ranges.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.max(0, box.maxWidth - 110),
              ),
              child: const SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: _ChartOptions(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RangesAndTimeframes extends StatelessWidget {
  const _RangesAndTimeframes();

  static const List<Timeframe> _timeframes = <Timeframe>[
    Timeframe.m1,
    Timeframe(2, TimeframeUnit.minute),
    Timeframe(3, TimeframeUnit.minute),
    Timeframe.m5,
    Timeframe(10, TimeframeUnit.minute),
    Timeframe.m15,
  ];

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final p = Palette.of(context);
    Widget option(String key, String label, bool active, VoidCallback onTap) =>
        GlyphButton(
          label,
          key: ValueKey<String>(key),
          size: 11.5,
          color: active ? p.fg : p.muted,
          weight: active ? FontWeight.w700 : FontWeight.w500,
          onTap: onTap,
        );
    return Select(
      listenable: Listenable.merge(<Listenable>[s, s.chart, ws.ui]),
      select: () => (s.range, s.chart.timeframe, ws.ui.customTimeframeOpen),
      builder: (BuildContext context, value) {
        final (range, timeframe, customOpen) = value;
        return Row(
          children: <Widget>[
            for (final r in chartRanges)
              option('range_$r', r, range == r, () => ws.applyRange(r)),
            Container(
              width: 1,
              height: 12,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: p.border,
            ),
            for (final tf in _timeframes)
              option(
                'tf_${tf.label}',
                tf.label,
                timeframe == tf,
                () => ws.setTimeframe(tf),
              ),
            GlyphButton(
              '+ ▾',
              key: const ValueKey<String>('tf_custom_toggle'),
              size: 11,
              color: customOpen ? p.accent : p.muted,
              onTap: () =>
                  ws.ui.update(() => ws.ui.customTimeframeOpen = !customOpen),
            ),
          ],
        );
      },
    );
  }
}

class _ChartOptions extends StatelessWidget {
  const _ChartOptions();

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final ui = ws.ui;
    final chart = s.chart;
    final p = Palette.of(context);
    return Select(
      listenable: Listenable.merge(<Listenable>[
        chart,
        ui,
        s.compare,
        s.replay,
      ]),
      select: () => (
        panel: ui.panel,
        comparing: s.compare.series.isNotEmpty,
        replaying: s.replay.isActive,
        profile: chart.config.showVolumeProfile,
        scale: chart.priceScaleMode,
        log: chart.isLogScale,
        inverted: chart.invertedScale,
        type: chart.chartType,
      ),
      builder: (BuildContext context, state) {
        Color lit(bool on, Color off) => on ? p.accent : off;
        const tight = EdgeInsets.symmetric(horizontal: 5);
        return Row(
          children: <Widget>[
            IconTap(
              AppIcon.compare,
              label: 'Compare',
              key: const ValueKey<String>('tray_compare'),
              color: lit(
                state.comparing || state.panel == WorkspacePanel.compare,
                p.fg,
              ),
              onTap: () => ui.togglePanel(WorkspacePanel.compare),
            ),
            IconTap(
              AppIcon.replay,
              label: 'Bar replay',
              key: const ValueKey<String>('tray_replay'),
              color: lit(state.replaying, p.fg),
              onTap: s.toggleReplay,
            ),
            GlyphButton(
              'VP',
              key: const ValueKey<String>('tray_vpvr'),
              size: 10.5,
              padding: tight,
              weight: FontWeight.w700,
              color: state.profile ? p.amber : p.muted,
              onTap: s.toggleVolumeProfile,
            ),
            GlyphButton(
              '%',
              key: const ValueKey<String>('tray_scale_pct'),
              size: 11,
              padding: tight,
              weight: FontWeight.w700,
              color: lit(state.scale == PriceScaleMode.percentage, p.muted),
              onTap: s.togglePercentScale,
            ),
            GlyphButton(
              'L',
              key: const ValueKey<String>('tray_scale_log'),
              size: 11,
              padding: tight,
              weight: FontWeight.w700,
              color: lit(state.log, p.muted),
              onTap: () => chart.setLogScale(!chart.isLogScale),
            ),
            IconTap(
              AppIcon.invert,
              label: 'Invert scale',
              key: const ValueKey<String>('tray_scale_inv'),
              padding: tight,
              color: lit(state.inverted, p.muted),
              onTap: () => chart.setInvertedScale(!chart.invertedScale),
            ),
            IconTap(
              AppIcon.indicator,
              label: 'Indicators',
              key: const ValueKey<String>('tray_indicators'),
              color: lit(state.panel == WorkspacePanel.indicators, p.fg),
              onTap: () => ui.togglePanel(WorkspacePanel.indicators),
            ),
            IconTap(
              AppIcon.layoutGrid,
              label: 'Change layout',
              color: p.fg,
              onTap: ws.cycleLayout,
            ),
            ChartStyleMenuButton(
              currentType: state.type,
              surfaceColor: p.surface,
              borderColor: p.border,
              accentColor: p.accent,
              foregroundColor: p.fg,
              showBorder: false,
              compactIconOnly: true,
              onSelectType: chart.setChartType,
            ),
            IconTap(
              AppIcon.settings,
              label: 'Chart settings',
              key: const ValueKey<String>('tray_canvas_settings'),
              color: lit(state.panel == WorkspacePanel.canvasSettings, p.fg),
              onTap: () => ui.togglePanel(WorkspacePanel.canvasSettings),
            ),
            IconTap(
              AppIcon.fullScreen,
              label: 'Show or hide side panel',
              color: p.muted,
              onTap: () => ui.update(() => ui.sidebarOpen = !ui.sidebarOpen),
            ),
          ],
        );
      },
    );
  }
}
