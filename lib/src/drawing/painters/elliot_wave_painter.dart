import 'package:flutter/painting.dart';

import '../../models/chart_theme.dart';
import '../../utils/text_painter_cache.dart';
import '../drawing_models.dart';
import '../math/drawing_math.dart';
import 'drawing_paint_utils.dart';

/// Paints all 5 Elliot Wave drawing tools with degree-formatted vertex labels.
abstract final class ElliotWavePainter {
  /// Paints an Elliot Wave [drawing].
  static void paint({
    required Canvas canvas,
    required Rect plotRect,
    required ChartDrawingData drawing,
    required List<Offset> pts,
    required Paint strokePaint,
    required FintechChartTheme theme,
    required ChartTextPainterCache textCache,
  }) {
    if (pts.isEmpty) return;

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

    final degreeName = drawing.properties['degree'] as String?;
    final degree = ElliotWaveDegree.values.firstWhere(
      (d) => d.name == degreeName,
      orElse: () => ElliotWaveDegree.intermediate,
    );
    final labels = ElliotWaveMath.labelsFor(
      toolName: drawing.type.name,
      degree: degree,
    );

    final textStyle = TextStyle(
      color: drawing.style.textColor,
      fontSize: drawing.style.fontSize,
      fontWeight: FontWeight.w600,
    );

    for (var i = 0; i < pts.length && i < labels.length; i++) {
      final label = labels[i];
      if (label.isEmpty) continue;
      final pt = pts[i];
      if (!plotRect.inflate(24).contains(pt)) continue;

      final isPeak = _isLocalPeak(pts, i);
      final offset = isPeak ? const Offset(0, -14) : const Offset(0, 14);
      DrawingPaintUtils.drawLabelBadge(
        canvas: canvas,
        textCache: textCache,
        text: label,
        anchor: pt + offset,
        textStyle: textStyle,
        backgroundColor: theme.backgroundColor.withValues(alpha: 0.8),
        borderColor: drawing.style.color.withValues(alpha: 0.5),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        radius: 10.0,
      );
    }
  }

  static bool _isLocalPeak(List<Offset> pts, int index) {
    final curY = pts[index].dy; // Lower Y is higher price on screen.
    if (index > 0 && index < pts.length - 1) {
      return curY <= pts[index - 1].dy && curY <= pts[index + 1].dy;
    }
    if (index > 0) {
      return curY <= pts[index - 1].dy;
    }
    if (pts.length > 1) {
      return curY <= pts[1].dy;
    }
    return true;
  }
}
