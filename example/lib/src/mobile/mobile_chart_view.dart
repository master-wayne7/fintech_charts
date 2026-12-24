import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../chart/chart_overlays.dart';
import '../chart/chart_area.dart';
import '../core/palette.dart';
import '../core/select.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';
import '../widgets/line_icon.dart';
import 'mobile_tiles.dart';

/// Upright chart tab: the chart, shortcuts, live figures and trade buttons.
class MobileChartView extends StatelessWidget {
  const MobileChartView({super.key});

  @override
  Widget build(BuildContext context) {
    final ui = Workspace.of(context).ui;
    final chartHeight = math.max(
      200.0,
      math.min(390.0, MediaQuery.sizeOf(context).height * 0.44),
    );
    return Select(
      listenable: ui,
      // Several charts need the height that the figures below would take.
      select: () => ui.mobileFullScreen || ui.layout != WorkspaceLayout.single,
      builder: (BuildContext context, bool tall) => Column(
        children: <Widget>[
          // One Flexible in both modes keeps the chart's state (zoom, touches)
          // when switching to full screen.
          Flexible(
            flex: tall ? 1 : 0,
            child: SizedBox(
              height: tall ? double.infinity : chartHeight,
              child: const MobileChartBox(),
            ),
          ),
          if (tall)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: MobileActionTiles(),
            )
          else
            const Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    MobileActionTiles(),
                    SizedBox(height: 10),
                    MobileModuleCards(),
                    SizedBox(height: 14),
                    MobileLiveSnapshot(),
                  ],
                ),
              ),
            ),
          const _TradeBar(),
        ],
      ),
    );
  }
}

/// The chart with its drawing toolbar and full screen button.
class MobileChartBox extends StatelessWidget {
  const MobileChartBox({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final ui = ws.ui;
    final config = ws.session.chart.config;
    final p = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.card,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Select(
        listenable: ui,
        select: () => ui.mobileDrawingToolbar,
        builder: (BuildContext context, bool showTools) => Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (showTools) const DrawingRail(borderRadius: 0),
                const Expanded(
                  key: ValueKey<String>('mob_plot'),
                  child: ChartArea(showInlineOhlc: false),
                ),
              ],
            ),
            ReplayOverlay(top: 6, left: showTools ? 50 : 8),
            Positioned(
              right: config.yAxisWidth + 8,
              bottom: config.xAxisHeight + 8,
              child: Select(
                listenable: ui,
                select: () => ui.mobileFullScreen,
                builder: (BuildContext context, bool fullScreen) =>
                    BoxedIconButton(
                      fullScreen ? AppIcon.exitFullScreen : AppIcon.fullScreen,
                      key: const ValueKey<String>('mob_fullscreen_btn'),
                      label: fullScreen ? 'Exit full screen' : 'Full screen',
                      radius: 8,
                      background: p.page.withValues(alpha: 0.72),
                      onTap: () => ui.update(
                        () => ui.mobileFullScreen = !ui.mobileFullScreen,
                      ),
                    ),
              ),
            ),
            DrawingSettingsOverlay(
              left: showTools ? 52 : 8,
              right: config.yAxisWidth + 42,
              bottom: config.xAxisHeight + 8,
            ),
          ],
        ),
      ),
    );
  }
}

class _TradeBar extends StatelessWidget {
  const _TradeBar();

  @override
  Widget build(BuildContext context) {
    final s = Workspace.of(context).session;
    final p = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p.card,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: Row(
        spacing: 10,
        children: <Widget>[
          Expanded(
            child: TradeButton(
              key: const ValueKey<String>('btn_quick_buy'),
              label: 'Buy',
              large: true,
              color: p.bull,
              onTap: () => s.placeQuickOrder(TradeSide.buy),
            ),
          ),
          Expanded(
            child: TradeButton(
              key: const ValueKey<String>('btn_quick_sell'),
              label: 'Sell',
              large: true,
              color: p.bear,
              onTap: () => s.placeQuickOrder(TradeSide.sell),
            ),
          ),
        ],
      ),
    );
  }
}
