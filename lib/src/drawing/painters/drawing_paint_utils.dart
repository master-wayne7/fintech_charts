import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../utils/canvas_wrapper.dart';
import '../../utils/text_painter_cache.dart';
import '../drawing_types.dart';

/// Shared viewport-aware stroke, fill, arrow, and label-badge helpers used
/// across all specialized drawing painters.
abstract final class DrawingPaintUtils {
  /// Draws a viewport-clipped segment `[a, b]` using [style].
  static void drawStyledSegment(
    Canvas canvas,
    Offset a,
    Offset b,
    Rect viewport,
    Paint paint,
    ChartDrawLineStyle style,
  ) {
    switch (style) {
      case ChartDrawLineStyle.solid:
        final clipped = clipSegmentToRect(a, b, viewport);
        if (clipped != null) {
          canvas.drawLine(clipped.$1, clipped.$2, paint);
        }
      case ChartDrawLineStyle.dashed:
        canvas.drawDashedLineViewportAware(
          p1: a,
          p2: b,
          viewport: viewport,
          paint: paint,
          dashLength: 7.0,
          gapLength: 5.0,
        );
      case ChartDrawLineStyle.dotted:
        canvas.drawDashedLineViewportAware(
          p1: a,
          p2: b,
          viewport: viewport,
          paint: paint,
          dashLength: 2.0,
          gapLength: 4.0,
        );
    }
  }

  /// Draws the 4 edges of [rect] clipped to [viewport].
  static void drawStyledRect(
    Canvas canvas,
    Rect rect,
    Rect viewport,
    Paint paint,
    ChartDrawLineStyle style,
  ) {
    drawStyledSegment(
      canvas,
      rect.topLeft,
      rect.topRight,
      viewport,
      paint,
      style,
    );
    drawStyledSegment(
      canvas,
      rect.topRight,
      rect.bottomRight,
      viewport,
      paint,
      style,
    );
    drawStyledSegment(
      canvas,
      rect.bottomRight,
      rect.bottomLeft,
      viewport,
      paint,
      style,
    );
    drawStyledSegment(
      canvas,
      rect.bottomLeft,
      rect.topLeft,
      viewport,
      paint,
      style,
    );
  }

  /// Draws an arrowhead at [tip] oriented along `(start -> tip)`.
  static void drawArrowHead(
    Canvas canvas,
    Offset start,
    Offset tip,
    Paint paint, {
    double headLength = 12.0,
    double spreadRad = 0.45,
  }) {
    final angle = math.atan2(tip.dy - start.dy, tip.dx - start.dx);
    final p1 = Offset(
      tip.dx - headLength * math.cos(angle - spreadRad),
      tip.dy - headLength * math.sin(angle - spreadRad),
    );
    final p2 = Offset(
      tip.dx - headLength * math.cos(angle + spreadRad),
      tip.dy - headLength * math.sin(angle + spreadRad),
    );
    canvas.drawLine(tip, p1, paint);
    canvas.drawLine(tip, p2, paint);
  }

  /// Projects ray `(origin -> through)` far outside [bounds] for clipping.
  static Offset projectToBounds(Offset origin, Offset through, Rect bounds) {
    final dir = through - origin;
    final len = dir.distance;
    if (len < 1e-6) return through;
    final scale = (bounds.width + bounds.height) * 2.0 / len;
    return origin + dir * math.max(1.0, scale);
  }

  /// Draws a compact rounded pill badge containing [text] centered around
  /// [anchor] (clamped inside [clampInsideBounds] when provided).
  static void drawLabelBadge({
    required Canvas canvas,
    required ChartTextPainterCache textCache,
    required String text,
    required Offset anchor,
    required TextStyle textStyle,
    required Color backgroundColor,
    Color? borderColor,
    Rect? clampInsideBounds,
    EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    double radius = 4.0,
  }) {
    if (text.isEmpty) return;
    final tp = textCache.obtain(text, textStyle);
    final w = tp.width + padding.horizontal;
    final h = tp.height + padding.vertical;
    var left = anchor.dx - w * 0.5;
    var top = anchor.dy - h * 0.5;

    if (clampInsideBounds != null) {
      left = left
          .clamp(
            clampInsideBounds.left + 2.0,
            math.max(
              clampInsideBounds.left + 2.0,
              clampInsideBounds.right - w - 2.0,
            ),
          )
          .toDouble();
      top = top
          .clamp(
            clampInsideBounds.top + 2.0,
            math.max(
              clampInsideBounds.top + 2.0,
              clampInsideBounds.bottom - h - 2.0,
            ),
          )
          .toDouble();
    }

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, w, h),
      Radius.circular(radius),
    );
    canvas.drawRRect(rrect, Paint()..color = backgroundColor);
    if (borderColor != null) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }
    tp.paint(canvas, Offset(left + padding.left, top + padding.top));
  }
}
