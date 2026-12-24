import 'package:fintech_charts/fintech_charts.dart';

import 'tick_simulator.dart';

/// Minute bars of one symbol, shared by every chart that shows it.
///
/// Charts build their own interval from these bars, so the same symbol has the
/// same price everywhere.
class SymbolFeed {
  SymbolFeed(this.minutes, this._ticks, {required this.tickScale});

  static const int _maxMinutes = 25000;

  final List<Candle> minutes;
  final TickSimulator _ticks;

  /// Typical size of a tick, as a share of the price.
  final double tickScale;

  Candle get latest => minutes.last;

  /// Moves the price once, in the minute starting at [minuteMs].
  void tick(int minuteMs) {
    final newBar = minuteMs > latest.timestampMs;
    final next = _ticks.nextInMinute(
      latest,
      newBar ? minuteMs : null,
      scale: tickScale,
    );
    if (!newBar) {
      minutes.last = next;
      return;
    }
    minutes.add(next);
    if (minutes.length > _maxMinutes) {
      minutes.removeRange(0, minutes.length - _maxMinutes);
    }
  }

  /// Fills in the minutes of [clock] that passed while nothing showed this
  /// symbol.
  void catchUp(SymbolFeed clock) {
    final from = latest.timestampMs;
    for (final m in clock.minutes) {
      if (m.timestampMs <= from) continue;
      for (var i = 0; i < 8; i++) {
        tick(m.timestampMs);
      }
    }
  }
}
