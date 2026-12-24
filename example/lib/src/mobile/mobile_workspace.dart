import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/select.dart';
import '../panels/panel_layer.dart';
import '../sidebar/sidebar_panel.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../workspace/status_toast.dart';
import 'mobile_chart_view.dart';
import 'mobile_context_strip.dart';
import 'mobile_header.dart';
import 'sideways_bar.dart';

/// Layout for phones and narrow windows. Upright, everything is in one column.
/// Held sideways, the chart gets the full height between two slim bars.
class MobileWorkspace extends StatelessWidget {
  const MobileWorkspace({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final ui = ws.ui;
    final sideways = WorkspaceUi.isSidewaysSize(MediaQuery.sizeOf(context));
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ChartDrawingShortcuts(
          drawController: s.drawings,
          builderController: s.drawingBuilder,
          chartController: s.chart,
          crossHairController: s.crosshair,
          onOpenIndicators: () => ui.openPanel(WorkspacePanel.indicators),
          child: sideways ? const _Sideways() : const _Upright(),
        ),
        StatusToast(left: 12, right: 12, bottom: sideways ? 46 : 74),
        const PanelLayer(),
      ],
    );
  }
}

class _Upright extends StatelessWidget {
  const _Upright();

  @override
  Widget build(BuildContext context) {
    final ui = Workspace.of(context).ui;
    return Column(
      children: <Widget>[
        const MobileHeader(),
        const MobileContextStrip(),
        Expanded(
          child: Select(
            listenable: ui,
            select: () => ui.mobileTab == null || ui.mobileFullScreen,
            builder: (BuildContext context, bool showChart) =>
                showChart ? const MobileChartView() : const SidebarPanel(),
          ),
        ),
      ],
    );
  }
}

class _Sideways extends StatelessWidget {
  const _Sideways();

  @override
  Widget build(BuildContext context) {
    final ui = Workspace.of(context).ui;
    return Select(
      listenable: ui,
      select: () => (ui.mobileFullScreen, ui.mobileTab != null),
      builder: (BuildContext context, (bool, bool) value) {
        final (fullScreen, tabOpen) = value;
        return Column(
          children: <Widget>[
            if (!fullScreen) const MobileHeader(sideways: true),
            const MobileContextStrip(showTabs: false),
            Expanded(
              // Keeps the chart's state when the bars around it come and go.
              key: const ValueKey<String>('sideways_chart'),
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  final showTab = tabOpen && !fullScreen;
                  // The panel needs 300 px; a chart of less is of no use.
                  final both = box.maxWidth >= 620;
                  return Row(
                    children: <Widget>[
                      if (!showTab || both)
                        const Expanded(child: MobileChartBox()),
                      if (showTab)
                        SizedBox(
                          width: both
                              ? math.min(340, box.maxWidth * 0.48)
                              : box.maxWidth,
                          child: const SidebarPanel(),
                        ),
                    ],
                  );
                },
              ),
            ),
            if (!fullScreen) const SidewaysBar(),
          ],
        );
      },
    );
  }
}
