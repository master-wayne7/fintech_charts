import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../core/select.dart';
import '../state/chart_pane.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';

/// The chart area: one chart, a 2-split (stacked on an upright phone) or a
/// 4-grid.
class ChartArea extends StatelessWidget {
  const ChartArea({super.key, this.showInlineOhlc = true});

  final bool showInlineOhlc;

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final ui = ws.ui;
    final size = MediaQuery.sizeOf(context);
    final stacked = ui.isCompact && size.height > size.width;
    final theme = Palette.of(context).chartTheme;
    return Select(
      listenable: Listenable.merge(<Listenable>[ui, s]),
      select: () => (
        ui.layout,
        ui.linkTime,
        ui.tapAndTrade,
        s.active,
        <String>[for (final pane in s.visible) pane.symbol].join('|'),
      ),
      builder: (BuildContext context, value) {
        final (layout, linkTime, tapAndTrade, active, _) = value;
        if (layout == WorkspaceLayout.single) {
          return FintechMultiPaneChart(
            key: ValueKey<String>(active.id),
            controller: active.chart,
            indicatorController: active.indicators,
            crossHairController: active.crosshair,
            drawController: active.drawings,
            drawingBuilderController: active.drawingBuilder,
            tradeOverlayController: active.trades,
            compareController: active.compare,
            onQuickOrderRequested: s.placeTapOrder,
            onCreateAlertAtPrice: s.createAlert,
            onOpenChartSettings: () =>
                ui.openPanel(WorkspacePanel.canvasSettings),
            onOpenIndicators: () => ui.openPanel(WorkspacePanel.indicators),
            enableTapAndTrade: tapAndTrade,
            showInlineOhlc: showInlineOhlc,
            showDrawingStepBanner: showInlineOhlc,
            theme: theme,
            symbolLabel: active.symbol,
          );
        }
        return FintechMultiChartGrid(
          // A maximized chart does not stay so in another layout.
          key: ValueKey<WorkspaceLayout>(layout),
          preset: switch (layout) {
            WorkspaceLayout.grid4 => ChartGridPreset.grid4,
            // Two charts side by side are too narrow on an upright phone.
            _ => stacked ? ChartGridPreset.rows2 : ChartGridPreset.cols2,
          },
          theme: theme,
          syncViewport: linkTime,
          showDrawingStepBanner: showInlineOhlc,
          activePaneId: active.id,
          onActivePaneChanged: (String id) =>
              s.select(s.panes.firstWhere((ChartPane pane) => pane.id == id)),
          panes: <ChartGridPaneData>[
            for (final pane in s.visible)
              ChartGridPaneData(
                id: pane.id,
                controller: pane.chart,
                symbolLabel: pane.symbol,
                indicatorController: pane.indicators,
                crossHairController: pane.crosshair,
                drawController: pane.drawings,
                drawingBuilderController: pane.drawingBuilder,
                tradeOverlayController: pane.trades,
                compareController: pane.compare,
                onQuickOrderRequested: s.placeTapOrder,
                onCreateAlertAtPrice: s.createAlert,
                enableTapAndTrade: tapAndTrade,
              ),
          ],
        );
      },
    );
  }
}
