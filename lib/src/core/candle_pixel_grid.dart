import 'dart:math' as math;

/// Physical-pixel-aligned candle geometry metrics for a given bar spacing and
/// device pixel ratio.
class CandlePixelLayout {
  /// Creates a [CandlePixelLayout].
  const CandlePixelLayout({
    required this.barSpacing,
    required this.candleWidth,
    required this.gapWidth,
    required this.wickWidth,
    required this.devicePixelRatio,
  });

  /// Logical distance between consecutive bar centers (`candleWidth + gapWidth`).
  final double barSpacing;

  /// Physical-pixel-snapped candle body width in logical pixels.
  final double candleWidth;

  /// Remaining space between adjacent candle bodies in logical pixels.
  final double gapWidth;

  /// Physical-pixel-snapped wick stroke width in logical pixels.
  final double wickWidth;

  /// Device pixel ratio used to compute alignment.
  final double devicePixelRatio;
}

/// Computes crisp physical-pixel-aligned coordinates and candle dimensions so
/// continuous panning and zooming never cause sub-pixel shimmer.
abstract final class CandlePixelGrid {
  /// Snaps [logicalCoord] to the nearest physical pixel edge for
  /// [devicePixelRatio].
  static double snapToPixel(double logicalCoord, double devicePixelRatio) {
    if (devicePixelRatio <= 0) return logicalCoord;
    return (logicalCoord * devicePixelRatio).roundToDouble() / devicePixelRatio;
  }

  /// Snaps [logicalCoord] to the center of a physical pixel (useful for 1px
  /// hairlines and centered candle wicks when physical stroke width is odd).
  static double snapToPixelCenter(
    double logicalCoord,
    double devicePixelRatio, {
    double strokeWidth = 1.0,
  }) {
    if (devicePixelRatio <= 0) return logicalCoord;
    final physicalStroke = (strokeWidth * devicePixelRatio).round().clamp(1, 100);
    if (physicalStroke.isOdd) {
      return ((logicalCoord * devicePixelRatio).floorToDouble() + 0.5) /
          devicePixelRatio;
    }
    return snapToPixel(logicalCoord, devicePixelRatio);
  }

  /// Computes crisp [CandlePixelLayout] from [barSpacing] and
  /// [devicePixelRatio].
  static CandlePixelLayout computeLayout({
    required double barSpacing,
    required double devicePixelRatio,
    double bodyFillRatio = 0.72,
    double minWickWidth = 1.0,
  }) {
    final dpr = devicePixelRatio > 0 ? devicePixelRatio : 1.0;
    final safeSpacing = math.max(1.0 / dpr, barSpacing);

    // Reserve at least 1 physical pixel gap when spacing allows >= 3px.
    final rawPhysicalSlot = math.max(1, (safeSpacing * dpr).round());
    final rawPhysicalBody = (rawPhysicalSlot * bodyFillRatio).floor();
    final physicalBody = rawPhysicalSlot >= 3
        ? rawPhysicalBody.clamp(1, rawPhysicalSlot - 1)
        : math.max(1, rawPhysicalSlot);

    final candleWidth = physicalBody / dpr;
    final snappedSpacing = rawPhysicalSlot / dpr;
    final gapWidth = math.max(0.0, snappedSpacing - candleWidth);

    final targetPhysicalWick = math.max(
      (minWickWidth * dpr).round(),
      1,
    );
    final wickWidth = math.min(
      candleWidth,
      targetPhysicalWick / dpr,
    );

    return CandlePixelLayout(
      barSpacing: safeSpacing,
      candleWidth: candleWidth,
      gapWidth: gapWidth,
      wickWidth: wickWidth,
      devicePixelRatio: dpr,
    );
  }
}
