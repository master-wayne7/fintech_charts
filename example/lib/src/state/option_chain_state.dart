import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../data/market_catalog.dart';
import '../data/market_models.dart';

enum ChainFocus { both, call, put }

/// Filters, sorting and bookmarks of the option chain.
class OptionChainState extends ChangeNotifier {
  String expiry = '15 Dec';
  bool descending = false;
  bool searchOpen = false;
  bool settingsOpen = false;
  bool showOiBars = true;
  bool showOiChange = true;
  bool atmOnly = false;
  ChainFocus focus = ChainFocus.both;
  final Set<String> bookmarks = <String>{};
  final TextEditingController filter = TextEditingController();
  final FocusNode filterFocus = FocusNode();

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void toggleFocus(ChainFocus side) =>
      update(() => focus = focus == side ? ChainFocus.both : side);

  /// Adds or removes a bookmark and returns whether it is now bookmarked.
  bool toggleBookmark(String key) {
    final added = bookmarks.add(key);
    if (!added) bookmarks.remove(key);
    notifyListeners();
    return added;
  }

  /// Every strike priced for [spot] and the selected [expiry].
  List<OptionStrike> pricedRows(double spot) {
    final expiryAdd = expiry == '22 Dec' ? 36.5 : 0.0;
    final spotDelta = spot - niftyInitialSpot;
    double price(double value) =>
        double.parse(math.max(2.5, value).toStringAsFixed(2));
    return <OptionStrike>[
      for (final r in optionStrikes)
        () {
          final callDelta = callDeltaFor(spot, r.strike);
          return OptionStrike(
            strike: r.strike,
            callOiK: r.callOiK,
            callOiVal: r.callOiVal,
            callLtp: price(r.callLtp + expiryAdd + spotDelta * callDelta),
            callChgPct: r.callChgPct,
            putLtp: price(
              r.putLtp + expiryAdd * 0.92 + spotDelta * (callDelta - 1.0),
            ),
            putChgPct: r.putChgPct,
            putOiK: r.putOiK,
            putOiVal: r.putOiVal,
          );
        }(),
    ];
  }

  /// [pricedRows] with the current search, ATM filter and sort applied.
  List<OptionStrike> visibleRows(double spot) {
    Iterable<OptionStrike> rows = pricedRows(spot);
    final query = filter.text.trim();
    if (query.isNotEmpty) {
      rows = rows.where((r) => '${r.strike}'.contains(query));
    } else if (atmOnly) {
      rows = rows.where((r) => (r.strike - spot).abs() <= 130.0);
    }
    final list = rows.toList(growable: false);
    return descending ? list.reversed.toList(growable: false) : list;
  }

  /// Rough call delta; the put delta is one less.
  static double callDeltaFor(double spot, int strike) =>
      (0.52 + (spot - strike) / 400.0 * 0.4).clamp(0.18, 0.88);

  @override
  void dispose() {
    filter.dispose();
    filterFocus.dispose();
    super.dispose();
  }
}
