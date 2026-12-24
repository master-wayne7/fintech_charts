import 'package:flutter/widgets.dart';

import '../core/format.dart';
import '../core/palette.dart';
import '../data/market_catalog.dart';
import '../state/option_chain_state.dart';
import '../state/workspace.dart';
import '../widgets/controls.dart';
import '../widgets/line_icon.dart';
import 'option_chain_row.dart';

/// NIFTY option chain with live prices; tapping a leg charts it.
class OptionChainPanel extends StatelessWidget {
  const OptionChainPanel({super.key});

  static void _toggleBookmark(Workspace ws, int strike, String leg) {
    final added = ws.chain.toggleBookmark('${strike}_$leg');
    ws.session.showStatus(
      added
          ? 'Added $strike $leg to Watchlist'
          : 'Removed $strike $leg from Watchlist',
    );
  }

  static void _switchExpiry(Workspace ws) {
    final chain = ws.chain;
    chain.update(
      () => chain.expiry = chain.expiry == '15 Dec' ? '22 Dec' : '15 Dec',
    );
    // If an option leg is on the chart, show the same leg for the new expiry.
    final symbol = ws.session.activeSymbol;
    for (final r in chain.pricedRows(ws.session.spot.value)) {
      if (symbol.contains('${r.strike} Call')) {
        return ws.openSymbol(
          'NIFTY ${chain.expiry} ${r.strike} Call',
          r.callLtp,
        );
      }
      if (symbol.contains('${r.strike} Put')) {
        return ws.openSymbol('NIFTY ${chain.expiry} ${r.strike} Put', r.putLtp);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final chain = ws.chain;
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[chain, s.sampledSpot]),
      builder: (BuildContext context, _) {
        final spot = s.sampledSpot.value;
        final rows = chain.visibleRows(spot);
        var spotInserted = false;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Row 1: Interactive Search + Title + >> collapse
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.border)),
              ),
              child: Row(
                children: <Widget>[
                  GestureDetector(
                    key: const ValueKey<String>('opt_search_toggle'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => chain.update(() {
                      chain.searchOpen = !chain.searchOpen;
                      if (chain.searchOpen) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (context.mounted) chain.filterFocus.requestFocus();
                        });
                      } else {
                        chain.filter.clear();
                      }
                    }),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: LineIcon(
                        AppIcon.search,
                        color: chain.searchOpen ? p.accent : p.muted,
                        size: 14,
                      ),
                    ),
                  ),
                  if (chain.searchOpen)
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: p.border),
                        ),
                        child: EditableText(
                          key: const ValueKey<String>('opt_chain_search'),
                          controller: chain.filter,
                          focusNode: chain.filterFocus,
                          style: TextStyle(color: p.fg, fontSize: 11),
                          cursorColor: p.accent,
                          backgroundCursorColor: p.surface,
                          onChanged: (_) => chain.update(() {}),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: Text(
                        'NIFTY50 Option Chain',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: TextStyle(
                          color: p.fg,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (!ws.ui.isCompact) ...<Widget>[
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => ws.ui.collapseSidebar(),
                      child: Text(
                        '>>',
                        style: TextStyle(
                          color: p.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // Row 2: < Call | Expiry ▾ + Settings ⚙ | Put >
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.border)),
              ),
              child: Row(
                children: <Widget>[
                  GestureDetector(
                    key: const ValueKey<String>('opt_focus_call'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => chain.toggleFocus(ChainFocus.call),
                    child: Text(
                      '< Call',
                      style: TextStyle(
                        color: chain.focus == ChainFocus.call
                            ? p.bull
                            : p.muted,
                        fontSize: 11,
                        fontWeight: chain.focus == ChainFocus.call
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    key: const ValueKey<String>('opt_expiry_toggle'),
                    onTap: () => _switchExpiry(ws),
                    child: Text(
                      '${chain.expiry} ▾',
                      style: TextStyle(
                        color: p.fg,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    key: const ValueKey<String>('opt_chain_settings'),
                    onTap: () => chain.update(
                      () => chain.settingsOpen = !chain.settingsOpen,
                    ),
                    child: LineIcon(
                      AppIcon.settings,
                      color: chain.settingsOpen ? p.accent : p.muted,
                      size: 14,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    key: const ValueKey<String>('opt_focus_put'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => chain.toggleFocus(ChainFocus.put),
                    child: Text(
                      'Put >',
                      style: TextStyle(
                        color: chain.focus == ChainFocus.put ? p.bear : p.muted,
                        fontSize: 11,
                        fontWeight: chain.focus == ChainFocus.put
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Optional Chain Settings Row
            if (chain.settingsOpen)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(bottom: BorderSide(color: p.border)),
                ),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: <Widget>[
                    ChipButton(
                      label: 'OI Bars',
                      active: chain.showOiBars,
                      onTap: () => chain.update(
                        () => chain.showOiBars = !chain.showOiBars,
                      ),
                    ),
                    ChipButton(
                      label: 'OI %',
                      active: chain.showOiChange,
                      onTap: () => chain.update(
                        () => chain.showOiChange = !chain.showOiChange,
                      ),
                    ),
                    ChipButton(
                      label: 'ATM ±2',
                      active: chain.atmOnly,
                      onTap: () =>
                          chain.update(() => chain.atmOnly = !chain.atmOnly),
                    ),
                  ],
                ),
              ),
            // Column Labels: OI (K) | LTP | STRIKE ⇅ | LTP | OI (K)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: Row(
                children: <Widget>[
                  if (chain.focus != ChainFocus.put)
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Text(
                            chain.focus == ChainFocus.call
                                ? 'OI / Δ'
                                : 'OI (K)',
                            style: TextStyle(color: p.muted, fontSize: 9.5),
                          ),
                          const Spacer(),
                          Text(
                            'LTP',
                            style: TextStyle(color: p.muted, fontSize: 9.5),
                          ),
                        ],
                      ),
                    ),
                  GestureDetector(
                    key: const ValueKey<String>('opt_strike_sort'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => chain.update(
                      () => chain.descending = !chain.descending,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        chain.descending ? 'STRIKE ↓' : 'STRIKE ↑',
                        style: TextStyle(
                          color: chain.descending ? p.accent : p.muted,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (chain.focus != ChainFocus.call)
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Text(
                            'LTP',
                            style: TextStyle(color: p.muted, fontSize: 9.5),
                          ),
                          const Spacer(),
                          Text(
                            chain.focus == ChainFocus.put ? 'OI / Δ' : 'OI (K)',
                            style: TextStyle(color: p.muted, fontSize: 9.5),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                children: <Widget>[
                  for (final row in rows) ...<Widget>[
                    if (!spotInserted &&
                        (chain.descending
                            ? row.strike <= spot
                            : row.strike >= spot))
                      () {
                        spotInserted = true;
                        return GestureDetector(
                          key: const ValueKey<String>('btn_spot_pill'),
                          onTap: () => ws.openSymbol('NIFTY50 INDEX', spot),
                          child: Container(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: p.isDark
                                  ? const Color(0xFFFFFFFF)
                                  : const Color(0xFF0F172A),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ValueListenableBuilder<double>(
                              valueListenable: s.spot,
                              builder: (BuildContext context, double spot, _) {
                                final d = spot - niftyPreviousClose;
                                final up = d >= 0;
                                final line = formatChange(
                                  d,
                                  d / niftyPreviousClose * 100.0,
                                );
                                return Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Flexible(
                                      child: Text(
                                        'NIFTY ${spot.toStringAsFixed(2)} ',
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                        style: TextStyle(
                                          color: p.isDark
                                              ? const Color(0xFF0F172A)
                                              : const Color(0xFFFFFFFF),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        line,
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                        style: TextStyle(
                                          color: up ? p.bull : p.bear,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        );
                      }(),
                    OptionChainRow(
                      row: row,
                      niftySpot: spot,
                      maxOi: 11000.0,
                      focusMode: chain.focus,
                      showOiBars: chain.showOiBars,
                      showOiChg: chain.showOiChange,
                      callBookmarked: chain.bookmarks.contains(
                        '${row.strike}_CE',
                      ),
                      putBookmarked: chain.bookmarks.contains(
                        '${row.strike}_PE',
                      ),
                      onOpenCall: () => ws.openSymbol(
                        'NIFTY ${chain.expiry} ${row.strike} Call',
                        row.callLtp,
                      ),
                      onOpenPut: () => ws.openSymbol(
                        'NIFTY ${chain.expiry} ${row.strike} Put',
                        row.putLtp,
                      ),
                      onToggleCallBookmark: () =>
                          _toggleBookmark(ws, row.strike, 'CE'),
                      onTogglePutBookmark: () =>
                          _toggleBookmark(ws, row.strike, 'PE'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
