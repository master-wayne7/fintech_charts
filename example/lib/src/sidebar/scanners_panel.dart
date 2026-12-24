import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../state/workspace.dart';
import 'sidebar_panel.dart';

/// Example scanner hits; tapping one charts it.
class ScannersPanel extends StatelessWidget {
  const ScannersPanel({super.key});

  static const List<({String symbol, String signal, double price, bool bull})>
  _hits = <({String symbol, String signal, double price, bool bull})>[
    (
      symbol: 'NIFTY50 INDEX',
      signal: 'EMA 20 Breakout + 2.4x Vol',
      price: 25921.80,
      bull: true,
    ),
    (
      symbol: 'NIFTY 15 Dec 25850 Put',
      signal: 'VWAP Breakdown Momentum',
      price: 94.50,
      bull: false,
    ),
    (
      symbol: 'RELIANCE',
      signal: 'Opening Range Breakout (ORB)',
      price: 1312.40,
      bull: true,
    ),
    (
      symbol: 'BANKNIFTY',
      signal: 'ADX > 28 Trend Continuation',
      price: 53647.10,
      bull: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final p = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SidebarHeader(title: 'Intraday Scanners (Shift+C)'),
        Expanded(
          child: ListView(
            children: <Widget>[
              for (final hit in _hits)
                QuoteRow(
                  title: hit.symbol,
                  subtitle: hit.signal,
                  subtitleColor: hit.bull ? p.bull : p.bear,
                  price: hit.price,
                  onTap: () => ws.openSymbol(hit.symbol, hit.price),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
