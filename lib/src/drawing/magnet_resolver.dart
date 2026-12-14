import 'dart:math' as math;
import 'dart:ui';

import '../core/chart_coordinates.dart';
import '../models/candle.dart';
import 'drawing_models.dart';
import 'drawing_types.dart';

/// Result of resolving a raw screen pointer location through [ChartMagnetResolver].
class MagnetResolution {
  /// Creates a [MagnetResolution].
  const MagnetResolution({
    required this.anchor,
    required this.screenOffset,
    required this.rawScreenOffset,
    required this.didSnap,
  });

  /// Resolved domain anchor (snapped when [didSnap] is true).
  final DrawingAnchorPoint anchor;

  /// Screen coordinate matching [anchor].
  final Offset screenOffset;

  /// Original unsnapped screen pointer coordinate preserved during drag.
  final Offset rawScreenOffset;

  /// Whether magnet snapping modified the coordinate.
  final bool didSnap;
}

/// Resolves screen pointer coordinates into domain anchors with optional Weak,
/// Strong, or Liquidity OHLC snapping.
abstract final class ChartMagnetResolver {
  /// Default pixel distance threshold for [ChartMagnetMode.weak].
  static const double defaultWeakThresholdPx = 24.0;

  /// Resolves [rawLocalOffset] using [mapper] and [mode].
  static MagnetResolution resolve({
    required Offset rawLocalOffset,
    required ChartCoordinateMapper mapper,
    required ChartMagnetMode mode,
    double weakThresholdPx = defaultWeakThresholdPx,
    String? label,
  }) {
    final candles = mapper.candles;
    final viewport = mapper.viewport;

    if (mode == ChartMagnetMode.off || candles.isEmpty) {
      final anchor = DrawingBarCoordinates.fromScreenOffset(
        rawLocalOffset,
        mapper,
        label: label,
      );
      return MagnetResolution(
        anchor: anchor,
        screenOffset: rawLocalOffset,
        rawScreenOffset: rawLocalOffset,
        didSnap: false,
      );
    }

    final barIdx = viewport.barIndexForX(rawLocalOffset.dx).round();
    if (barIdx < 0 || barIdx >= candles.length) {
      final anchor = DrawingBarCoordinates.fromScreenOffset(
        rawLocalOffset,
        mapper,
        label: label,
      );
      return MagnetResolution(
        anchor: anchor,
        screenOffset: rawLocalOffset,
        rawScreenOffset: rawLocalOffset,
        didSnap: false,
      );
    }

    final candle = candles[barIdx];
    final barX = viewport.xForBarIndex(barIdx.toDouble());
    final candidates = mode == ChartMagnetMode.liquidity
        ? _liquidityTargets(candles, barIdx)
        : <double>[candle.open, candle.high, candle.low, candle.close];

    var bestPrice = candidates.first;
    var bestY = viewport.yForPrice(bestPrice);
    var bestDistPx = (Offset(barX, bestY) - rawLocalOffset).distance;

    for (var i = 1; i < candidates.length; i++) {
      final p = candidates[i];
      final y = viewport.yForPrice(p);
      final d = (Offset(barX, y) - rawLocalOffset).distance;
      if (d < bestDistPx) {
        bestDistPx = d;
        bestPrice = p;
        bestY = y;
      }
    }

    if (mode == ChartMagnetMode.weak && bestDistPx > weakThresholdPx) {
      final anchor = DrawingBarCoordinates.fromScreenOffset(
        rawLocalOffset,
        mapper,
        label: label,
      );
      return MagnetResolution(
        anchor: anchor,
        screenOffset: rawLocalOffset,
        rawScreenOffset: rawLocalOffset,
        didSnap: false,
      );
    }

    final snappedOffset = Offset(barX, bestY);
    final anchor = DrawingAnchorPoint(
      timestampMs: candle.timestampMs,
      price: bestPrice,
      label: label,
    );
    return MagnetResolution(
      anchor: anchor,
      screenOffset: snappedOffset,
      rawScreenOffset: rawLocalOffset,
      didSnap: true,
    );
  }

  /// Collects local swing highs/lows within +/- 3 bars around [centerIdx],
  /// always including the bar's own high and low.
  static List<double> _liquidityTargets(List<Candle> candles, int centerIdx) {
    final c = candles[centerIdx];
    final targets = <double>[c.high, c.low];
    final start = math.max(1, centerIdx - 3);
    final end = math.min(candles.length - 2, centerIdx + 3);
    for (var i = start; i <= end; i++) {
      final cur = candles[i];
      final prev = candles[i - 1];
      final next = candles[i + 1];
      if (cur.high >= prev.high && cur.high >= next.high) {
        targets.add(cur.high);
      }
      if (cur.low <= prev.low && cur.low <= next.low) {
        targets.add(cur.low);
      }
    }
    return targets;
  }
}
