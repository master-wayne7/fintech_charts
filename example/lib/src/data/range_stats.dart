import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';

/// Price change over a date range, and how many bars to show for it.
class RangeStats {
  const RangeStats._({
    required this.diff,
    required this.pct,
    required this.targetBars,
  });

  factory RangeStats.of(List<Candle> candles, Timeframe tf, String range) {
    if (candles.isEmpty) {
      return RangeStats._(diff: 0.0, pct: 0.0, targetBars: 75.0);
    }
    const istOffsetMs = 19800000;
    const dayMs = 86400000;
    final barsPerSession = math.max(1, (375 * 60000 / tf.durationMs).round());
    final int targetDays = switch (range) {
      '1D' => 1,
      '5D' => 5,
      '1M' => 22,
      '3M' => 65,
      '1Y' => 252,
      _ => 1260,
    };

    var startIdx = 0;
    if (range == '1D' || range == '5D') {
      var seenDays = 0;
      var currentDay = -1;
      for (var i = candles.length - 1; i >= 0; i--) {
        final d = (candles[i].timestampMs + istOffsetMs) ~/ dayMs;
        if (d != currentDay) {
          seenDays++;
          if (seenDays > targetDays) {
            startIdx = i + 1;
            break;
          }
          currentDay = d;
        }
        startIdx = i;
      }
    } else if (range != 'All') {
      startIdx = math.max(0, candles.length - (targetDays * barsPerSession));
    }

    final anchorPrice = (range == '1D' && startIdx > 0)
        ? candles[startIdx - 1].close
        : candles[startIdx].open;
    final ltp = candles.last.close;
    final diff = ltp - anchorPrice;
    final pct = anchorPrice > 1e-6 ? (diff / anchorPrice) * 100.0 : 0.0;
    final spanBars = (candles.length - startIdx).toDouble();
    final targetBars = switch (range) {
      '1D' => math.max(
        25.0,
        math.min(spanBars, math.max(75.0, barsPerSession.toDouble())),
      ),
      _ => math.max(25.0, spanBars),
    };
    return RangeStats._(diff: diff, pct: pct, targetBars: targetBars);
  }

  final double diff;
  final double pct;
  final double targetBars;
}
