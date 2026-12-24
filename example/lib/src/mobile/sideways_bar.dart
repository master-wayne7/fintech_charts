import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../core/select.dart';
import '../data/market_catalog.dart';
import '../panels/layout_menu.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';
import '../widgets/line_icon.dart';

/// Bottom bar of a phone held sideways: ranges, then the chart's panels.
class SidewaysBar extends StatelessWidget {
  const SidewaysBar({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final ui = ws.ui;
    final p = Palette.of(context);

    Widget action(
      String id,
      String label,
      WorkspacePanel target, {
      AppIcon? icon,
      bool active = false,
    }) => GestureDetector(
      key: ValueKey<String>('mob_card_$id'),
      behavior: HitTestBehavior.opaque,
      onTap: () => ui.openPanel(target),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          spacing: 6,
          children: <Widget>[
            if (icon != null)
              LineIcon(icon, color: active ? p.accent : p.fg, size: 16),
            Text(
              label,
              style: TextStyle(
                color: active ? p.accent : p.fg,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );

    return Container(
      height: 38,
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: p.card,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Select(
          listenable: Listenable.merge(<Listenable>[s, s.chart, ui]),
          select: () =>
              (s.range, s.chart.timeframe, ui.layout, ui.mobileDrawingToolbar),
          builder:
              (
                BuildContext context,
                (String, Timeframe, WorkspaceLayout, bool) value,
              ) {
                final (range, timeframe, layout, drawing) = value;
                return Row(
                  children: <Widget>[
                    for (final r in chartRanges)
                      GlyphButton(
                        r,
                        key: ValueKey<String>('range_$r'),
                        size: 12.5,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        color: range == r ? p.accent : p.muted,
                        weight: range == r ? FontWeight.w700 : FontWeight.w500,
                        onTap: () => ws.applyRange(r),
                      ),
                    Container(
                      width: 1,
                      height: 16,
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      color: p.border,
                    ),
                    action(
                      'interval',
                      timeframe.label,
                      WorkspacePanel.intervalSheet,
                      icon: AppIcon.clock,
                    ),
                    action(
                      'indicator',
                      'Indicators',
                      WorkspacePanel.indicators,
                      icon: AppIcon.indicator,
                    ),
                    action(
                      'drawing',
                      'Drawings',
                      WorkspacePanel.drawingSheet,
                      icon: AppIcon.pencil,
                      active: drawing,
                    ),
                    action(
                      'layout',
                      'Layout',
                      WorkspacePanel.layoutMenu,
                      icon: layoutIcon(context, layout),
                      active: layout != WorkspaceLayout.single,
                    ),
                    action(
                      'settings',
                      'Settings',
                      WorkspacePanel.canvasSettings,
                      icon: AppIcon.settings,
                    ),
                  ],
                );
              },
        ),
      ),
    );
  }
}
