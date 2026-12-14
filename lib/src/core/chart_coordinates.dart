import 'dart:math' as math;
import 'dart:ui';

import '../models/candle.dart';
import '../models/chart_type.dart';

/// Inclusive index range of candles currently intersecting the plot viewport.
class VisibleBarRange {
  /// Creates a [VisibleBarRange].
  const VisibleBarRange(this.firstIndex, this.lastIndex)
      : assert(firstIndex >= 0),
        assert(lastIndex >= firstIndex);

  /// First visible bar index.
  final int firstIndex;

  /// Last visible bar index (inclusive).
  final int lastIndex;

  /// Number of visible bars.
  int get count => lastIndex - firstIndex + 1;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VisibleBarRange &&
          other.firstIndex == firstIndex &&
          other.lastIndex == lastIndex);

  @override
  int get hashCode => Object.hash(firstIndex, lastIndex);
}

/// Immutable snapshot of the active chart viewport geometry and price scale.
class ChartViewport {
  /// Creates a [ChartViewport].
  const ChartViewport({
    required this.plotRect,
    required this.rightBarIndex,
    required this.barSpacing,
    required this.minPrice,
    required this.maxPrice,
    this.isLogScale = false,
    this.scaleMode = PriceScaleMode.linear,
    this.invertedScale = false,
    this.scaleAnchorPrice,
  })  : assert(barSpacing > 0),
        assert(maxPrice > minPrice);

  /// Screen-space rectangle where candles/drawings are painted.
  final Rect plotRect;

  /// Fractional bar index aligned with the right edge of [plotRect].
  ///
  /// Values greater than `candles.length - 1` represent right-side whitespace
  /// past the latest candle.
  final double rightBarIndex;

  /// Logical pixel width allocated per candle slot.
  final double barSpacing;

  /// Bottom price bound at `plotRect.bottom`.
  final double minPrice;

  /// Top price bound at `plotRect.top`.
  final double maxPrice;

  /// Whether Y mapping uses a logarithmic scale.
  final bool isLogScale;

  /// Active vertical projection mode.
  final PriceScaleMode scaleMode;

  /// Whether the vertical price axis is inverted (minPrice at top).
  final bool invertedScale;

  /// Reference base price used by [PriceScaleMode.percentage],
  /// [PriceScaleMode.indexedTo100], and [CandleChartType.baseline].
  final double? scaleAnchorPrice;

  bool get _useLogScale =>
      isLogScale || scaleMode == PriceScaleMode.logarithmic;

  /// Number of bars that fit horizontally across [plotRect.width].
  double get visibleBarCapacity => plotRect.width / barSpacing;

  /// Fractional index aligned with `plotRect.left`.
  double get leftBarIndex => rightBarIndex - visibleBarCapacity;

  /// Converts a bar index (integer or fractional) to center X coordinate.
  double xForBarIndex(double barIndex) {
    return plotRect.right - (rightBarIndex - barIndex + 0.5) * barSpacing;
  }

  /// Converts a screen X coordinate to fractional bar index.
  double barIndexForX(double x) {
    return rightBarIndex - (plotRect.right - x) / barSpacing + 0.5;
  }

  /// Converts [price] to screen Y coordinate inside [plotRect].
  double yForPrice(double price) {
    final double norm;
    if (_useLogScale && minPrice > 0 && maxPrice > 0 && price > 0) {
      final logMin = math.log(minPrice);
      final logMax = math.log(maxPrice);
      norm = (math.log(price) - logMin) / (logMax - logMin);
    } else {
      norm = (price - minPrice) / (maxPrice - minPrice);
    }
    return invertedScale
        ? plotRect.top + norm * plotRect.height
        : plotRect.bottom - norm * plotRect.height;
  }

  /// Converts screen Y coordinate [y] back to price.
  double priceForY(double y) {
    final norm = invertedScale
        ? (y - plotRect.top) / plotRect.height
        : (plotRect.bottom - y) / plotRect.height;
    if (_useLogScale && minPrice > 0 && maxPrice > 0) {
      final logMin = math.log(minPrice);
      final logMax = math.log(maxPrice);
      return math.exp(logMin + norm * (logMax - logMin));
    }
    return minPrice + norm * (maxPrice - minPrice);
  }

  /// Formats a raw price according to the active [scaleMode].
  String formatDisplayValue(
    double price, {
    int decimalPlaces = 2,
    String Function(double price)? priceFormatter,
  }) {
    final anchor = scaleAnchorPrice;
    if (anchor != null && anchor > 1e-9) {
      if (scaleMode == PriceScaleMode.percentage) {
        final pct = ((price - anchor) / anchor) * 100.0;
        final sign = pct > 0 ? '+' : '';
        return '$sign${pct.toStringAsFixed(2)}%';
      }
      if (scaleMode == PriceScaleMode.indexedTo100) {
        final idx = (price / anchor) * 100.0;
        return idx.toStringAsFixed(2);
      }
    }
    if (priceFormatter != null) return priceFormatter(price);
    return price.toStringAsFixed(decimalPlaces);
  }

  /// Logical vertical pixels per unit price (linear scale approximation).
  double get valueYRatio => plotRect.height / (maxPrice - minPrice);
}

/// Pure coordinate mapping engine supporting visible-range bounds, binary
/// timestamp lookup, interpolation, and market-hours-aware past/future
/// extrapolation.
class ChartCoordinateMapper {
  /// Creates a [ChartCoordinateMapper].
  const ChartCoordinateMapper({
    required this.candles,
    required this.viewport,
    required this.timeframe,
    this.marketHours,
  });

  /// Ordered ascending candle series.
  final List<Candle> candles;

  /// Active viewport geometry and scale.
  final ChartViewport viewport;

  /// Active bar timeframe.
  final Timeframe timeframe;

  /// Optional market-hours calendar for session-aware extrapolation.
  final MarketHours? marketHours;

  /// Computes the inclusive range of [candles] intersecting [viewport.plotRect].
  ///
  /// Returns `null` when [candles] is empty or all candles lie off-screen.
  VisibleBarRange? visibleBarRange() {
    if (candles.isEmpty || viewport.plotRect.width <= 0) return null;

    final rawFirst = (viewport.leftBarIndex - 0.5).floor();
    final rawLast = (viewport.rightBarIndex + 0.5).ceil();

    final first = rawFirst.clamp(0, candles.length - 1);
    final last = rawLast.clamp(0, candles.length - 1);

    if (rawLast < 0 || rawFirst >= candles.length || first > last) {
      return null;
    }
    return VisibleBarRange(first, last);
  }

  /// Computes `(minLow, maxHigh)` over the visible range (or fallback window).
  (double, double) computeVisibleHighLow({
    double paddingFraction = 0.08,
  }) {
    if (candles.isEmpty) return (0.0, 100.0);

    final range = visibleBarRange();
    final start = range?.firstIndex ?? math.max(0, candles.length - 30);
    final end = range?.lastIndex ?? candles.length - 1;

    var minLow = double.infinity;
    var maxHigh = -double.infinity;
    for (var i = start; i <= end; i++) {
      final c = candles[i];
      if (c.low < minLow) minLow = c.low;
      if (c.high > maxHigh) maxHigh = c.high;
    }

    if (!minLow.isFinite || !maxHigh.isFinite) {
      return (0.0, 100.0);
    }

    var span = maxHigh - minLow;
    if (span <= 1e-9) {
      span = math.max(1.0, maxHigh.abs() * 0.02);
    }
    final pad = span * paddingFraction;
    return (minLow - pad, maxHigh + pad);
  }

  /// Finds the index of the candle closest to screen [x], clamped to
  /// `[0, candles.length - 1]`. Returns `-1` when [candles] is empty.
  int closestCandleIndexForX(double x) {
    if (candles.isEmpty) return -1;
    return viewport.barIndexForX(x).round().clamp(0, candles.length - 1);
  }

  /// Maps an arbitrary UTC timestamp [timestampMs] to screen X coordinate,
  /// interpolating within loaded [candles] and extrapolating into past or
  /// future whitespace (respecting [marketHours] when provided).
  double xOffsetByTime(int timestampMs) {
    if (candles.isEmpty) return viewport.plotRect.right;

    final first = candles.first;
    final last = candles.last;

    if (timestampMs < first.timestampMs) {
      final deltaBars = _barsBetween(first.timestampMs, timestampMs);
      return viewport.xForBarIndex(deltaBars);
    }

    if (timestampMs > last.timestampMs) {
      final deltaBars = _barsBetween(last.timestampMs, timestampMs);
      return viewport.xForBarIndex((candles.length - 1) + deltaBars);
    }

    // Binary search for exact or bracketing candles.
    var low = 0;
    var high = candles.length - 1;
    while (low <= high) {
      final mid = low + ((high - low) >> 1);
      final midTs = candles[mid].timestampMs;
      if (midTs == timestampMs) {
        return viewport.xForBarIndex(mid.toDouble());
      } else if (midTs < timestampMs) {
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }

    // `high` is the candle before `timestampMs`, `low` is after.
    final prevIdx = high.clamp(0, candles.length - 1);
    final nextIdx = low.clamp(0, candles.length - 1);
    if (prevIdx == nextIdx) {
      return viewport.xForBarIndex(prevIdx.toDouble());
    }

    final t0 = candles[prevIdx].timestampMs;
    final t1 = candles[nextIdx].timestampMs;
    final span = t1 - t0;
    final t = span <= 0 ? 0.0 : (timestampMs - t0) / span;
    return viewport.xForBarIndex(prevIdx + t);
  }

  /// Maps a screen X coordinate [x] back to an estimated UTC timestamp in
  /// milliseconds, interpolating between loaded bars and extrapolating in past
  /// or future whitespace.
  int timeByXOffset(double x) {
    if (candles.isEmpty) return 0;

    final barIdx = viewport.barIndexForX(x);
    if (barIdx < 0) {
      return _timestampAfterBars(candles.first.timestampMs, barIdx);
    }
    if (barIdx > candles.length - 1) {
      return _timestampAfterBars(
        candles.last.timestampMs,
        barIdx - (candles.length - 1),
      );
    }

    final lower = barIdx.floor().clamp(0, candles.length - 1);
    final upper = barIdx.ceil().clamp(0, candles.length - 1);
    if (lower == upper) {
      return candles[lower].timestampMs;
    }

    final frac = barIdx - lower;
    final t0 = candles[lower].timestampMs;
    final t1 = candles[upper].timestampMs;
    return t0 + ((t1 - t0) * frac).round();
  }

  double _barsBetween(int fromMs, int toMs) {
    final mh = marketHours;
    if (mh != null) {
      return mh.tradingBarsBetween(
        fromMs: fromMs,
        toMs: toMs,
        timeframe: timeframe,
      );
    }
    return (toMs - fromMs) / timeframe.durationMs;
  }

  int _timestampAfterBars(int anchorMs, double barDelta) {
    final mh = marketHours;
    if (mh != null) {
      return mh.timestampAfterTradingBars(
        anchorTimestampMs: anchorMs,
        barDelta: barDelta,
        timeframe: timeframe,
      );
    }
    return anchorMs + (barDelta * timeframe.durationMs).round();
  }
}
