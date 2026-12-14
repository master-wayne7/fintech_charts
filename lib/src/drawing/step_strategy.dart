import 'drawing_types.dart';

/// Strategy defining how many interactive anchor placements a [DrawingType]
/// requires during creation and when placement completes.
sealed class DrawingBuilderStepStrategy {
  /// Creates a [DrawingBuilderStepStrategy].
  const DrawingBuilderStepStrategy();

  /// Required fixed anchor count, or `null` for open-ended multi-point tools.
  int? get requiredPointCount;

  /// Whether this tool accepts continuous drag strokes (e.g. freehand brush).
  bool get isFreehandStroke => false;

  /// Whether adding a point at current [placedCount] completes the drawing.
  bool shouldCommitAfterAdd(int placedCount);

  /// Human-readable guidance prompt for the current [placedCount].
  String stepPrompt(int placedCount);
}

/// Strategy for single-click drawings (horizontal line/ray, vertical line,
/// text, arrow mark, anchored VWAP).
final class OnePointDrawingStepStrategy extends DrawingBuilderStepStrategy {
  /// Creates a [OnePointDrawingStepStrategy].
  const OnePointDrawingStepStrategy();

  @override
  int get requiredPointCount => 1;

  @override
  bool shouldCommitAfterAdd(int placedCount) => placedCount >= 1;

  @override
  String stepPrompt(int placedCount) => 'Tap chart to place';
}

/// Strategy for 2-anchor drawings (trendline, ray, extended line, rectangle,
/// circle, fib retracement, long/short position, measure, range).
final class TwoPointDrawingStepStrategy extends DrawingBuilderStepStrategy {
  /// Creates a [TwoPointDrawingStepStrategy].
  const TwoPointDrawingStepStrategy();

  @override
  int get requiredPointCount => 2;

  @override
  bool shouldCommitAfterAdd(int placedCount) => placedCount >= 2;

  @override
  String stepPrompt(int placedCount) {
    final step = placedCount + 1;
    return step <= 1 ? 'Place start point (1/2)' : 'Place end point (2/2)';
  }
}

/// Strategy for 3-anchor drawings (parallel channel, triangle, fib extension,
/// Gann fan / Elliot correction ABC).
final class ThreePointDrawingStepStrategy extends DrawingBuilderStepStrategy {
  /// Creates a [ThreePointDrawingStepStrategy].
  const ThreePointDrawingStepStrategy();

  @override
  int get requiredPointCount => 3;

  @override
  bool shouldCommitAfterAdd(int placedCount) => placedCount >= 3;

  @override
  String stepPrompt(int placedCount) => 'Place point ${placedCount + 1} of 3';
}

/// Strategy for fixed `N`-anchor drawings such as Elliot Waves (5-point Impulse,
/// 4-point Double Combo, 5/6-point Triangle & Triple Combo).
final class FixedPointDrawingStepStrategy extends DrawingBuilderStepStrategy {
  /// Creates a [FixedPointDrawingStepStrategy] requiring [pointCount] anchors.
  const FixedPointDrawingStepStrategy(this.pointCount)
      : assert(pointCount >= 1);

  /// Exact number of anchors required to complete the drawing.
  final int pointCount;

  @override
  int get requiredPointCount => pointCount;

  @override
  bool shouldCommitAfterAdd(int placedCount) => placedCount >= pointCount;

  @override
  String stepPrompt(int placedCount) =>
      'Place point ${placedCount + 1} of $pointCount';
}

/// Strategy for open-ended polyline (`path`) or continuous freehand (`brush`)
/// drawings.
final class MultiPointDrawingStepStrategy extends DrawingBuilderStepStrategy {
  /// Creates a [MultiPointDrawingStepStrategy].
  const MultiPointDrawingStepStrategy({
    this.isFreehand = false,
    this.minPoints = 2,
  }) : assert(minPoints >= 2);

  /// Whether points are sampled continuously during pointer drag and finished
  /// on pointer release.
  final bool isFreehand;

  /// Minimum points required before manual finish.
  final int minPoints;

  @override
  int? get requiredPointCount => null;

  @override
  bool get isFreehandStroke => isFreehand;

  @override
  bool shouldCommitAfterAdd(int placedCount) => false;

  @override
  String stepPrompt(int placedCount) {
    if (isFreehand) return 'Drag to draw freehand';
    if (placedCount == 0) return 'Click to start path';
    return 'Click next point or double-tap to finish ($placedCount pts)';
  }
}

/// Maps every [DrawingType] to its corresponding [DrawingBuilderStepStrategy].
abstract final class DrawingStepStrategyRegistry {
  static const OnePointDrawingStepStrategy _one =
      OnePointDrawingStepStrategy();
  static const TwoPointDrawingStepStrategy _two =
      TwoPointDrawingStepStrategy();
  static const ThreePointDrawingStepStrategy _three =
      ThreePointDrawingStepStrategy();
  static const FixedPointDrawingStepStrategy _four =
      FixedPointDrawingStepStrategy(4);
  static const FixedPointDrawingStepStrategy _five =
      FixedPointDrawingStepStrategy(5);
  static const FixedPointDrawingStepStrategy _six =
      FixedPointDrawingStepStrategy(6);
  static const MultiPointDrawingStepStrategy _path =
      MultiPointDrawingStepStrategy();
  static const MultiPointDrawingStepStrategy _brush =
      MultiPointDrawingStepStrategy(isFreehand: true);

  /// Returns the placement strategy for [type], or `null` for cursor tools.
  static DrawingBuilderStepStrategy? strategyFor(DrawingType type) {
    return switch (type) {
      DrawingType.pointerCursor || DrawingType.crosshair => null,
      DrawingType.horizontalLine ||
      DrawingType.horizontalRay ||
      DrawingType.verticalLine ||
      DrawingType.text ||
      DrawingType.anchorText ||
      DrawingType.arrowMarkUp ||
      DrawingType.arrowMarkDown ||
      DrawingType.anchoredVwap =>
        _one,
      DrawingType.trendline ||
      DrawingType.ray ||
      DrawingType.extendedLine ||
      DrawingType.arrow ||
      DrawingType.fibonacciRetracement ||
      DrawingType.gannBox ||
      DrawingType.gannFan ||
      DrawingType.gannSquare ||
      DrawingType.gannSquareFixed ||
      DrawingType.rectangle ||
      DrawingType.circle ||
      DrawingType.measure ||
      DrawingType.priceRange ||
      DrawingType.dateRange ||
      DrawingType.datePriceRange ||
      DrawingType.longPosition ||
      DrawingType.shortPosition =>
        _two,
      DrawingType.parallelChannel ||
      DrawingType.fibonacciExtension ||
      DrawingType.triangle =>
        _three,
      DrawingType.elliotCorrection => _four, // 0, A, B, C (4 anchors)
      DrawingType.elliotDoubleCombo => _five, // 0, W, X, Y, Z? -> 0, W, X, Y (4) or 5
      DrawingType.elliotImpulse || DrawingType.elliotTriangle => _six, // 0,1,2,3,4,5 (6 anchors)
      DrawingType.elliotTripleCombo => _six,
      DrawingType.path => _path,
      DrawingType.brush => _brush,
    };
  }
}
