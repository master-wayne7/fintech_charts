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

/// Paints Measure, Price/Date Range boxes, Long/Short Position R:R cards, and
/// Anchored VWAP + SD bands (with cached VWAP series for zero-recompute pan/zoom).
abstract final class RangePositionVwapPainter {
  static final Map<String, _CachedVwap> _vwapCache = <String, _CachedVwap>{};
  static const int _maxVwapCacheEntries = 32;

  /// Paints [drawing] if it is a measurement, range, position, or VWAP tool.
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
    if (pts.isEmpty) return;

    switch (drawing.type) {
      case DrawingType.measure ||
          DrawingType.priceRange ||
          DrawingType.dateRange ||
          DrawingType.datePriceRange:
        if (pts.length < 2) return;
        _paintRange(
          canvas: canvas,
          plotRect: plotRect,
          mapper: mapper,
          drawing: drawing,
          pts: pts,
          theme: theme,
          textCache: textCache,
          decimalPlaces: decimalPlaces,
        );

      case DrawingType.longPosition || DrawingType.shortPosition:
        if (pts.length < 2) return;
        _paintLongShort(
          canvas: canvas,
          plotRect: plotRect,
          viewport: mapper.viewport,
          drawing: drawing,
          pts: pts,
          theme: theme,
          textCache: textCache,
          decimalPlaces: decimalPlaces,
        );

      case DrawingType.anchoredVwap:
        _paintAnchoredVwap(
          canvas: canvas,
          plotRect: plotRect,
          mapper: mapper,
          drawing: drawing,
          pts: pts,
          strokePaint: strokePaint,
          theme: theme,
          textCache: textCache,
          decimalPlaces: decimalPlaces,
        );

      default:
        break;
    }
  }

  static void _paintRange({
    required Canvas canvas,
    required Rect plotRect,
    required ChartCoordinateMapper mapper,
    required ChartDrawingData drawing,
    required List<Offset> pts,
    required FintechChartTheme theme,
    required ChartTextPainterCache textCache,
    required int decimalPlaces,
  }) {
    final p0 = pts[0];
    final p1 = pts[1];
    final rect = Rect.fromPoints(p0, p1);
    if (!rect.overlaps(plotRect)) return;

    final metrics = RangeMetrics.compute(
      t1Ms: drawing.anchors[0].timestampMs,
      p1: drawing.anchors[0].price,
      t2Ms: drawing.anchors[1].timestampMs,
      p2: drawing.anchors[1].price,
      candles: mapper.candles,
      timeframeMs: mapper.timeframe.durationMs,
    );

    final isUp = metrics.priceDelta >= 0;
    final accent = drawing.type == DrawingType.dateRange
        ? drawing.style.color
        : (isUp ? theme.bullishColor : theme.bearishColor);

    canvas.drawRect(rect, Paint()..color = accent.withValues(alpha: 0.14));
    DrawingPaintUtils.drawStyledRect(
      canvas,
      rect,
      plotRect,
      Paint()
        ..color = accent
        ..strokeWidth = 1.25
        ..style = PaintingStyle.stroke,
      ChartDrawLineStyle.solid,
    );

    // Directional center arrows
    final arrowPaint = Paint()
      ..color = accent
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    if (drawing.type != DrawingType.dateRange) {
      final midX = rect.center.dx;
      canvas.drawLine(Offset(midX, p0.dy), Offset(midX, p1.dy), arrowPaint);
      DrawingPaintUtils.drawArrowHead(
        canvas,
        Offset(midX, p0.dy),
        Offset(midX, p1.dy),
        arrowPaint,
        headLength: 8,
      );
    }
    if (drawing.type != DrawingType.priceRange) {
      final midY = rect.center.dy;
      canvas.drawLine(Offset(p0.dx, midY), Offset(p1.dx, midY), arrowPaint);
      DrawingPaintUtils.drawArrowHead(
        canvas,
        Offset(p0.dx, midY),
        Offset(p1.dx, midY),
        arrowPaint,
        headLength: 8,
      );
    }

    final sign = isUp ? '+' : '';
    final priceLine =
        '$sign${metrics.priceDelta.toStringAsFixed(decimalPlaces)} ($sign${metrics.percentChange.toStringAsFixed(2)}%)';
    final barLine = '${metrics.barCount} bars · ${metrics.formatDuration()}';

    final badgeText = switch (drawing.type) {
      DrawingType.priceRange => priceLine,
      DrawingType.dateRange => barLine,
      _ => '$priceLine\n$barLine',
    };

    DrawingPaintUtils.drawLabelBadge(
      canvas: canvas,
      textCache: textCache,
      text: badgeText,
      anchor: Offset(rect.center.dx, isUp ? rect.top - 20 : rect.bottom + 20),
      textStyle: theme.crosshairPillTextStyle.copyWith(fontSize: 10),
      backgroundColor: accent.withValues(alpha: 0.92),
      clampInsideBounds: plotRect,
    );
  }

  /// Formats a gain as `+1.00%`, a loss as `-1.00%` and no change as `0.00%`.
  static String _signedPercent(double percent) {
    final text = percent.abs().toStringAsFixed(2);
    if (double.tryParse(text) == 0) return '$text%';
    return '${percent < 0 ? '-' : '+'}$text%';
  }

  static void _paintLongShort({
    required Canvas canvas,
    required Rect plotRect,
    required ChartViewport viewport,
    required ChartDrawingData drawing,
    required List<Offset> pts,
    required FintechChartTheme theme,
    required ChartTextPainterCache textCache,
    required int decimalPlaces,
  }) {
    final isLong = drawing.type == DrawingType.longPosition;
    final explicitStop = drawing.anchors.length >= 3
        ? drawing.anchors[2].price
        : (drawing.properties['stopPrice'] as num?)?.toDouble();

    final metrics = LongShortMetrics.compute(
      isLong: isLong,
      entryPrice: drawing.anchors[0].price,
      endPrice: drawing.anchors[1].price,
      explicitStopPrice: explicitStop,
    );

    final left = math.min(pts[0].dx, pts[1].dx);
    final right = math.max(pts[0].dx, pts[1].dx);
    if (right < plotRect.left || left > plotRect.right) return;

    final entryY = viewport.yForPrice(metrics.entryPrice);
    final targetY = viewport.yForPrice(metrics.targetPrice);
    final stopY = viewport.yForPrice(metrics.stopPrice);

    final profitRect = Rect.fromLTRB(
      left,
      math.min(entryY, targetY),
      right,
      math.max(entryY, targetY),
    );
    final lossRect = Rect.fromLTRB(
      left,
      math.min(entryY, stopY),
      right,
      math.max(entryY, stopY),
    );

    canvas.drawRect(
      profitRect,
      Paint()..color = theme.bullishColor.withValues(alpha: 0.22),
    );
    canvas.drawRect(
      lossRect,
      Paint()..color = theme.bearishColor.withValues(alpha: 0.22),
    );

    // Entry divider line
    DrawingPaintUtils.drawStyledSegment(
      canvas,
      Offset(left, entryY),
      Offset(right, entryY),
      plotRect,
      Paint()
        ..color = theme.axisTextStyle.color ?? const Color(0xFF94A3B8)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
      ChartDrawLineStyle.solid,
    );

    final centerX = (left + right) * 0.5;
    DrawingPaintUtils.drawLabelBadge(
      canvas: canvas,
      textCache: textCache,
      text:
          'Target: ${AxisTickCalculator.formatPrice(metrics.targetPrice, decimalPlaces: decimalPlaces)} (${_signedPercent(metrics.targetPercent)})',
      anchor: Offset(centerX, targetY + (isLong ? -12 : 12)),
      textStyle: theme.crosshairPillTextStyle.copyWith(fontSize: 10),
      backgroundColor: theme.bullishColor.withValues(alpha: 0.9),
      clampInsideBounds: plotRect,
    );

    DrawingPaintUtils.drawLabelBadge(
      canvas: canvas,
      textCache: textCache,
      text: 'R:R ${metrics.riskRewardRatio.toStringAsFixed(2)}',
      anchor: Offset(centerX, entryY),
      textStyle: theme.crosshairPillTextStyle.copyWith(
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
      backgroundColor: theme.crosshairPillColor,
      clampInsideBounds: plotRect,
    );

    DrawingPaintUtils.drawLabelBadge(
      canvas: canvas,
      textCache: textCache,
      text:
          'Stop: ${AxisTickCalculator.formatPrice(metrics.stopPrice, decimalPlaces: decimalPlaces)} (${_signedPercent(-metrics.stopPercent)})',
      anchor: Offset(centerX, stopY + (isLong ? 12 : -12)),
      textStyle: theme.crosshairPillTextStyle.copyWith(fontSize: 10),
      backgroundColor: theme.bearishColor.withValues(alpha: 0.9),
      clampInsideBounds: plotRect,
    );
  }

  static void _paintAnchoredVwap({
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
    final sourceName = drawing.properties['source'] as String?;
    final source = AnchoredVwapSource.values.firstWhere(
      (s) => s.name == sourceName,
      orElse: () => AnchoredVwapSource.hlc3,
    );
    final showBands = drawing.properties['showBands'] as bool? ?? true;

    final candles = mapper.candles;
    final anchorTs = drawing.anchors[0].timestampMs;
    final cacheKey = '${drawing.id}:$anchorTs:${source.name}';
    final candleCount = candles.length;
    final firstTs = candleCount == 0 ? 0 : candles.first.timestampMs;
    final lastTs = candleCount == 0 ? 0 : candles.last.timestampMs;
    final lastClose = candleCount == 0 ? 0.0 : candles.last.close;
    final lastVol = candleCount == 0 ? 0.0 : candles.last.volume;

    List<AnchoredVwapPoint> series;
    final cached = _vwapCache[cacheKey];
    if (cached != null &&
        cached.candleCount == candleCount &&
        cached.firstTs == firstTs &&
        cached.lastTs == lastTs &&
        cached.lastClose == lastClose &&
        cached.lastVol == lastVol) {
      series = cached.points;
    } else {
      series = AnchoredVwapMath.compute(
        candles: candles,
        anchorTimestampMs: anchorTs,
        source: source,
      );
      if (_vwapCache.length >= _maxVwapCacheEntries) {
        _vwapCache.remove(_vwapCache.keys.first);
      }
      _vwapCache[cacheKey] = _CachedVwap(
        candleCount: candleCount,
        firstTs: firstTs,
        lastTs: lastTs,
        lastClose: lastClose,
        lastVol: lastVol,
        points: series,
      );
    }

    if (series.isEmpty) {
      canvas.drawCircle(pts[0], 4.5, Paint()..color = drawing.style.color);
      return;
    }

    final vwapPath = Path();
    final upper1Path = Path();
    final lower1Path = Path();
    final minX = plotRect.left - 32.0;
    final maxX = plotRect.right + 32.0;
    var started = false;

    for (var i = 0; i < series.length; i++) {
      final item = series[i];
      final x = mapper.xOffsetByTime(item.timestampMs);
      if (!x.isFinite) continue;
      if (x < minX) {
        // Keep the rightmost point immediately before plotRect so line enters smoothly.
        final hasNextInside =
            i + 1 < series.length &&
            mapper.xOffsetByTime(series[i + 1].timestampMs) >= minX;
        if (!hasNextInside) continue;
      }

      final y = mapper.viewport.yForPrice(item.vwap);
      final u1 = mapper.viewport.yForPrice(item.upper1);
      final l1 = mapper.viewport.yForPrice(item.lower1);
      if (!y.isFinite || !u1.isFinite || !l1.isFinite) continue;

      if (!started) {
        vwapPath.moveTo(x, y);
        upper1Path.moveTo(x, u1);
        lower1Path.moveTo(x, l1);
        started = true;
      } else {
        vwapPath.lineTo(x, y);
        upper1Path.lineTo(x, u1);
        lower1Path.lineTo(x, l1);
      }
      if (x > maxX) break;
    }

    if (showBands && started) {
      final bandPaint = Paint()
        ..color = drawing.style.color.withValues(alpha: 0.45)
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke;
      canvas.drawPath(upper1Path, bandPaint);
      canvas.drawPath(lower1Path, bandPaint);
    }

    if (started) {
      canvas.drawPath(vwapPath, strokePaint);
    }

    // Anchor marker + latest VWAP badge
    final firstPt = Offset(
      mapper.xOffsetByTime(series.first.timestampMs),
      mapper.viewport.yForPrice(series.first.vwap),
    );
    canvas.drawCircle(firstPt, 4.5, Paint()..color = drawing.style.color);

    final last = series.last;
    final lastPt = Offset(
      mapper.xOffsetByTime(last.timestampMs),
      mapper.viewport.yForPrice(last.vwap),
    );
    DrawingPaintUtils.drawLabelBadge(
      canvas: canvas,
      textCache: textCache,
      text:
          'AVWAP ${AxisTickCalculator.formatPrice(last.vwap, decimalPlaces: decimalPlaces)}',
      anchor: lastPt + const Offset(-42, -14),
      textStyle: theme.crosshairPillTextStyle.copyWith(fontSize: 10),
      backgroundColor: drawing.style.color.withValues(alpha: 0.85),
      clampInsideBounds: plotRect,
    );
  }
}

class _CachedVwap {
  const _CachedVwap({
    required this.candleCount,
    required this.firstTs,
    required this.lastTs,
    required this.lastClose,
    required this.lastVol,
    required this.points,
  });

  final int candleCount;
  final int firstTs;
  final int lastTs;
  final double lastClose;
  final double lastVol;
  final List<AnchoredVwapPoint> points;
}
