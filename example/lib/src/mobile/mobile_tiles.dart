import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/format.dart';
import '../core/palette.dart';
import '../core/select.dart';
import '../panels/layout_menu.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/line_icon.dart';

/// Row of shortcuts to the chart's panels.
class MobileActionTiles extends StatelessWidget {
  const MobileActionTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final ui = ws.ui;
    return Select(
      listenable: Listenable.merge(<Listenable>[s, s.chart, ui]),
      select: () => (
        s.range,
        s.chart.timeframe,
        ui.layout,
        ui.panel,
        ui.mobileDrawingToolbar,
      ),
      builder: (BuildContext context, value) {
        final (range, timeframe, layout, panel, showTools) = value;
        Widget tile(
          String id,
          String label,
          WorkspacePanel target, {
          String? text,
          AppIcon? icon,
          bool active = false,
        }) => Expanded(
          child: _ActionTile(
            key: ValueKey<String>('mob_card_$id'),
            text: text,
            icon: icon,
            label: label,
            active: active || panel == target,
            onTap: () => ui.openPanel(target),
          ),
        );
        return Row(
          spacing: 6,
          children: <Widget>[
            tile('range', 'Range', WorkspacePanel.rangeSheet, text: range),
            tile(
              'interval',
              'Interval',
              WorkspacePanel.intervalSheet,
              text: timeframe.label,
            ),
            tile(
              'indicator',
              'Indicator',
              WorkspacePanel.indicators,
              icon: AppIcon.indicator,
            ),
            tile(
              'drawing',
              'Drawing',
              WorkspacePanel.drawingSheet,
              icon: AppIcon.pencil,
              active: showTools,
            ),
            tile(
              'layout',
              'Layout',
              WorkspacePanel.layoutMenu,
              icon: layoutIcon(context, layout),
              active: layout != WorkspaceLayout.single,
            ),
            tile(
              'settings',
              'Settings',
              WorkspacePanel.canvasSettings,
              icon: AppIcon.settings,
            ),
          ],
        );
      },
    );
  }
}

/// Shows [text] or [icon] above [label].
class _ActionTile extends StatelessWidget {
  const _ActionTile({
    super.key,
    this.text,
    this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String? text;
  final AppIcon? icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final color = active ? p.accent : p.fg;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: active ? p.accent : p.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 4,
          children: <Widget>[
            SizedBox(
              height: 18,
              child: Center(
                child: icon != null
                    ? LineIcon(icon!, color: color, size: 18)
                    : Text(
                        text!,
                        maxLines: 1,
                        style: TextStyle(
                          color: color,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
            // Six labels are a tight fit on the smallest phones.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: p.fg,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Large shortcuts to the main side tabs.
class MobileModuleCards extends StatelessWidget {
  const MobileModuleCards({super.key});

  @override
  Widget build(BuildContext context) {
    final ui = Workspace.of(context).ui;
    final p = Palette.of(context);
    return Row(
      spacing: 8,
      children: <Widget>[
        for (final tab in const <SidebarTab>[
          SidebarTab.optionChain,
          SidebarTab.watchlist,
          SidebarTab.scanners,
        ])
          Expanded(
            child: GestureDetector(
              key: ValueKey<String>('mob_mod_${tab.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => ui.showMobileTab(tab),
              child: Container(
                height: 60,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: tab == SidebarTab.optionChain
                            ? const Color(0xFFDB2777)
                            : p.surface,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: LineIcon(
                        tab.icon,
                        color: tab == SidebarTab.optionChain
                            ? const Color(0xFFFFFFFF)
                            : p.fg,
                        size: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tab.label,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                        color: p.fg,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Figures of the live candle, plus chart style and Tap & Trade toggles.
class MobileLiveSnapshot extends StatelessWidget {
  const MobileLiveSnapshot({super.key});

  static const Map<CandleChartType, String> _styleNames =
      <CandleChartType, String>{
        CandleChartType.candle: 'Candles',
        CandleChartType.hollowCandle: 'Hollow',
        CandleChartType.ohlcBars: 'Bars',
        CandleChartType.heikinAshi: 'Heikin',
        CandleChartType.renko: 'Renko',
        CandleChartType.line: 'Line',
        CandleChartType.stepLine: 'Step',
        CandleChartType.area: 'Area',
        CandleChartType.baseline: 'Baseline',
        CandleChartType.columns: 'Columns',
      };

  static const List<CandleChartType> _styleCycle = <CandleChartType>[
    CandleChartType.candle,
    CandleChartType.ohlcBars,
    CandleChartType.baseline,
    CandleChartType.heikinAshi,
    CandleChartType.area,
    CandleChartType.columns,
    CandleChartType.line,
  ];

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final ui = ws.ui;
    final chart = s.chart;
    final p = Palette.of(context);

    Widget figure(String label, Color color, String Function(Candle c) value) =>
        Expanded(
          child: Select(
            listenable: chart,
            select: () {
              final latest = chart.latestCandle;
              return latest == null ? '—' : value(latest);
            },
            builder: (BuildContext context, String text) =>
                _StatTile(label: label, value: text, color: color),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: <Widget>[
        Text(
          'Live snapshot',
          style: TextStyle(
            color: p.fg,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        Row(
          spacing: 8,
          children: <Widget>[
            figure('Open', p.fg, (Candle c) => c.open.toStringAsFixed(2)),
            figure('High', p.bull, (Candle c) => c.high.toStringAsFixed(2)),
            figure('Low', p.bear, (Candle c) => c.low.toStringAsFixed(2)),
          ],
        ),
        Row(
          spacing: 8,
          children: <Widget>[
            figure('Volume', p.fg, (Candle c) => formatCompactVolume(c.volume)),
            Expanded(
              child: Select(
                listenable: chart,
                select: () => chart.chartType,
                builder: (BuildContext context, CandleChartType type) =>
                    _StatTile(
                      label: 'Chart style',
                      value: _styleNames[type]!,
                      color: p.accent,
                      onTap: () => chart.setChartType(
                        _styleCycle[(_styleCycle.indexOf(type) + 1) %
                            _styleCycle.length],
                      ),
                    ),
              ),
            ),
            Expanded(
              child: Select(
                listenable: Listenable.merge(<Listenable>[
                  ui,
                  s.indicators,
                  s.drawings,
                ]),
                select: () => (
                  ui.tapAndTrade,
                  s.indicators.totalCount,
                  s.drawings.length,
                ),
                builder: (BuildContext context, value) {
                  final (on, indicatorCount, drawingCount) = value;
                  return _StatTile(
                    label: 'Tap & Trade',
                    value: on
                        ? 'ON • $indicatorCount ind'
                        : 'OFF • $drawingCount draw',
                    color: on ? p.bull : p.fg,
                    onTap: () => ui.update(() => ui.tapAndTrade = !on),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(color: p.muted, fontSize: 10),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
