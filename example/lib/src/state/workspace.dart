import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import 'chart_pane.dart';
import 'market_session.dart';
import 'option_chain_state.dart';
import 'workspace_ui.dart';

/// The app's state, with the actions that involve more than one part of it.
class Workspace {
  final MarketSession session = MarketSession();
  final WorkspaceUi ui = WorkspaceUi();
  final OptionChainState chain = OptionChainState();

  static Workspace of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WorkspaceScope>()!.workspace;

  /// Loads [symbol] into the selected chart.
  void openSymbol(String symbol, double price) {
    session.loadSymbol(symbol, price);
    ui.update(() {
      ui.mobileTab = null;
      if (ui.panel == WorkspacePanel.symbolSearch) ui.panel = null;
    });
  }

  /// Shows [layout]. On phones the charts are also zoomed to suit their size:
  /// at the usual zoom a quarter of the screen holds only a few candles.
  void setLayout(WorkspaceLayout layout) {
    ui.setLayout(layout);
    session.showCharts(layout.chartCount);
    if (!ui.isCompact) return;
    final (spacing, margin) = switch (layout) {
      WorkspaceLayout.single => (10.5, 10.0),
      WorkspaceLayout.dual => (7.0, 6.0),
      WorkspaceLayout.grid4 => (4.0, 5.0),
    };
    for (final ChartPane(:chart) in session.panes) {
      chart
        ..updateConfig(
          chart.config.copyWith(
            defaultBarSpacing: spacing,
            defaultRightWhitespaceBars: margin,
          ),
        )
        ..resetView();
    }
  }

  void cycleLayout() => setLayout(
    WorkspaceLayout.values[(ui.layout.index + 1) %
        WorkspaceLayout.values.length],
  );

  /// Width of the selected chart. Phones split into halves, except that two charts
  /// in portrait are stacked at full width.
  double get _chartWidth {
    final halved = switch (ui.layout) {
      WorkspaceLayout.single => false,
      WorkspaceLayout.dual => ui.isSideways,
      WorkspaceLayout.grid4 => true,
    };
    return ui.isCompact && halved ? ui.viewportWidth / 2 : ui.viewportWidth;
  }

  void applyRange(String range) =>
      session.applyRange(range, viewportWidth: _chartWidth);

  void setTimeframe(Timeframe timeframe) =>
      session.setTimeframe(timeframe, viewportWidth: _chartWidth);

  Future<void> exportSnapshot(FintechChartTheme theme) async {
    if (await session.captureSnapshot(theme)) {
      ui.openPanel(WorkspacePanel.snapshot);
    }
  }

  void dispose() {
    chain.dispose();
    ui.dispose();
    session.dispose();
  }
}

/// Makes the [Workspace] available to the widgets below. Those reading it
/// rebuild when another chart is selected, to act on that one. For anything
/// else, widgets listen to the parts they show.
class WorkspaceScope extends InheritedWidget {
  const WorkspaceScope({
    super.key,
    required this.workspace,
    required this.activePane,
    required super.child,
  });

  final Workspace workspace;
  final ChartPane activePane;

  @override
  bool updateShouldNotify(WorkspaceScope oldWidget) =>
      !identical(activePane, oldWidget.activePane);
}
