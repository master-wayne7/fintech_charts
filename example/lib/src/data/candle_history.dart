import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';

/// Generates demo candles that end at a chosen price.
class CandleHistory {
  CandleHistory(this._rng);

  final math.Random _rng;

  /// Generates [count] bars ending at [targetEndPrice]. With a [correlation],
  /// moves partly follow the most recent [reference] bars.
  List<Candle> generate({
    required int count,
    required double targetEndPrice,
    required double volatility,
    Timeframe timeframe = Timeframe.m1,
    List<Candle> reference = const <Candle>[],
    double correlation = 0.0,
  }) {
    const marketHours = MarketHours();
    // Anchor at 15:15 IST (09:45 UTC) on a trading Friday and step backward
    // through real exchange sessions so bars and future whitespace align cleanly.
    final endAnchorMs = DateTime.utc(
      2025,
      12,
      12,
      9,
      45,
    ).millisecondsSinceEpoch;
    final firstMs = marketHours.timestampAfterTradingBars(
      anchorTimestampMs: endAnchorMs,
      barDelta: -(count - 1).toDouble(),
      timeframe: timeframe,
    );
    var ts = firstMs;
    var price = targetEndPrice;
    final raw = <Candle>[];

    final baseRef = correlation == 0.0 ? const <Candle>[] : reference;

    for (var i = 0; i < count; i++) {
      if (i > 0) {
        ts = marketHours.timestampAfterTradingBars(
          anchorTimestampMs: ts,
          barDelta: 1.0,
          timeframe: timeframe,
        );
      }
      final regime = 0.35 + 1.45 * math.pow(math.sin(i * 0.09).abs(), 2);
      final localVol = volatility * regime;
      var move =
          math.sin(i * 0.11) * localVol * 0.72 +
          (_rng.nextDouble() - 0.48) * localVol;

      if (baseRef.isNotEmpty && i > 0) {
        final refIdx = (baseRef.length - count + i).clamp(
          1,
          baseRef.length - 1,
        );
        final baseRet =
            (baseRef[refIdx].close - baseRef[refIdx - 1].close) /
            math.max(1.0, baseRef[refIdx - 1].close);
        move = baseRet * targetEndPrice * 16.0 * correlation + move * 0.35;
      }

      final open = math.max(1.5, price);
      final close = math.max(1.5, open + move);
      final wickSpan = math.max(0.15, localVol * 0.7);
      final high = math.max(open, close) + _rng.nextDouble() * wickSpan;
      final low = math.max(
        0.5,
        math.min(open, close) - _rng.nextDouble() * wickSpan,
      );
      price = close;
      // Correlate volume directly with price body/range and occasional bursts
      // so quiet doji clusters render small bars and breakouts produce spikes.
      final rangeRatio =
          ((high - low) + (close - open).abs()) / math.max(0.01, volatility);
      final burst = _rng.nextDouble() < 0.08
          ? (1.8 + _rng.nextDouble() * 1.6)
          : 1.0;
      final skewedBase = 120.0 + math.pow(_rng.nextDouble(), 2.2) * 1600.0;
      final barVolume = (skewedBase * (0.35 + rangeRatio * 1.45) * burst).clamp(
        120.0,
        22000.0,
      );
      raw.add(
        Candle(
          timestampMs: ts,
          open: open,
          high: high,
          low: low,
          close: close,
          volume: barVolume,
        ),
      );
    }

    if (raw.isEmpty) return raw;
    final actualLast = raw.last.close;
    final shift = targetEndPrice - actualLast;
    final floorMin = math.max(0.5, targetEndPrice * 0.08);
    if ((shift + raw.map((c) => c.low).reduce(math.min)) >= floorMin) {
      return raw
          .map(
            (Candle c) => Candle(
              timestampMs: c.timestampMs,
              open: double.parse((c.open + shift).toStringAsFixed(2)),
              high: double.parse((c.high + shift).toStringAsFixed(2)),
              low: double.parse((c.low + shift).toStringAsFixed(2)),
              close: double.parse((c.close + shift).toStringAsFixed(2)),
              volume: c.volume,
            ),
          )
          .toList(growable: false);
    }

    final ratio = targetEndPrice / math.max(0.01, actualLast);
    return raw
        .map(
          (Candle c) => Candle(
            timestampMs: c.timestampMs,
            open: double.parse((c.open * ratio).toStringAsFixed(2)),
            high: double.parse((c.high * ratio).toStringAsFixed(2)),
            low: double.parse((c.low * ratio).toStringAsFixed(2)),
            close: double.parse((c.close * ratio).toStringAsFixed(2)),
            volume: c.volume,
          ),
        )
        .toList(growable: false);
  }
}
