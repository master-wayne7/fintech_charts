import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/format.dart';
import '../core/palette.dart';
import '../core/select.dart';
import '../data/market_catalog.dart';
import '../data/market_models.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';
import '../widgets/line_icon.dart';

/// Mobile top bar: back, live quote, simulator, search and menu. Held sideways
/// it is one line and also has the Buy and Sell buttons.
class MobileHeader extends StatelessWidget {
  const MobileHeader({super.key, this.sideways = false});

  final bool sideways;

  /// Leaves full screen, then the side tab, the split and the symbol.
  static void _goBack(Workspace ws) {
    final ui = ws.ui;
    if (ui.mobileFullScreen) {
      ui.update(() => ui.mobileFullScreen = false);
    } else if (ui.mobileTab != null) {
      ui.showMobileTab(null);
    } else if (ui.layout != WorkspaceLayout.single) {
      ws.setLayout(WorkspaceLayout.single);
    } else if (ws.session.activeSymbol != niftySymbol) {
      ws.session.loadSymbol(niftySymbol, ws.session.spot.value);
    } else {
      ui.openPanel(WorkspacePanel.symbolSearch);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final ui = ws.ui;
    final p = Palette.of(context);
    return Container(
      height: sideways ? 40 : 52,
      color: p.card,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: <Widget>[
          Select(
            listenable: ui,
            select: () => ui.mobileFullScreen,
            builder: (BuildContext context, bool fullScreen) => IconTap(
              fullScreen ? AppIcon.close : AppIcon.back,
              key: const ValueKey<String>('mob_back_btn'),
              label: 'Back',
              size: 20,
              color: p.fg,
              padding: const EdgeInsets.fromLTRB(2, 8, 12, 8),
              onTap: () => _goBack(ws),
            ),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => ui.openPanel(WorkspacePanel.symbolSearch),
              child: _LiveQuote(oneLine: sideways),
            ),
          ),
          Select(
            listenable: s,
            select: () => s.streamRate,
            builder: (BuildContext context, StreamRate rate) {
              final live = rate != StreamRate.paused;
              return GestureDetector(
                key: const ValueKey<String>('lab_menu_btn'),
                behavior: HitTestBehavior.opaque,
                onTap: () => ui.togglePanel(WorkspacePanel.labMenu),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: live ? p.bull : p.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: <Widget>[
                      LineIcon(
                        AppIcon.bolt,
                        color: live ? p.bull : p.fg,
                        size: 14,
                      ),
                      if (live)
                        Text(
                          rate.label,
                          style: TextStyle(
                            color: p.bull,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          IconTap(
            AppIcon.search,
            key: const ValueKey<String>('tray_symbol_search'),
            label: 'Search symbols',
            color: p.fg,
            size: 20,
            padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
            onTap: () => ui.togglePanel(WorkspacePanel.symbolSearch),
          ),
          IconTap(
            AppIcon.more,
            key: const ValueKey<String>('mob_more_btn'),
            label: 'More',
            color: p.fg,
            size: 20,
            padding: const EdgeInsets.fromLTRB(6, 8, 0, 8),
            onTap: () => ui.togglePanel(WorkspacePanel.moreMenu),
          ),
          if (sideways)
            for (final side in TradeSide.values) ...<Widget>[
              const SizedBox(width: 8),
              TradeButton(
                key: ValueKey<String>('btn_quick_${side.name}'),
                label: side == TradeSide.buy ? 'Buy' : 'Sell',
                color: side == TradeSide.buy ? p.bull : p.bear,
                onTap: () => s.placeQuickOrder(side),
              ),
            ],
        ],
      ),
    );
  }
}

class _LiveQuote extends StatelessWidget {
  const _LiveQuote({required this.oneLine});

  final bool oneLine;

  @override
  Widget build(BuildContext context) {
    final s = Workspace.of(context).session;
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[s, s.chart]),
      builder: (BuildContext context, _) {
        final stats = s.rangeStats;
        final price = s.chart.latestCandle?.close ?? s.spot.value;
        final name = Text(
          s.activeSymbol == niftySymbol ? 'NIFTY50' : s.activeSymbol,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
          style: TextStyle(
            color: p.fg,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
            decorationStyle: TextDecorationStyle.dotted,
            decorationColor: p.muted,
          ),
        );
        final quote = Row(
          children: <Widget>[
            Text(
              price.toStringAsFixed(2),
              style: TextStyle(
                color: p.fg,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                formatChange(stats.diff, stats.pct),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  color: stats.diff >= 0 ? p.bull : p.bear,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        );
        if (oneLine) {
          return Row(
            children: <Widget>[
              Flexible(child: name),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: quote),
            ],
          );
        }
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 1,
          children: <Widget>[name, quote],
        );
      },
    );
  }
}
