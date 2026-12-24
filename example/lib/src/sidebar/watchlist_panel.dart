import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../data/market_catalog.dart';
import '../data/market_models.dart';
import '../state/workspace.dart';
import 'sidebar_panel.dart';

/// Bookmarked option legs with live prices, then the symbol catalog.
class WatchlistPanel extends StatelessWidget {
  const WatchlistPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final chain = ws.chain;
    final p = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SidebarHeader(title: 'Watchlist (Shift+W)'),
        Expanded(
          child: ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[chain, s.sampledSpot]),
            builder: (BuildContext context, _) {
              final items = <SymbolQuote>[
                for (final r in chain.pricedRows(s.sampledSpot.value)) ...[
                  if (chain.bookmarks.contains('${r.strike}_CE'))
                    SymbolQuote(
                      symbol: 'NIFTY ${chain.expiry} ${r.strike} Call',
                      exchange: 'NFO ★',
                      ltp: r.callLtp,
                      chgPct: r.callChgPct,
                    ),
                  if (chain.bookmarks.contains('${r.strike}_PE'))
                    SymbolQuote(
                      symbol: 'NIFTY ${chain.expiry} ${r.strike} Put',
                      exchange: 'NFO ★',
                      ltp: r.putLtp,
                      chgPct: r.putChgPct,
                    ),
                ],
                ...symbolCatalog,
              ];
              return ListView.builder(
                itemCount: items.length,
                itemBuilder: (BuildContext context, int index) {
                  final item = items[index];
                  return QuoteRow(
                    title: item.symbol,
                    subtitle: item.exchange,
                    subtitleColor: item.exchange.contains('★')
                        ? p.amber
                        : p.muted,
                    price: item.ltp,
                    change: item.chgPct,
                    onTap: () => ws.openSymbol(item.symbol, item.ltp),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
