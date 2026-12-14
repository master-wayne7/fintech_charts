import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../core/axis_calculator.dart';
import '../../core/chart_coordinates.dart';
import '../../models/chart_theme.dart';
import '../../utils/text_painter_cache.dart';
import '../drawing_models.dart';
import '../drawing_types.dart';
import '../math/drawing_math.dart';
import 'drawing_paint_utils.dart';

/// Paints Fibonacci Retracements/Extensions and Gann Box/Fan/Square tools.
abstract final class FibAndGannPainter {
  /// Paints [drawing] if it belongs to the Fibonacci or Gann tool family.
  static void paint({
    required Canvas canvas,
    required Rect plotRect,
    required ChartCoordinateMapper mapper,
    required ChartDrawingData drawing,
    required List<Offset> pts,
    required Paint strokePaint,
    required FintechChartTheme theme,
    required ChartTextPainterCache textCache,
    required int decimalPlaces,
  }) {
    if (pts.length < 2) return;

    switch (drawing.type) {
      case DrawingType.fibonacciRetracement:
        _paintFibRetracement(
          canvas: canvas,
          plotRect: plotRect,
          viewport: mapper.viewport,
          drawing: drawing,
          pts: pts,
          strokePaint: strokePaint,
          theme: theme,
          textCache: textCache,
          decimalPlaces: decimalPlaces,
        );

      case DrawingType.fibonacciExtension:
        _paintFibExtension(
          canvas: canvas,
          plotRect: plotRect,
          viewport: mapper.viewport,
          drawing: drawing,
          pts: pts,
          strokePaint: strokePaint,
          theme: theme,
          textCache: textCache,
          decimalPlaces: decimalPlaces,
        );

      case DrawingType.gannBox:
        _paintGannBox(
          canvas: canvas,
          plotRect: plotRect,
          drawing: drawing,
          pts: pts,
          strokePaint: strokePaint,
          theme: theme,
          textCache: textCache,
        );

      case DrawingType.gannFan:
        _paintGannFan(
          canvas: canvas,
          plotRect: plotRect,
          pts: pts,
          strokePaint: strokePaint,
          theme: theme,
          textCache: textCache,
        );

      case DrawingType.gannSquare || DrawingType.gannSquareFixed:
        _paintGannSquare(
          canvas: canvas,
          plotRect: plotRect,
          drawing: drawing,
          pts: pts,
          strokePaint: strokePaint,
          fixedAspect: drawing.type == DrawingType.gannSquareFixed,
        );

      default:
        break;
    }
  }

  static void _paintFibRetracement({
    required Canvas canvas,
    required Rect plotRect,
    required ChartViewport viewport,
    required ChartDrawingData drawing,
    required List<Offset> pts,
    required Paint strokePaint,
    required FintechChartTheme theme,
    required ChartTextPainterCache textCache,
    required int decimalPlaces,
  }) {
    final left = math.min(pts[0].dx, pts[1].dx);
    final right = math.max(pts[0].dx, pts[1].dx);
    if (right < plotRect.left || left > plotRect.right) return;

    // Diagonal anchor guide
    final guidePaint = Paint()
      ..color = drawing.style.color.withValues(alpha: 0.55)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    DrawingPaintUtils.drawStyledSegment(
      canvas,
      pts[0],
      pts[1],
      plotRect,
      guidePaint,
      ChartDrawLineStyle.dashed,
    );

    final levels = FibonacciMath.computeRetracement(
      startPrice: drawing.anchors[0].price,
      endPrice: drawing.anchors[1].price,
    );

    for (var i = 0; i < levels.length; i++) {
      final lvl = levels[i];
      final y = viewport.yForPrice(lvl.price);
      if (i > 0 && drawing.style.showBackground) {
        final prevY = viewport.yForPrice(levels[i - 1].price);
        final band = Rect.fromLTRB(
          left,
          math.min(y, prevY),
          right,
          math.max(y, prevY),
        );
        if (band.overlaps(plotRect)) {
          canvas.drawRect(
            band.intersect(plotRect),
            Paint()..color = lvl.color.withValues(alpha: 0.08),
          );
        }
      }

      if (y >= plotRect.top - 4 && y <= plotRect.bottom + 4) {
        final linePaint = Paint()
          ..color = lvl.color
          ..strokeWidth = drawing.style.strokeWidth
          ..style = PaintingStyle.stroke;
        DrawingPaintUtils.drawStyledSegment(
          canvas,
          Offset(left, y),
          Offset(right, y),
          plotRect,
          linePaint,
          drawing.style.lineStyle,
        );

        final label =
            '${lvl.ratio.toStringAsFixed(3)} (${AxisTickCalculator.formatPrice(lvl.price, decimalPlaces: decimalPlaces)})';
        final tp = textCache.obtain(
          label,
          theme.axisTextStyle.copyWith(color: lvl.color, fontSize: 10),
        );
        if (left + tp.width < plotRect.right) {
          tp.paint(
            canvas,
            Offset(math.max(plotRect.left + 4, left + 4), y - tp.height - 2),
          );
        }
      }
    }
  }

  static void _paintFibExtension({
    required Canvas canvas,
    required Rect plotRect,
    required ChartViewport viewport,
    required ChartDrawingData drawing,
    required List<Offset> pts,
    required Paint strokePaint,
    required FintechChartTheme theme,
    required ChartTextPainterCache textCache,
    required int decimalPlaces,
  }) {
    // Draw impulse + retracement legs.
    final legPaint = Paint()
      ..color = drawing.style.color.withValues(alpha: 0.7)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    DrawingPaintUtils.drawStyledSegment(
      canvas,
      pts[0],
      pts[1],
      plotRect,
      legPaint,
      ChartDrawLineStyle.dashed,
    );
    if (pts.length < 3) return;
    DrawingPaintUtils.drawStyledSegment(
      canvas,
      pts[1],
      pts[2],
      plotRect,
      legPaint,
      ChartDrawLineStyle.dashed,
    );

    final levels = FibonacciMath.computeExtension(
      p0: drawing.anchors[0].price,
      p1: drawing.anchors[1].price,
      p2: drawing.anchors[2].price,
    );
    final left = pts[2].dx;
    final right = math.max(left + 120.0, plotRect.right);

    for (final lvl in levels) {
      final y = viewport.yForPrice(lvl.price);
      if (y < plotRect.top - 4 || y > plotRect.bottom + 4) continue;
      final linePaint = Paint()
        ..color = lvl.color
        ..strokeWidth = drawing.style.strokeWidth
        ..style = PaintingStyle.stroke;
      DrawingPaintUtils.drawStyledSegment(
        canvas,
        Offset(left, y),
        Offset(right, y),
        plotRect,
        linePaint,
        drawing.style.lineStyle,
      );
      final tp = textCache.obtain(
        '${lvl.ratio.toStringAsFixed(3)} (${AxisTickCalculator.formatPrice(lvl.price, decimalPlaces: decimalPlaces)})',
        theme.axisTextStyle.copyWith(color: lvl.color, fontSize: 10),
      );
      tp.paint(
        canvas,
        Offset(math.max(plotRect.left + 4, left + 4), y - tp.height - 2),
      );
    }
  }

  static void _paintGannBox({
    required Canvas canvas,
    required Rect plotRect,
    required ChartDrawingData drawing,
    required List<Offset> pts,
    required Paint strokePaint,
    required FintechChartTheme theme,
    required ChartTextPainterCache textCache,
  }) {
    final rect = Rect.fromPoints(pts[0], pts[1]);
    if (!rect.overlaps(plotRect)) return;

    if (drawing.style.showBackground) {
      canvas.drawRect(rect, Paint()..color = drawing.style.fillColor);
    }
    DrawingPaintUtils.drawStyledRect(
      canvas,
      rect,
      plotRect,
      strokePaint,
      drawing.style.lineStyle,
    );

    final gridPaint = Paint()
      ..color = drawing.style.color.withValues(alpha: 0.45)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    for (final r in GannMath.defaultBoxRatios) {
      if (r <= 0 || r >= 1) continue;
      final x = rect.left + rect.width * r;
      final y = rect.top + rect.height * r;
      DrawingPaintUtils.drawStyledSegment(
        canvas,
        Offset(x, rect.top),
        Offset(x, rect.bottom),
        plotRect,
        gridPaint,
        ChartDrawLineStyle.dashed,
      );
      DrawingPaintUtils.drawStyledSegment(
        canvas,
        Offset(rect.left, y),
        Offset(rect.right, y),
        plotRect,
        gridPaint,
        ChartDrawLineStyle.dashed,
      );
      final tp = textCache.obtain(
        r.toStringAsFixed(2),
        theme.axisTextStyle.copyWith(fontSize: 9),
      );
      tp.paint(canvas, Offset(rect.left + 3, y - tp.height - 1));
    }

    // Diagonals
    DrawingPaintUtils.drawStyledSegment(
      canvas,
      rect.topLeft,
      rect.bottomRight,
      plotRect,
      gridPaint,
      ChartDrawLineStyle.solid,
    );
    DrawingPaintUtils.drawStyledSegment(
      canvas,
      rect.bottomLeft,
      rect.topRight,
      plotRect,
      gridPaint,
      ChartDrawLineStyle.solid,
    );
  }

  static void _paintGannFan({
    required Canvas canvas,
    required Rect plotRect,
    required List<Offset> pts,
    required Paint strokePaint,
    required FintechChartTheme theme,
    required ChartTextPainterCache textCache,
  }) {
    final origin = pts[0];
    final target = pts[1];
    final dx = target.dx - origin.dx;
    final dy = target.dy - origin.dy;
    if (dx.abs() < 1e-3 && dy.abs() < 1e-3) return;

    for (final (label, ratio) in GannMath.defaultFanAngles) {
      final rayEnd = Offset(origin.dx + dx, origin.dy + dy * ratio);
      final far = DrawingPaintUtils.projectToBounds(origin, rayEnd, plotRect);
      final isPrimary = label == '1x1';
      final p = Paint()
        ..color = isPrimary
            ? strokePaint.color
            : strokePaint.color.withValues(alpha: 0.65)
        ..strokeWidth = isPrimary ? strokePaint.strokeWidth : 1.0
        ..style = PaintingStyle.stroke;
      DrawingPaintUtils.drawStyledSegment(
        canvas,
        origin,
        far,
        plotRect,
        p,
        ChartDrawLineStyle.solid,
      );
      final labelPt = Offset(origin.dx + dx, origin.dy + dy * ratio);
      if (plotRect.contains(labelPt)) {
        final tp = textCache.obtain(
          label,
          theme.axisTextStyle.copyWith(fontSize: 9, color: p.color),
        );
        tp.paint(canvas, labelPt + const Offset(4, -10));
      }
    }
  }

  static void _paintGannSquare({
    required Canvas canvas,
    required Rect plotRect,
    required ChartDrawingData drawing,
    required List<Offset> pts,
    required Paint strokePaint,
    required bool fixedAspect,
  }) {
    var rect = Rect.fromPoints(pts[0], pts[1]);
    if (fixedAspect) {
      final side = math.max(rect.width, rect.height);
      final signX = pts[1].dx >= pts[0].dx ? 1.0 : -1.0;
      final signY = pts[1].dy >= pts[0].dy ? 1.0 : -1.0;
      rect = Rect.fromPoints(
        pts[0],
        Offset(pts[0].dx + signX * side, pts[0].dy + signY * side),
      );
    }
    if (!rect.overlaps(plotRect)) return;

    DrawingPaintUtils.drawStyledRect(
      canvas,
      rect,
      plotRect,
      strokePaint,
      drawing.style.lineStyle,
    );

    final subPaint = Paint()
      ..color = drawing.style.color.withValues(alpha: 0.45)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    // Cross & diagonals + inscribed ellipse/circle + corner arcs
    DrawingPaintUtils.drawStyledSegment(
      canvas,
      rect.topLeft,
      rect.bottomRight,
      plotRect,
      subPaint,
      ChartDrawLineStyle.solid,
    );
    DrawingPaintUtils.drawStyledSegment(
      canvas,
      rect.bottomLeft,
      rect.topRight,
      plotRect,
      subPaint,
      ChartDrawLineStyle.solid,
    );
    DrawingPaintUtils.drawStyledSegment(
      canvas,
      rect.centerLeft,
      rect.centerRight,
      plotRect,
      subPaint,
      ChartDrawLineStyle.dashed,
    );
    DrawingPaintUtils.drawStyledSegment(
      canvas,
      rect.topCenter,
      rect.bottomCenter,
      plotRect,
      subPaint,
      ChartDrawLineStyle.dashed,
    );
    canvas.drawOval(rect, subPaint);
  }
}
