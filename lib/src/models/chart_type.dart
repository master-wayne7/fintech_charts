import 'dart:math' as math;

import 'candle.dart';

/// Visual representation modes supported by [FintechCandleChart].
enum CandleChartType {
  /// Standard filled OHLC candlesticks.
  candle,

  /// Hollow candlesticks (bullish candles drawn as outlined bodies).
  hollowCandle,

  /// Classic TradingView OHLC vertical bars with open/close ticks.
  ohlcBars,

  /// Heikin-Ashi smoothed candlesticks.
  heikinAshi,

  /// Price-movement brick chart (Renko).
  renko,

  /// Continuous close-price line.
  line,

  /// Stepped close-price line.
  stepLine,

  /// Close-price line with vertical gradient area fill.
  area,

  /// Split green/red close line relative to a baseline reference price.
  baseline,

  /// Vertical close-price histogram columns colored by bar direction.
  columns,
}

/// Vertical Y-axis coordinate projection modes.
enum PriceScaleMode {
  /// Standard linear price axis.
  linear('Linear'),

  /// Logarithmic (base-e) price scale preserving equal percentage distances.
  logarithmic('Log'),

  /// Percentage change relative to the anchor/first-visible price (`0.00%`).
  percentage('%'),

  /// Indexed to `100.0` at the anchor/first-visible bar (`100.00`).
  indexedTo100('100');

  const PriceScaleMode(this.shortLabel);

  /// Compact badge/button label.
  final String shortLabel;
}

/// Pure OHLC transformations for derived chart types ([CandleChartType.heikinAshi]
/// and [CandleChartType.renko]).
abstract final class CandleSeriesTransform {
  /// Transforms [candles] into Heikin-Ashi bars.
  static List<Candle> toHeikinAshi(List<Candle> candles) {
    if (candles.isEmpty) return const <Candle>[];

    final result = List<Candle>.filled(
      candles.length,
      candles.first,
      growable: false,
    );

    final first = candles.first;
    final firstClose = first.ohlc4;
    final firstOpen = (first.open + first.close) * 0.5;
    result[0] = Candle(
      timestampMs: first.timestampMs,
      open: firstOpen,
      high: math.max(first.high, math.max(firstOpen, firstClose)),
      low: math.min(first.low, math.min(firstOpen, firstClose)),
      close: firstClose,
      volume: first.volume,
    );

    for (var i = 1; i < candles.length; i++) {
      final c = candles[i];
      final prev = result[i - 1];
      final haClose = c.ohlc4;
      final haOpen = (prev.open + prev.close) * 0.5;
      final haHigh = math.max(c.high, math.max(haOpen, haClose));
      final haLow = math.min(c.low, math.min(haOpen, haClose));
      result[i] = Candle(
        timestampMs: c.timestampMs,
        open: haOpen,
        high: haHigh,
        low: haLow,
        close: haClose,
        volume: c.volume,
      );
    }

    return result;
  }

  /// Transforms [candles] into Renko bricks using fixed [brickSize] (or an
  /// auto-estimated brick size when [brickSize] is `null` or non-positive).
  static List<Candle> toRenko(
    List<Candle> candles, {
    double? brickSize,
  }) {
    if (candles.isEmpty) return const <Candle>[];

    final effectiveBrick = (brickSize != null && brickSize > 0)
        ? brickSize
        : estimateAutoBrickSize(candles);
    if (effectiveBrick <= 0 || !effectiveBrick.isFinite) {
      return const <Candle>[];
    }

    final bricks = <Candle>[];
    var anchor = (candles.first.close / effectiveBrick).floorToDouble() *
        effectiveBrick;
    var direction = 0; // 1 = up, -1 = down, 0 = neutral

    for (final c in candles) {
      final price = c.close;

      // Guard against runaway loops on extreme outliers.
      var guard = 0;
      if (direction == 0) {
        while (price >= anchor + effectiveBrick && guard < 1000) {
          guard++;
          final next = anchor + effectiveBrick;
          bricks.add(
            Candle(
              timestampMs: c.timestampMs,
              open: anchor,
              high: next,
              low: anchor,
              close: next,
              volume: c.volume,
            ),
          );
          anchor = next;
          direction = 1;
        }
        while (price <= anchor - effectiveBrick && guard < 1000) {
          guard++;
          final next = anchor - effectiveBrick;
          bricks.add(
            Candle(
              timestampMs: c.timestampMs,
              open: anchor,
              high: anchor,
              low: next,
              close: next,
              volume: c.volume,
            ),
          );
          anchor = next;
          direction = -1;
        }
      } else if (direction == 1) {
        while (price >= anchor + effectiveBrick && guard < 1000) {
          guard++;
          final next = anchor + effectiveBrick;
          bricks.add(
            Candle(
              timestampMs: c.timestampMs,
              open: anchor,
              high: next,
              low: anchor,
              close: next,
              volume: c.volume,
            ),
          );
          anchor = next;
        }
        // Reversal requires 2 bricks down from previous brick's top (`anchor`).
        if (price <= anchor - 2 * effectiveBrick) {
          var revTop = anchor - effectiveBrick;
          while (price <= revTop - effectiveBrick && guard < 1000) {
            guard++;
            final revBottom = revTop - effectiveBrick;
            bricks.add(
              Candle(
                timestampMs: c.timestampMs,
                open: revTop,
                high: revTop,
                low: revBottom,
                close: revBottom,
                volume: c.volume,
              ),
            );
            revTop = revBottom;
            anchor = revBottom;
            direction = -1;
          }
        }
      } else {
        while (price <= anchor - effectiveBrick && guard < 1000) {
          guard++;
          final next = anchor - effectiveBrick;
          bricks.add(
            Candle(
              timestampMs: c.timestampMs,
              open: anchor,
              high: anchor,
              low: next,
              close: next,
              volume: c.volume,
            ),
          );
          anchor = next;
        }
        // Reversal requires 2 bricks up from previous brick's bottom (`anchor`).
        if (price >= anchor + 2 * effectiveBrick) {
          var revBottom = anchor + effectiveBrick;
          while (price >= revBottom + effectiveBrick && guard < 1000) {
            guard++;
            final revTop = revBottom + effectiveBrick;
            bricks.add(
              Candle(
                timestampMs: c.timestampMs,
                open: revBottom,
                high: revTop,
                low: revBottom,
                close: revTop,
                volume: c.volume,
              ),
            );
            revBottom = revTop;
            anchor = revTop;
            direction = 1;
          }
        }
      }
    }

    if (bricks.isEmpty) {
      // Fallback single flat brick so empty-reversal feeds still render cleanly.
      final first = candles.first;
      return <Candle>[
        Candle(
          timestampMs: first.timestampMs,
          open: first.open,
          high: first.high,
          low: first.low,
          close: first.close,
          volume: first.volume,
        ),
      ];
    }

    return bricks;
  }

  /// Estimates a reasonable ATR-like Renko brick size (~1.5% of median range
  /// or 14-bar average true range).
  static double estimateAutoBrickSize(List<Candle> candles) {
    if (candles.isEmpty) return 1.0;
    final sampleCount = math.min(14, candles.length);
    var trSum = 0.0;
    for (var i = 0; i < sampleCount; i++) {
      final c = candles[i];
      if (i == 0) {
        trSum += c.high - c.low;
      } else {
        final prevClose = candles[i - 1].close;
        final tr = math.max(
          c.high - c.low,
          math.max((c.high - prevClose).abs(), (c.low - prevClose).abs()),
        );
        trSum += tr;
      }
    }
    final atr = trSum / sampleCount;
    if (atr > 1e-9 && atr.isFinite) return atr;
    return math.max(0.01, candles.first.close.abs() * 0.005);
  }
}
