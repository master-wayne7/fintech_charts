import 'package:flutter/widgets.dart';
import 'package:fintech_charts/fintech_charts.dart';

import '../core/format.dart';
import '../core/palette.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';
import '../widgets/line_icon.dart';

/// Desktop chart title row: symbol and price, then trading actions.
class ChartHeader extends StatelessWidget {
  const ChartHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final p = Palette.of(context);
    return Container(
      height: 40,
      color: p.card,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: GestureDetector(
              key: const ValueKey<String>('tray_symbol_search'),
              behavior: HitTestBehavior.opaque,
              onTap: () => ws.ui.togglePanel(WorkspacePanel.symbolSearch),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    LineIcon(AppIcon.search, color: p.muted, size: 13),
                    const SizedBox(width: 6),
                    const _LiveQuote(),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          TradeButton(
            key: const ValueKey<String>('btn_quick_buy'),
            label: 'Buy',
            color: p.bull,
            onTap: () => s.placeQuickOrder(TradeSide.buy),
          ),
          const SizedBox(width: 6),
          TradeButton(
            key: const ValueKey<String>('btn_quick_sell'),
            label: 'Sell',
            color: p.bear,
            onTap: () => s.placeQuickOrder(TradeSide.sell),
          ),
          const SizedBox(width: 10),
          IconTap(
            AppIcon.camera,
            label: 'Save as image',
            key: const ValueKey<String>('tray_snapshot'),
            color: p.muted,
            onTap: () => ws.exportSnapshot(p.chartTheme),
          ),
          IconTap(
            AppIcon.alarm,
            label: 'Create alert',
            key: const ValueKey<String>('btn_quick_alert'),
            color: p.muted,
            onTap: s.createQuickAlert,
          ),
          IconTap(
            AppIcon.code,
            label: 'Script editor',
            color: p.muted,
            onTap: () => ws.ui.togglePanel(WorkspacePanel.scriptEditor),
          ),
        ],
      ),
    );
  }
}

/// Symbol, last price and change: the only part that rebuilds on ticks.
class _LiveQuote extends StatelessWidget {
  const _LiveQuote();

  @override
  Widget build(BuildContext context) {
    final s = Workspace.of(context).session;
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[s, s.chart]),
      builder: (BuildContext context, _) {
        final latest = s.chart.latestCandle;
        final stats = s.rangeStats;
        final title = TextStyle(
          color: p.fg,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        );
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(
                s.activeSymbol,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: title,
              ),
            ),
            if (latest != null) ...<Widget>[
              const SizedBox(width: 5),
              Text(
                latest.close.toStringAsFixed(2),
                key: const ValueKey<String>('chart_header_ltp'),
                style: title,
              ),
              const SizedBox(width: 6),
              Text(
                formatChange(stats.diff, stats.pct),
                key: const ValueKey<String>('chart_header_pct'),
                style: TextStyle(
                  color: stats.diff >= 0 ? p.bull : p.bear,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
