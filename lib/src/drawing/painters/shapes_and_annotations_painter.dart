import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../models/chart_theme.dart';
import '../../utils/text_painter_cache.dart';
import '../drawing_models.dart';
import '../drawing_types.dart';
import 'drawing_paint_utils.dart';

/// Paints geometric shapes (Rectangle, Circle, Triangle), freehand/polyline
/// strokes (Brush, Path), and annotations (Text, AnchorText, ArrowMarks).
abstract final class ShapesAndAnnotationsPainter {
  /// Paints [drawing] if it is a shape or annotation tool.
  static void paint({
    required Canvas canvas,
    required Rect plotRect,
    required ChartDrawingData drawing,
    required List<Offset> pts,
    required Paint strokePaint,
    required Paint fillPaint,
    required FintechChartTheme theme,
    required ChartTextPainterCache textCache,
  }) {
    if (pts.isEmpty) return;

    switch (drawing.type) {
      case DrawingType.rectangle:
        if (pts.length < 2) return;
        final rect = Rect.fromPoints(pts[0], pts[1]);
        if (!rect.overlaps(plotRect)) return;
        if (drawing.style.showBackground) {
          canvas.drawRect(rect, fillPaint);
        }
        DrawingPaintUtils.drawStyledRect(
          canvas,
          rect,
          plotRect,
          strokePaint,
          drawing.style.lineStyle,
        );
        if (drawing.properties['showMidline'] as bool? ?? false) {
          DrawingPaintUtils.drawStyledSegment(
            canvas,
            rect.centerLeft,
            rect.centerRight,
            plotRect,
            strokePaint,
            ChartDrawLineStyle.dashed,
          );
        }
        if (drawing.text.isNotEmpty) {
          final tp = textCache.obtain(
            drawing.text,
            TextStyle(
              color: drawing.style.textColor,
              fontSize: drawing.style.fontSize,
              fontWeight: drawing.style.bold
                  ? FontWeight.w700
                  : FontWeight.w500,
              fontStyle: drawing.style.italic
                  ? FontStyle.italic
                  : FontStyle.normal,
            ),
          );
          tp.paint(
            canvas,
            Offset(
              rect.center.dx - tp.width * 0.5,
              rect.center.dy - tp.height * 0.5,
            ),
          );
        }

      case DrawingType.circle:
        if (pts.length < 2) return;
        final radius = (pts[1] - pts[0]).distance;
        final bounds = Rect.fromCircle(center: pts[0], radius: radius);
        if (!bounds.overlaps(plotRect)) return;
        if (drawing.style.showBackground) {
          canvas.drawCircle(pts[0], radius, fillPaint);
        }
        canvas.drawCircle(pts[0], radius, strokePaint);

      case DrawingType.triangle:
        if (pts.length == 2) {
          DrawingPaintUtils.drawStyledSegment(
            canvas,
            pts[0],
            pts[1],
            plotRect,
            strokePaint,
            drawing.style.lineStyle,
          );
          return;
        }
        if (pts.length < 3) return;
        final path = Path()
          ..moveTo(pts[0].dx, pts[0].dy)
          ..lineTo(pts[1].dx, pts[1].dy)
          ..lineTo(pts[2].dx, pts[2].dy)
          ..close();
        if (!path.getBounds().overlaps(plotRect)) return;
        if (drawing.style.showBackground) {
          canvas.drawPath(path, fillPaint);
        }
        DrawingPaintUtils.drawStyledSegment(
          canvas,
          pts[0],
          pts[1],
          plotRect,
          strokePaint,
          drawing.style.lineStyle,
        );
        DrawingPaintUtils.drawStyledSegment(
          canvas,
          pts[1],
          pts[2],
          plotRect,
          strokePaint,
          drawing.style.lineStyle,
        );
        DrawingPaintUtils.drawStyledSegment(
          canvas,
          pts[2],
          pts[0],
          plotRect,
          strokePaint,
          drawing.style.lineStyle,
        );

      case DrawingType.brush || DrawingType.path:
        for (var i = 1; i < pts.length; i++) {
          DrawingPaintUtils.drawStyledSegment(
            canvas,
            pts[i - 1],
            pts[i],
            plotRect,
            strokePaint,
            drawing.style.lineStyle,
          );
        }

      case DrawingType.text || DrawingType.anchorText:
        final p = pts[0];
        if (!plotRect.inflate(80).contains(p)) return;
        final label = drawing.text.isNotEmpty
            ? drawing.text
            : (drawing.type == DrawingType.anchorText ? 'Pinned Note' : 'Text');
        DrawingPaintUtils.drawLabelBadge(
          canvas: canvas,
          textCache: textCache,
          text: label,
          anchor: p,
          textStyle: TextStyle(
            color: drawing.style.textColor,
            fontSize: drawing.style.fontSize,
            fontWeight: drawing.style.bold ? FontWeight.w700 : FontWeight.w500,
            fontStyle: drawing.style.italic
                ? FontStyle.italic
                : FontStyle.normal,
          ),
          backgroundColor: drawing.style.showBackground
              ? drawing.style.fillColor
              : const Color(0x00000000),
          borderColor: drawing.style.showBackground
              ? drawing.style.color.withValues(alpha: 0.7)
              : null,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        );

      case DrawingType.arrowMarkUp || DrawingType.arrowMarkDown:
        final p = pts[0];
        if (!plotRect.inflate(40).contains(p)) return;
        final isUp = drawing.type == DrawingType.arrowMarkUp;
        final color = isUp ? theme.bullishColor : theme.bearishColor;
        _paintArrowMarkGlyph(canvas, p, isUp: isUp, color: color);
        if (drawing.text.isNotEmpty) {
          DrawingPaintUtils.drawLabelBadge(
            canvas: canvas,
            textCache: textCache,
            text: drawing.text,
            anchor: p + Offset(0, isUp ? 18 : -18),
            textStyle: TextStyle(color: drawing.style.textColor, fontSize: 11),
            backgroundColor: theme.crosshairPillColor,
          );
        }

      default:
        break;
    }
  }

  static void _paintArrowMarkGlyph(
    Canvas canvas,
    Offset tip, {
    required bool isUp,
    required Color color,
  }) {
    final sign = isUp ? 1.0 : -1.0;
    const size = 9.0;
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - size * 0.7, tip.dy + sign * size)
      ..lineTo(tip.dx - size * 0.25, tip.dy + sign * size)
      ..lineTo(tip.dx - size * 0.25, tip.dy + sign * size * 1.7)
      ..lineTo(tip.dx + size * 0.25, tip.dy + sign * size * 1.7)
      ..lineTo(tip.dx + size * 0.25, tip.dy + sign * size)
      ..lineTo(tip.dx + size * 0.7, tip.dy + sign * size)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = Color.fromARGB(
          255,
          math.max(0, (color.r * 255).round() - 20),
          math.max(0, (color.g * 255).round() - 20),
          math.max(0, (color.b * 255).round() - 20),
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }
}
