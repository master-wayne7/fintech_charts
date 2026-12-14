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

/// Paints line, ray, extended-line, arrow, and parallel-channel drawings.
abstract final class LineAndChannelPainter {
  /// Paints [drawing] if its type is in the line/channel family.
  static void paint({
    required Canvas canvas,
    required Rect plotRect,
    required ChartCoordinateMapper mapper,
    required ChartDrawingData drawing,
    required List<Offset> pts,
    required Paint strokePaint,
    required Paint fillPaint,
    required FintechChartTheme theme,
    required ChartTextPainterCache textCache,
    required int decimalPlaces,
  }) {
    if (pts.isEmpty) return;

    switch (drawing.type) {
      case DrawingType.horizontalLine:
        final y = pts[0].dy;
        if (y < plotRect.top - 10 || y > plotRect.bottom + 10) return;
        DrawingPaintUtils.drawStyledSegment(
          canvas,
          Offset(plotRect.left, y),
          Offset(plotRect.right, y),
          plotRect,
          strokePaint,
          drawing.style.lineStyle,
        );
        DrawingPaintUtils.drawLabelBadge(
          canvas: canvas,
          textCache: textCache,
          text: AxisTickCalculator.formatPrice(
            drawing.anchors[0].price,
            decimalPlaces: decimalPlaces,
          ),
          anchor: Offset(plotRect.right - 28, y - 12),
          textStyle: theme.crosshairPillTextStyle,
          backgroundColor: drawing.style.color.withValues(alpha: 0.85),
          clampInsideBounds: plotRect,
        );

      case DrawingType.horizontalRay:
        final p = pts[0];
        if (p.dy < plotRect.top - 10 ||
            p.dy > plotRect.bottom + 10 ||
            p.dx > plotRect.right) {
          return;
        }
        DrawingPaintUtils.drawStyledSegment(
          canvas,
          Offset(math.max(p.dx, plotRect.left), p.dy),
          Offset(plotRect.right, p.dy),
          plotRect,
          strokePaint,
          drawing.style.lineStyle,
        );

      case DrawingType.verticalLine:
        final x = pts[0].dx;
        if (x < plotRect.left - 10 || x > plotRect.right + 10) return;
        DrawingPaintUtils.drawStyledSegment(
          canvas,
          Offset(x, plotRect.top),
          Offset(x, plotRect.bottom),
          plotRect,
          strokePaint,
          drawing.style.lineStyle,
        );

      case DrawingType.trendline:
        if (pts.length < 2) return;
        final extendLeft = drawing.properties['extendLeft'] as bool? ?? false;
        final extendRight = drawing.properties['extendRight'] as bool? ?? false;
        final startPt = extendLeft
            ? DrawingPaintUtils.projectToBounds(pts[1], pts[0], plotRect)
            : pts[0];
        final endPt = extendRight
            ? DrawingPaintUtils.projectToBounds(pts[0], pts[1], plotRect)
            : pts[1];
        DrawingPaintUtils.drawStyledSegment(
          canvas,
          startPt,
          endPt,
          plotRect,
          strokePaint,
          drawing.style.lineStyle,
        );
        if (drawing.properties['showStats'] as bool? ?? false) {
          final stats = TrendlineStats.compute(
            t1Ms: drawing.anchors[0].timestampMs,
            p1: drawing.anchors[0].price,
            t2Ms: drawing.anchors[1].timestampMs,
            p2: drawing.anchors[1].price,
            s1: pts[0],
            s2: pts[1],
            candles: mapper.candles,
            timeframeMs: mapper.timeframe.durationMs,
          );
          final sign = stats.priceDelta >= 0 ? '+' : '';
          final label =
              '$sign${stats.priceDelta.toStringAsFixed(decimalPlaces)} '
              '($sign${stats.percentChange.toStringAsFixed(2)}%) · '
              '${stats.barCount} bars · ${stats.angleDegrees.toStringAsFixed(1)}°';
          DrawingPaintUtils.drawLabelBadge(
            canvas: canvas,
            textCache: textCache,
            text: label,
            anchor: Offset(
              (pts[0].dx + pts[1].dx) * 0.5,
              (pts[0].dy + pts[1].dy) * 0.5 - 16,
            ),
            textStyle: theme.crosshairPillTextStyle.copyWith(fontSize: 10),
            backgroundColor: theme.crosshairPillColor,
            borderColor: drawing.style.color.withValues(alpha: 0.6),
            clampInsideBounds: plotRect,
          );
        }

      case DrawingType.arrow:
        if (pts.length < 2) return;
        DrawingPaintUtils.drawStyledSegment(
          canvas,
          pts[0],
          pts[1],
          plotRect,
          strokePaint,
          drawing.style.lineStyle,
        );
        DrawingPaintUtils.drawArrowHead(canvas, pts[0], pts[1], strokePaint);

      case DrawingType.ray:
        if (pts.length < 2) return;
        final farEnd = DrawingPaintUtils.projectToBounds(
          pts[0],
          pts[1],
          plotRect,
        );
        DrawingPaintUtils.drawStyledSegment(
          canvas,
          pts[0],
          farEnd,
          plotRect,
          strokePaint,
          drawing.style.lineStyle,
        );

      case DrawingType.extendedLine:
        if (pts.length < 2) return;
        final farA = DrawingPaintUtils.projectToBounds(
          pts[1],
          pts[0],
          plotRect,
        );
        final farB = DrawingPaintUtils.projectToBounds(
          pts[0],
          pts[1],
          plotRect,
        );
        DrawingPaintUtils.drawStyledSegment(
          canvas,
          farA,
          farB,
          plotRect,
          strokePaint,
          drawing.style.lineStyle,
        );

      case DrawingType.parallelChannel:
        if (pts.length >= 3) {
          final p0 = pts[0];
          final p1 = pts[1];
          final delta = pts[2] - p0;
          final p2 = p0 + delta;
          final p3 = p1 + delta;
          final midA = (p0 + p2) * 0.5;
          final midB = (p1 + p3) * 0.5;

          if (drawing.style.showBackground) {
            final poly = Path()
              ..moveTo(p0.dx, p0.dy)
              ..lineTo(p1.dx, p1.dy)
              ..lineTo(p3.dx, p3.dy)
              ..lineTo(p2.dx, p2.dy)
              ..close();
            if (poly.getBounds().overlaps(plotRect)) {
              canvas.drawPath(poly, fillPaint);
            }
          }

          DrawingPaintUtils.drawStyledSegment(
            canvas,
            p0,
            p1,
            plotRect,
            strokePaint,
            drawing.style.lineStyle,
          );
          DrawingPaintUtils.drawStyledSegment(
            canvas,
            p2,
            p3,
            plotRect,
            strokePaint,
            drawing.style.lineStyle,
          );
          final midPaint = Paint()
            ..color = drawing.style.color.withValues(alpha: 0.7)
            ..strokeWidth = math.max(1.0, drawing.style.strokeWidth * 0.8)
            ..style = PaintingStyle.stroke;
          DrawingPaintUtils.drawStyledSegment(
            canvas,
            midA,
            midB,
            plotRect,
            midPaint,
            ChartDrawLineStyle.dashed,
          );
        } else if (pts.length == 2) {
          DrawingPaintUtils.drawStyledSegment(
            canvas,
            pts[0],
            pts[1],
            plotRect,
            strokePaint,
            drawing.style.lineStyle,
          );
        }

      default:
        break;
    }
  }
}
