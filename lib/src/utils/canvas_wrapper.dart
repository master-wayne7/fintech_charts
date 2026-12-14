import 'dart:math' as math;
import 'dart:ui';

/// Viewport-aware dashed segment and canvas helper utilities.
///
/// Clips line segments to the active [viewport] via Liang-Barsky before
/// stepping dashes so zoomed-in trendlines or horizontal rays spanning
/// thousands of off-screen logical pixels never waste CPU tessellating dashes
/// outside the visible canvas.
extension ViewportDashedCanvas on Canvas {
  /// Draws a dashed line from [p1] to [p2] clipped to [viewport].
  ///
  /// Returns `true` if any portion of the segment intersected [viewport] and
  /// was drawn.
  bool drawDashedLineViewportAware({
    required Offset p1,
    required Offset p2,
    required Rect viewport,
    required Paint paint,
    double dashLength = 5.0,
    double gapLength = 4.0,
  }) {
    assert(dashLength > 0, 'dashLength must be positive');
    assert(gapLength >= 0, 'gapLength must be non-negative');

    final clipped = clipSegmentToRect(p1, p2, viewport);
    if (clipped == null) return false;

    final start = clipped.$1;
    final end = clipped.$2;
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final totalLength = math.sqrt(dx * dx + dy * dy);
    if (totalLength <= 1e-6) return false;

    if (gapLength == 0) {
      drawLine(start, end, paint);
      return true;
    }

    final ux = dx / totalLength;
    final uy = dy / totalLength;
    final cycle = dashLength + gapLength;

    // Align dash phase to the original p1 origin so dashes don't swim when
    // panning the chart horizontally/vertically.
    final distFromOrigin = math.sqrt(
      (start.dx - p1.dx) * (start.dx - p1.dx) +
          (start.dy - p1.dy) * (start.dy - p1.dy),
    );
    final offset = distFromOrigin % cycle;
    var walked = 0.0;

    final path = Path();
    if (offset < dashLength) {
      final firstDashEnd = math.min(totalLength, dashLength - offset);
      path.moveTo(start.dx, start.dy);
      path.lineTo(
        start.dx + ux * firstDashEnd,
        start.dy + uy * firstDashEnd,
      );
      walked = (dashLength - offset) + gapLength;
    } else {
      walked = cycle - offset;
    }

    while (walked < totalLength) {
      final dashStart = walked;
      final dashEnd = math.min(totalLength, dashStart + dashLength);
      path.moveTo(start.dx + ux * dashStart, start.dy + uy * dashStart);
      path.lineTo(start.dx + ux * dashEnd, start.dy + uy * dashEnd);
      walked += cycle;
    }

    drawPath(path, paint);
    return true;
  }
}

/// Clips segment `(p1, p2)` against [rect] using Liang-Barsky.
///
/// Returns `null` when the segment lies completely outside [rect].
(Offset, Offset)? clipSegmentToRect(Offset p1, Offset p2, Rect rect) {
  final dx = p2.dx - p1.dx;
  final dy = p2.dy - p1.dy;

  var t0 = 0.0;
  var t1 = 1.0;

  bool clipEdge(double p, double q) {
    if (p == 0) {
      return q >= 0;
    }
    final r = q / p;
    if (p < 0) {
      if (r > t1) return false;
      if (r > t0) t0 = r;
    } else {
      if (r < t0) return false;
      if (r < t1) t1 = r;
    }
    return true;
  }

  if (!clipEdge(-dx, p1.dx - rect.left)) return null;
  if (!clipEdge(dx, rect.right - p1.dx)) return null;
  if (!clipEdge(-dy, p1.dy - rect.top)) return null;
  if (!clipEdge(dy, rect.bottom - p1.dy)) return null;

  return (
    Offset(p1.dx + t0 * dx, p1.dy + t0 * dy),
    Offset(p1.dx + t1 * dx, p1.dy + t1 * dy),
  );
}
