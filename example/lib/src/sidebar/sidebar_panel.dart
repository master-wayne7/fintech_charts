import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../core/select.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/line_icon.dart';
import 'option_chain_panel.dart';
import 'scanners_panel.dart';
import 'watchlist_panel.dart';

/// Shows the selected [SidebarTab], beside the chart or full width on mobile.
class SidebarPanel extends StatelessWidget {
  const SidebarPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final p = Palette.of(context);
    return ColoredBox(
      color: p.card,
      child: Select(
        listenable: ws.ui,
        select: () => ws.ui.sidebarTab,
        builder: (BuildContext context, SidebarTab tab) => switch (tab) {
          SidebarTab.optionChain => const OptionChainPanel(),
          SidebarTab.watchlist => const WatchlistPanel(),
          SidebarTab.scanners => const ScannersPanel(),
          SidebarTab.objectTree => ObjectTreePanel(
            chartController: s.chart,
            indicatorController: s.indicators,
            drawController: s.drawings,
            compareController: s.compare,
            backgroundColor: p.card,
            surfaceColor: p.surface,
            borderColor: p.border,
            foregroundColor: p.fg,
            mutedColor: p.muted,
            accentColor: p.accent,
          ),
          SidebarTab.dataWindow => Select(
            listenable: s,
            select: () => s.activeSymbol,
            builder: (BuildContext context, String symbol) => DataWindowPanel(
              chartController: s.chart,
              crossHairController: s.crosshair,
              indicatorController: s.indicators,
              compareController: s.compare,
              symbolLabel: symbol,
              backgroundColor: p.card,
              surfaceColor: p.surface,
              borderColor: p.border,
              foregroundColor: p.fg,
              mutedColor: p.muted,
            ),
          ),
        },
      ),
    );
  }
}

/// Title row shared by the simple list panels.
class SidebarHeader extends StatelessWidget {
  const SidebarHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final ui = Workspace.of(context).ui;
    final p = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                color: p.fg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (!ui.isCompact)
            IconTap(
              AppIcon.collapse,
              label: 'Close side panel',
              color: p.muted,
              padding: const EdgeInsets.only(left: 6),
              onTap: ui.collapseSidebar,
            ),
        ],
      ),
    );
  }
}

/// Tappable list row: title and subtitle on the left, price on the right.
class QuoteRow extends StatelessWidget {
  const QuoteRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.subtitleColor,
    required this.price,
    required this.onTap,
    this.change,
  });

  final String title;
  final String subtitle;
  final Color subtitleColor;
  final double price;
  final double? change;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final change = this.change;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: p.border)),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.fg,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: subtitleColor, fontSize: 10),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  price.toStringAsFixed(2),
                  style: TextStyle(
                    color: p.fg,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (change != null)
                  Text(
                    '${change >= 0 ? '+' : ''}${change.toStringAsFixed(2)}%',
                    style: TextStyle(
                      color: change >= 0 ? p.bull : p.bear,
                      fontSize: 10,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
