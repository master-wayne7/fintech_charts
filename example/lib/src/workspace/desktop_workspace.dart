import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../chart/chart_header.dart';
import '../chart/chart_overlays.dart';
import '../chart/chart_toolbar.dart';
import '../chart/chart_area.dart';
import '../chart/custom_timeframe_strip.dart';
import '../core/select.dart';
import '../panels/panel_layer.dart';
import '../sidebar/navigation_rail.dart';
import '../sidebar/sidebar_panel.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';
import 'desktop_header.dart';
import 'status_toast.dart';

/// Desktop layout: drawing tools, chart, side panel and navigation rail.
class DesktopWorkspace extends StatelessWidget {
  const DesktopWorkspace({super.key});

  static const double _sidebarWidth = 332;

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final ui = ws.ui;
    return Column(
      children: <Widget>[
        const DesktopHeader(),
        Expanded(
          child: Select(
            listenable: ui,
            select: () => ui.sidebarOpen,
            builder: (BuildContext context, bool sidebarOpen) => Stack(
              fit: StackFit.expand,
              children: <Widget>[
                ChartDrawingShortcuts(
                  drawController: s.drawings,
                  builderController: s.drawingBuilder,
                  chartController: s.chart,
                  crossHairController: s.crosshair,
                  onOpenIndicators: () =>
                      ui.openPanel(WorkspacePanel.indicators),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 2, 6),
                    child: Row(
                      children: <Widget>[
                        const DrawingRail(),
                        const SizedBox(width: 6),
                        const Expanded(child: _ChartCard()),
                        if (sidebarOpen) ...<Widget>[
                          const SizedBox(width: 6),
                          const CardBox(
                            width: _sidebarWidth,
                            clip: true,
                            child: SidebarPanel(),
                          ),
                        ],
                        const NavigationRail(),
                      ],
                    ),
                  ),
                ),
                DrawingSettingsOverlay(
                  left: 60,
                  right: sidebarOpen ? _sidebarWidth + 72 : 56,
                  bottom: 48,
                ),
                StatusToast(
                  left: 60,
                  right: sidebarOpen ? _sidebarWidth + 72 : 60,
                  bottom: 34,
                ),
                const PanelLayer(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard();

  @override
  Widget build(BuildContext context) {
    final ui = Workspace.of(context).ui;
    return CardBox(
      clip: true,
      child: Column(
        children: <Widget>[
          const ChartHeader(),
          const ChartToolbar(),
          Select(
            listenable: ui,
            select: () => ui.customTimeframeOpen,
            builder: (BuildContext context, bool open) =>
                open ? const CustomTimeframeStrip() : const SizedBox.shrink(),
          ),
          const Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[ChartArea(), ReplayOverlay(left: 12)],
            ),
          ),
        ],
      ),
    );
  }
}
