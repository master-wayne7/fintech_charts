import 'dart:math' as math;
import 'dart:ui';

import '../core/chart_coordinates.dart';
import 'drawing_models.dart';
import 'drawing_types.dart';

/// Which part of a drawing was hit by a pointer test.
enum DrawingHitPart {
  /// One of the draggable control anchors (`anchorIndex` is set).
  anchor,

  /// The body, segment, border, or interior of the drawing.
  body,
}

/// Result returned by [DrawingHitTester.hitTestAll].
class DrawingHitResult {
  /// Creates a [DrawingHitResult].
  const DrawingHitResult({
    required this.drawing,
    required this.part,
    this.anchorIndex,
    required this.distancePx,
  });

  /// Hit drawing.
  final ChartDrawingData drawing;

  /// Whether an anchor handle or body was hit.
  final DrawingHitPart part;

  /// Index inside `drawing.anchors` when [part] is [DrawingHitPart.anchor].
  final int? anchorIndex;

  /// Euclidean pixel distance from pointer to hit geometry.
  final double distancePx;
}

/// Geometric hit-tester for chart drawings and anchor handles.
abstract final class DrawingHitTester {
  /// Returns a pointer-device-appropriate hit threshold in logical pixels.
  static double pointHitTestThresholdForKind(PointerDeviceKind kind) {
    return switch (kind) {
      PointerDeviceKind.touch || PointerDeviceKind.stylus => 22.0,
      PointerDeviceKind.mouse ||
      PointerDeviceKind.trackpad ||
      PointerDeviceKind.invertedStylus ||
      PointerDeviceKind.unknown =>
        10.0,
    };
  }

  /// Finds the topmost hit among [drawings] (ordered ascending by `zIndex`,
  /// tested from top to bottom).
  static DrawingHitResult? hitTestAll({
    required Offset position,
    required List<ChartDrawingData> drawings,
    required ChartCoordinateMapper mapper,
    PointerDeviceKind kind = PointerDeviceKind.touch,
    String? selectedDrawingId,
    bool ignoreLocked = false,
    bool assumeSortedAscending = false,
  }) {
    if (drawings.isEmpty) return null;
    final threshold = pointHitTestThresholdForKind(kind);
    final orderedAsc = assumeSortedAscending
        ? drawings
        : (List<ChartDrawingData>.of(drawings)
          ..sort((a, b) => a.zIndex.compareTo(b.zIndex)));

    // Prioritize the currently selected drawing's anchor handles first so
    // closely overlapping drawings don't steal handle drags.
    if (selectedDrawingId != null) {
      for (var i = orderedAsc.length - 1; i >= 0; i--) {
        final d = orderedAsc[i];
        if (d.id == selectedDrawingId &&
            !d.isHidden &&
            (!ignoreLocked || !d.locked)) {
          final handleHit = _hitTestHandles(position, d, mapper, threshold);
          if (handleHit != null) return handleHit;
        }
      }
    }

    for (var i = orderedAsc.length - 1; i >= 0; i--) {
      final d = orderedAsc[i];
      if (d.isHidden || (ignoreLocked && d.locked)) continue;

      final handleHit = _hitTestHandles(position, d, mapper, threshold);
      if (handleHit != null) return handleHit;

      final bodyHit = _hitTestBody(position, d, mapper, threshold);
      if (bodyHit != null) return bodyHit;
    }

    return null;
  }

  static DrawingHitResult? _hitTestHandles(
    Offset pos,
    ChartDrawingData d,
    ChartCoordinateMapper mapper,
    double threshold,
  ) {
    final anchors = d.anchors;
    if (anchors.isEmpty) return null;

    var bestIdx = -1;
    var bestDist = double.infinity;
    final vp = mapper.viewport;
    for (var i = 0; i < anchors.length; i++) {
      final a = anchors[i];
      final x = mapper.xOffsetByTime(a.timestampMs);
      final y = vp.yForPrice(a.price);
      if (!x.isFinite || !y.isFinite) continue;
      final dx = x - pos.dx;
      final dy = y - pos.dy;
      if (dx.abs() > threshold || dy.abs() > threshold) continue;
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist <= threshold && dist < bestDist) {
        bestDist = dist;
        bestIdx = i;
      }
    }

    if (bestIdx >= 0) {
      return DrawingHitResult(
        drawing: d,
        part: DrawingHitPart.anchor,
        anchorIndex: bestIdx,
        distancePx: bestDist,
      );
    }
    return null;
  }

  static DrawingHitResult? _hitTestBody(
    Offset pos,
    ChartDrawingData d,
    ChartCoordinateMapper mapper,
    double threshold,
  ) {
    if (d.anchors.isEmpty) return null;
    final pts = DrawingBarCoordinates.toScreenOffsets(d.anchors, mapper);
    final plotRect = mapper.viewport.plotRect;
    final lineThreshold = math.max(threshold * 0.75, d.style.strokeWidth + 4.0);

    switch (d.type) {
      case DrawingType.pointerCursor || DrawingType.crosshair:
        return null;

      case DrawingType.horizontalLine:
        final dist = (pos.dy - pts[0].dy).abs();
        if (dist <= lineThreshold &&
            pos.dx >= plotRect.left &&
            pos.dx <= plotRect.right) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: dist,
          );
        }
        return null;

      case DrawingType.horizontalRay:
        if (pos.dx < pts[0].dx - lineThreshold) return null;
        final dist = (pos.dy - pts[0].dy).abs();
        if (dist <= lineThreshold) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: dist,
          );
        }
        return null;

      case DrawingType.verticalLine:
        final dist = (pos.dx - pts[0].dx).abs();
        if (dist <= lineThreshold &&
            pos.dy >= plotRect.top &&
            pos.dy <= plotRect.bottom) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: dist,
          );
        }
        return null;

      case DrawingType.trendline || DrawingType.arrow:
        if (pts.length < 2) return null;
        final dist = distanceToSegment(pos, pts[0], pts[1]);
        if (dist <= lineThreshold) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: dist,
          );
        }
        return null;

      case DrawingType.ray:
        if (pts.length < 2) return null;
        final dist = distanceToRay(pos, pts[0], pts[1]);
        if (dist <= lineThreshold) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: dist,
          );
        }
        return null;

      case DrawingType.extendedLine:
        if (pts.length < 2) return null;
        final dist = distanceToInfiniteLine(pos, pts[0], pts[1]);
        if (dist <= lineThreshold) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: dist,
          );
        }
        return null;

      case DrawingType.rectangle ||
            DrawingType.fibonacciRetracement ||
            DrawingType.gannBox ||
            DrawingType.gannSquare ||
            DrawingType.gannSquareFixed ||
            DrawingType.measure ||
            DrawingType.priceRange ||
            DrawingType.dateRange ||
            DrawingType.datePriceRange ||
            DrawingType.longPosition ||
            DrawingType.shortPosition:
        if (pts.length < 2) return null;
        final rect = Rect.fromPoints(pts[0], pts[1]);
        if (d.style.showBackground &&
            rect.inflate(lineThreshold * 0.5).contains(pos)) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: 0.0,
          );
        }
        final borderDist = _distanceToRectBorder(pos, rect);
        if (borderDist <= lineThreshold) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: borderDist,
          );
        }
        return null;

      case DrawingType.circle:
        if (pts.length < 2) return null;
        final radius = (pts[1] - pts[0]).distance;
        final distFromCenter = (pos - pts[0]).distance;
        if (d.style.showBackground && distFromCenter <= radius) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: 0.0,
          );
        }
        final ringDist = (distFromCenter - radius).abs();
        if (ringDist <= lineThreshold) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: ringDist,
          );
        }
        return null;

      case DrawingType.triangle:
        if (pts.length < 3) return null;
        if (d.style.showBackground && _isPointInTriangle(pos, pts[0], pts[1], pts[2])) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: 0.0,
          );
        }
        final d0 = distanceToSegment(pos, pts[0], pts[1]);
        final d1 = distanceToSegment(pos, pts[1], pts[2]);
        final d2 = distanceToSegment(pos, pts[2], pts[0]);
        final minDist = math.min(d0, math.min(d1, d2));
        if (minDist <= lineThreshold) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: minDist,
          );
        }
        return null;

      case DrawingType.parallelChannel:
        if (pts.length < 3) return null;
        final p0 = pts[0];
        final p1 = pts[1];
        final offsetVec = pts[2] - p0;
        final p2 = p0 + offsetVec;
        final p3 = p1 + offsetVec;
        final dTop = distanceToSegment(pos, p0, p1);
        final dBot = distanceToSegment(pos, p2, p3);
        final minEdge = math.min(dTop, dBot);
        if (minEdge <= lineThreshold) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: minEdge,
          );
        }
        if (d.style.showBackground &&
            (_isPointInTriangle(pos, p0, p1, p3) ||
                _isPointInTriangle(pos, p0, p3, p2))) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: 0.0,
          );
        }
        return null;

      case DrawingType.fibonacciExtension ||
            DrawingType.elliotImpulse ||
            DrawingType.elliotCorrection ||
            DrawingType.elliotTriangle ||
            DrawingType.elliotDoubleCombo ||
            DrawingType.elliotTripleCombo ||
            DrawingType.brush ||
            DrawingType.path ||
            DrawingType.gannFan:
        if (pts.length < 2) return null;
        var minSegDist = double.infinity;
        for (var i = 1; i < pts.length; i++) {
          final sd = distanceToSegment(pos, pts[i - 1], pts[i]);
          if (sd < minSegDist) minSegDist = sd;
        }
        if (minSegDist <= lineThreshold) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: minSegDist,
          );
        }
        return null;

      case DrawingType.text ||
            DrawingType.anchorText ||
            DrawingType.arrowMarkUp ||
            DrawingType.arrowMarkDown ||
            DrawingType.anchoredVwap:
        final dist = (pos - pts[0]).distance;
        if (dist <= math.max(threshold, 20.0)) {
          return DrawingHitResult(
            drawing: d,
            part: DrawingHitPart.body,
            distancePx: dist,
          );
        }
        return null;
    }
  }

  /// Distance from point [p] to finite segment `[a, b]`.
  static double distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lenSq <= 1e-9) return (p - a).distance;
    final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lenSq)
        .clamp(0.0, 1.0);
    final proj = Offset(a.dx + t * ab.dx, a.dy + t * ab.dy);
    return (p - proj).distance;
  }

  /// Distance from point [p] to ray starting at [a] passing through [b].
  static double distanceToRay(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lenSq <= 1e-9) return (p - a).distance;
    final t = math.max(
      0.0,
      ((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lenSq,
    );
    final proj = Offset(a.dx + t * ab.dx, a.dy + t * ab.dy);
    return (p - proj).distance;
  }

  /// Distance from point [p] to infinite line through [a] and [b].
  static double distanceToInfiniteLine(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final len = ab.distance;
    if (len <= 1e-9) return (p - a).distance;
    return ((ab.dx * (a.dy - p.dy)) - ((a.dx - p.dx) * ab.dy)).abs() / len;
  }

  static double _distanceToRectBorder(Offset p, Rect r) {
    final dTop = distanceToSegment(p, r.topLeft, r.topRight);
    final dBottom = distanceToSegment(p, r.bottomLeft, r.bottomRight);
    final dLeft = distanceToSegment(p, r.topLeft, r.bottomLeft);
    final dRight = distanceToSegment(p, r.topRight, r.bottomRight);
    return math.min(math.min(dTop, dBottom), math.min(dLeft, dRight));
  }

  static bool _isPointInTriangle(Offset p, Offset a, Offset b, Offset c) {
    final d1 = _sign(p, a, b);
    final d2 = _sign(p, b, c);
    final d3 = _sign(p, c, a);
    final hasNeg = (d1 < 0) || (d2 < 0) || (d3 < 0);
    final hasPos = (d1 > 0) || (d2 > 0) || (d3 > 0);
    return !(hasNeg && hasPos);
  }

  static double _sign(Offset p1, Offset p2, Offset p3) {
    return (p1.dx - p3.dx) * (p2.dy - p3.dy) -
        (p2.dx - p3.dx) * (p1.dy - p3.dy);
  }
}
