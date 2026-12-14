import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../core/candle_pixel_grid.dart';
import '../core/chart_coordinates.dart';
import '../models/chart_theme.dart';
import '../models/chart_type.dart';

/// Paints OHLC/price series onto [Canvas] using pixel-aligned geometry.
abstract final class ChartSeriesPainter {
  /// Paints the visible bars of [mapper] according to [chartType].
  ///
  /// When zoomed far out (`barSpacing * devicePixelRatio < 1.5`), adjacent bars
  /// mapping to the same physical pixel column automatically merge into a
  /// single OHLC aggregate column so draw calls stay bounded by screen width.
  ///
  /// Optional [minBarIndex] and [maxBarIndex] restrict rendering to a subset of
  /// bars (used by [RenderCandleChart] to cache historical bars separately from
  /// the live rightmost bar).
  static void paint({
    required Canvas canvas,
    required Rect plotRect,
    required ChartCoordinateMapper mapper,
    required CandlePixelLayout layout,
    required FintechChartTheme theme,
    required CandleChartType chartType,
    List<Color?>? barColorOverrides,
    int? minBarIndex,
    int? maxBarIndex,
    bool drawBaselineReference = true,
  }) {
    switch (chartType) {
      case CandleChartType.candle:
      case CandleChartType.heikinAshi:
        _paintCandles(
          canvas: canvas,
          mapper: mapper,
          layout: layout,
          theme: theme,
          hollowBullish: false,
          drawWicks: true,
          barColorOverrides: barColorOverrides,
          minBarIndex: minBarIndex,
          maxBarIndex: maxBarIndex,
        );
      case CandleChartType.hollowCandle:
        _paintCandles(
          canvas: canvas,
          mapper: mapper,
          layout: layout,
          theme: theme,
          hollowBullish: true,
          drawWicks: true,
          barColorOverrides: barColorOverrides,
          minBarIndex: minBarIndex,
          maxBarIndex: maxBarIndex,
        );
      case CandleChartType.ohlcBars:
        _paintOhlcBars(
          canvas: canvas,
          mapper: mapper,
          layout: layout,
          theme: theme,
          barColorOverrides: barColorOverrides,
          minBarIndex: minBarIndex,
          maxBarIndex: maxBarIndex,
        );
      case CandleChartType.renko:
        _paintCandles(
          canvas: canvas,
          mapper: mapper,
          layout: layout,
          theme: theme,
          hollowBullish: false,
          drawWicks: false,
          barColorOverrides: barColorOverrides,
          minBarIndex: minBarIndex,
          maxBarIndex: maxBarIndex,
        );
      case CandleChartType.line:
        _paintLineOrArea(
          canvas: canvas,
          plotRect: plotRect,
          mapper: mapper,
          layout: layout,
          theme: theme,
          stepped: false,
          fillArea: false,
          minBarIndex: minBarIndex,
          maxBarIndex: maxBarIndex,
        );
      case CandleChartType.stepLine:
        _paintLineOrArea(
          canvas: canvas,
          plotRect: plotRect,
          mapper: mapper,
          layout: layout,
          theme: theme,
          stepped: true,
          fillArea: false,
          minBarIndex: minBarIndex,
          maxBarIndex: maxBarIndex,
        );
      case CandleChartType.area:
        _paintLineOrArea(
          canvas: canvas,
          plotRect: plotRect,
          mapper: mapper,
          layout: layout,
          theme: theme,
          stepped: false,
          fillArea: true,
          minBarIndex: minBarIndex,
          maxBarIndex: maxBarIndex,
        );
      case CandleChartType.baseline:
        _paintBaseline(
          canvas: canvas,
          plotRect: plotRect,
          mapper: mapper,
          layout: layout,
          theme: theme,
          minBarIndex: minBarIndex,
          maxBarIndex: maxBarIndex,
          drawReferenceLine: drawBaselineReference,
        );
      case CandleChartType.columns:
        _paintColumns(
          canvas: canvas,
          plotRect: plotRect,
          mapper: mapper,
          layout: layout,
          theme: theme,
          barColorOverrides: barColorOverrides,
          minBarIndex: minBarIndex,
          maxBarIndex: maxBarIndex,
        );
    }
  }

  static void _paintCandles({
    required Canvas canvas,
    required ChartCoordinateMapper mapper,
    required CandlePixelLayout layout,
    required FintechChartTheme theme,
    required bool hollowBullish,
    required bool drawWicks,
    List<Color?>? barColorOverrides,
    int? minBarIndex,
    int? maxBarIndex,
  }) {
    final range = mapper.visibleBarRange();
    if (range == null) return;
    final first = math.max(range.firstIndex, minBarIndex ?? 0);
    final last = math.min(range.lastIndex, maxBarIndex ?? range.lastIndex);
    if (first > last) return;

    final candles = mapper.candles;
    final viewport = mapper.viewport;
    final dpr = layout.devicePixelRatio;
    final halfBody = layout.candleWidth * 0.5;
    final minBodyHeight = 1.0 / dpr;

    final bullFillPaint = Paint()
      ..color = theme.bullishColor
      ..style = hollowBullish ? PaintingStyle.stroke : PaintingStyle.fill
      ..strokeWidth = hollowBullish ? theme.hollowStrokeWidth : 0.0;
    final bearFillPaint = Paint()
      ..color = theme.bearishColor
      ..style = PaintingStyle.fill;
    final bullWickPaint = Paint()
      ..color = theme.bullishWickColor ?? theme.bullishColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = layout.wickWidth;
    final bearWickPaint = Paint()
      ..color = theme.bearishWickColor ?? theme.bearishColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = layout.wickWidth;

    final bullWickPath = drawWicks ? Path() : null;
    final bearWickPath = drawWicks ? Path() : null;
    final bullBodyPath = Path();
    final bearBodyPath = Path();
    Map<Color, Path>? overrideWickPaths;
    Map<Color, Path>? overrideBodyPaths;
    var bullWickCount = 0;
    var bearWickCount = 0;
    var bullBodyCount = 0;
    var bearBodyCount = 0;

    void addSingle({
      required double rawCenterX,
      required double open,
      required double high,
      required double low,
      required double close,
      Color? overrideColor,
    }) {
      final centerX = CandlePixelGrid.snapToPixelCenter(
        rawCenterX,
        dpr,
        strokeWidth: layout.wickWidth,
      );

      final openY = CandlePixelGrid.snapToPixel(viewport.yForPrice(open), dpr);
      final closeY = CandlePixelGrid.snapToPixel(viewport.yForPrice(close), dpr);
      final isBull = close >= open;

      final bodyTop = math.min(openY, closeY);
      final bodyBottom = math.max(
        bodyTop + minBodyHeight,
        math.max(openY, closeY),
      );
      final left = CandlePixelGrid.snapToPixel(centerX - halfBody, dpr);
      final right = math.max(
        left + minBodyHeight,
        CandlePixelGrid.snapToPixel(centerX + halfBody, dpr),
      );

      if (drawWicks) {
        final rawHighY = CandlePixelGrid.snapToPixel(
          viewport.yForPrice(high),
          dpr,
        );
        final rawLowY = CandlePixelGrid.snapToPixel(
          viewport.yForPrice(low),
          dpr,
        );
        final topWickY = math.min(rawHighY, rawLowY);
        final botWickY = math.max(rawHighY, rawLowY);
        final Path wp;
        if (overrideColor != null) {
          wp = (overrideWickPaths ??= <Color, Path>{})
              .putIfAbsent(overrideColor, Path.new);
        } else if (isBull) {
          wp = bullWickPath!;
          bullWickCount++;
        } else {
          wp = bearWickPath!;
          bearWickCount++;
        }

        if (hollowBullish && isBull) {
          if (topWickY < bodyTop) {
            wp
              ..moveTo(centerX, topWickY)
              ..lineTo(centerX, bodyTop);
          }
          if (botWickY > bodyBottom) {
            wp
              ..moveTo(centerX, bodyBottom)
              ..lineTo(centerX, botWickY);
          }
        } else {
          wp
            ..moveTo(centerX, topWickY)
            ..lineTo(centerX, botWickY);
        }
      }

      final rect = Rect.fromLTRB(left, bodyTop, right, bodyBottom);
      if (overrideColor != null) {
        final bp = (overrideBodyPaths ??= <Color, Path>{})
            .putIfAbsent(overrideColor, Path.new);
        bp.addRect(rect);
      } else if (isBull) {
        bullBodyPath.addRect(rect);
        bullBodyCount++;
      } else {
        bearBodyPath.addRect(rect);
        bearBodyCount++;
      }
    }

    // Sub-pixel OHLC column bucketing when zoomed far out (<1.5px per bar).
    final dxStep = viewport.barSpacing;
    final xStart = viewport.xForBarIndex(first.toDouble());

    if (dxStep * dpr < 1.5 && last > first) {
      int? curCol;
      var aggOpen = 0.0;
      var aggHigh = -double.infinity;
      var aggLow = double.infinity;
      var aggClose = 0.0;
      Color? aggColor;

      void flushCol() {
        if (curCol == null) return;
        addSingle(
          rawCenterX: curCol / dpr,
          open: aggOpen,
          high: aggHigh,
          low: aggLow,
          close: aggClose,
          overrideColor: aggColor,
        );
      }

      var rawX = xStart;
      for (var i = first; i <= last; i++, rawX += dxStep) {
        final c = candles[i];
        final col = (rawX * dpr).floor();
        final ov = (barColorOverrides != null && i < barColorOverrides.length)
            ? barColorOverrides[i]
            : null;
        if (curCol != col) {
          flushCol();
          curCol = col;
          aggOpen = c.open;
          aggHigh = c.high;
          aggLow = c.low;
          aggClose = c.close;
          aggColor = ov;
        } else {
          if (c.high > aggHigh) aggHigh = c.high;
          if (c.low < aggLow) aggLow = c.low;
          aggClose = c.close;
          aggColor = ov ?? aggColor;
        }
      }
      flushCol();
    } else {
      var rawX = xStart;
      for (var i = first; i <= last; i++, rawX += dxStep) {
        final candle = candles[i];
        final ov = (barColorOverrides != null && i < barColorOverrides.length)
            ? barColorOverrides[i]
            : null;
        addSingle(
          rawCenterX: rawX,
          open: candle.open,
          high: candle.high,
          low: candle.low,
          close: candle.close,
          overrideColor: ov,
        );
      }
    }

    if (bullWickCount > 0) canvas.drawPath(bullWickPath!, bullWickPaint);
    if (bearWickCount > 0) canvas.drawPath(bearWickPath!, bearWickPaint);
    if (overrideWickPaths != null) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = layout.wickWidth;
      for (final entry in overrideWickPaths!.entries) {
        p.color = entry.key;
        canvas.drawPath(entry.value, p);
      }
    }
    if (bullBodyCount > 0) canvas.drawPath(bullBodyPath, bullFillPaint);
    if (bearBodyCount > 0) canvas.drawPath(bearBodyPath, bearFillPaint);
    if (overrideBodyPaths != null) {
      final p = Paint()
        ..style = hollowBullish ? PaintingStyle.stroke : PaintingStyle.fill
        ..strokeWidth = hollowBullish ? theme.hollowStrokeWidth : 0.0;
      for (final entry in overrideBodyPaths!.entries) {
        p.color = entry.key;
        canvas.drawPath(entry.value, p);
      }
    }
  }

  static void _paintLineOrArea({
    required Canvas canvas,
    required Rect plotRect,
    required ChartCoordinateMapper mapper,
    required CandlePixelLayout layout,
    required FintechChartTheme theme,
    required bool stepped,
    required bool fillArea,
    int? minBarIndex,
    int? maxBarIndex,
  }) {
    final range = mapper.visibleBarRange();
    if (range == null) return;

    final candles = mapper.candles;
    final viewport = mapper.viewport;
    final rawStart = math.max(0, range.firstIndex - 1);
    final rawEnd = math.min(candles.length - 1, range.lastIndex + 1);
    final startIdx = math.max(rawStart, minBarIndex ?? 0);
    final endIdx = math.min(rawEnd, maxBarIndex ?? candles.length - 1);
    if (startIdx > endIdx) return;

    final dpr = layout.devicePixelRatio;
    final linePath = Path();
    var firstX = 0.0;
    var lastX = 0.0;
    var prevX = 0.0;
    var prevY = 0.0;

    if (viewport.barSpacing * dpr < 1.5 && !stepped && endIdx - startIdx > 4) {
      // Sub-pixel min/max/close column downsampling preserves extremes in O(width).
      int? curCol;
      var colMinC = double.infinity;
      var colMaxC = -double.infinity;
      var colLastC = 0.0;
      var colStarted = false;

      void flushLineCol() {
        if (curCol == null) return;
        final x = curCol / dpr;
        final yMin = viewport.yForPrice(colMinC);
        final yMax = viewport.yForPrice(colMaxC);
        final yLast = viewport.yForPrice(colLastC);
        if (!colStarted) {
          firstX = x;
          linePath.moveTo(x, yLast);
          colStarted = true;
        } else {
          if ((yMin - yMax).abs() > 0.5) {
            linePath.lineTo(x, yMin);
            linePath.lineTo(x, yMax);
          }
          linePath.lineTo(x, yLast);
        }
        prevX = x;
        prevY = yLast;
        lastX = x;
      }

      for (var i = startIdx; i <= endIdx; i++) {
        final col = (viewport.xForBarIndex(i.toDouble()) * dpr).floor();
        final cVal = candles[i].close;
        if (curCol != col) {
          flushLineCol();
          curCol = col;
          colMinC = cVal;
          colMaxC = cVal;
          colLastC = cVal;
        } else {
          if (cVal < colMinC) colMinC = cVal;
          if (cVal > colMaxC) colMaxC = cVal;
          colLastC = cVal;
        }
      }
      flushLineCol();
    } else {
      firstX = viewport.xForBarIndex(startIdx.toDouble());
      final firstY = viewport.yForPrice(candles[startIdx].close);
      linePath.moveTo(firstX, firstY);

      prevX = firstX;
      prevY = firstY;
      lastX = firstX;

      for (var i = startIdx + 1; i <= endIdx; i++) {
        final x = viewport.xForBarIndex(i.toDouble());
        final y = viewport.yForPrice(candles[i].close);
        if (stepped) {
          linePath.lineTo(x, prevY);
        }
        linePath.lineTo(x, y);
        prevX = x;
        prevY = y;
        lastX = x;
      }
    }

    if (fillArea && endIdx > startIdx) {
      final areaPath = Path.from(linePath)
        ..lineTo(lastX, plotRect.bottom)
        ..lineTo(firstX, plotRect.bottom)
        ..close();

      final areaPaint = Paint()
        ..style = PaintingStyle.fill
        ..shader = ui.Gradient.linear(
          Offset(0, plotRect.top),
          Offset(0, plotRect.bottom),
          <Color>[theme.areaTopColor, theme.areaBottomColor],
        );
      canvas.drawPath(areaPath, areaPaint);
    }

    // Handle single-point visibility cleanly with a small dot.
    if (endIdx == startIdx) {
      canvas.drawCircle(
        Offset(prevX, prevY),
        theme.lineStrokeWidth * 1.5,
        Paint()..color = theme.lineColor,
      );
      return;
    }

    final strokePaint = Paint()
      ..color = theme.lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = theme.lineStrokeWidth
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(linePath, strokePaint);
  }

  static void _paintOhlcBars({
    required Canvas canvas,
    required ChartCoordinateMapper mapper,
    required CandlePixelLayout layout,
    required FintechChartTheme theme,
    List<Color?>? barColorOverrides,
    int? minBarIndex,
    int? maxBarIndex,
  }) {
    final range = mapper.visibleBarRange();
    if (range == null) return;
    final first = math.max(range.firstIndex, minBarIndex ?? 0);
    final last = math.min(range.lastIndex, maxBarIndex ?? range.lastIndex);
    if (first > last) return;

    final candles = mapper.candles;
    final viewport = mapper.viewport;
    final dpr = layout.devicePixelRatio;
    final tickHalfW = math.max(2.0, layout.candleWidth * 0.55);
    final strokeW = math.max(1.25, layout.wickWidth);

    final bullPaint = Paint()
      ..color = theme.bullishColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    final bearPaint = Paint()
      ..color = theme.bearishColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;

    final bullPath = Path();
    final bearPath = Path();
    Map<Color, Path>? overridePaths;
    var bullCount = 0;
    var bearCount = 0;

    void addOhlcBar({
      required double rawX,
      required double open,
      required double high,
      required double low,
      required double close,
      Color? overrideColor,
    }) {
      final cx = CandlePixelGrid.snapToPixelCenter(
        rawX,
        dpr,
        strokeWidth: strokeW,
      );
      final openY = CandlePixelGrid.snapToPixel(viewport.yForPrice(open), dpr);
      final closeY = CandlePixelGrid.snapToPixel(viewport.yForPrice(close), dpr);
      final highY = CandlePixelGrid.snapToPixel(viewport.yForPrice(high), dpr);
      final lowY = CandlePixelGrid.snapToPixel(viewport.yForPrice(low), dpr);
      final isBull = close >= open;
      final Path p;
      if (overrideColor != null) {
        p = (overridePaths ??= <Color, Path>{})
            .putIfAbsent(overrideColor, Path.new);
      } else if (isBull) {
        p = bullPath;
        bullCount++;
      } else {
        p = bearPath;
        bearCount++;
      }
      p
        ..moveTo(cx, highY)
        ..lineTo(cx, lowY)
        ..moveTo(cx - tickHalfW, openY)
        ..lineTo(cx, openY)
        ..moveTo(cx, closeY)
        ..lineTo(cx + tickHalfW, closeY);
    }

    if (viewport.barSpacing * dpr < 1.5 && last > first) {
      int? curCol;
      var aggOpen = 0.0;
      var aggHigh = -double.infinity;
      var aggLow = double.infinity;
      var aggClose = 0.0;
      Color? aggColor;

      void flushCol() {
        if (curCol == null) return;
        addOhlcBar(
          rawX: curCol / dpr,
          open: aggOpen,
          high: aggHigh,
          low: aggLow,
          close: aggClose,
          overrideColor: aggColor,
        );
      }

      for (var i = first; i <= last; i++) {
        final c = candles[i];
        final col = (viewport.xForBarIndex(i.toDouble()) * dpr).floor();
        final ov = (barColorOverrides != null && i < barColorOverrides.length)
            ? barColorOverrides[i]
            : null;
        if (curCol != col) {
          flushCol();
          curCol = col;
          aggOpen = c.open;
          aggHigh = c.high;
          aggLow = c.low;
          aggClose = c.close;
          aggColor = ov;
        } else {
          if (c.high > aggHigh) aggHigh = c.high;
          if (c.low < aggLow) aggLow = c.low;
          aggClose = c.close;
          aggColor = ov ?? aggColor;
        }
      }
      flushCol();
    } else {
      for (var i = first; i <= last; i++) {
        final c = candles[i];
        final ov = (barColorOverrides != null && i < barColorOverrides.length)
            ? barColorOverrides[i]
            : null;
        addOhlcBar(
          rawX: viewport.xForBarIndex(i.toDouble()),
          open: c.open,
          high: c.high,
          low: c.low,
          close: c.close,
          overrideColor: ov,
        );
      }
    }

    if (bullCount > 0) canvas.drawPath(bullPath, bullPaint);
    if (bearCount > 0) canvas.drawPath(bearPath, bearPaint);
    if (overridePaths != null) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW;
      for (final entry in overridePaths!.entries) {
        p.color = entry.key;
        canvas.drawPath(entry.value, p);
      }
    }
  }

  static void _paintBaseline({
    required Canvas canvas,
    required Rect plotRect,
    required ChartCoordinateMapper mapper,
    required CandlePixelLayout layout,
    required FintechChartTheme theme,
    int? minBarIndex,
    int? maxBarIndex,
    bool drawReferenceLine = true,
  }) {
    final range = mapper.visibleBarRange();
    if (range == null) return;
    final candles = mapper.candles;
    final viewport = mapper.viewport;
    final rawStart = math.max(0, range.firstIndex - 1);
    final rawEnd = math.min(candles.length - 1, range.lastIndex + 1);
    final startIdx = math.max(rawStart, minBarIndex ?? 0);
    final endIdx = math.min(rawEnd, maxBarIndex ?? candles.length - 1);
    if (startIdx > endIdx) return;

    final basePrice = viewport.scaleAnchorPrice ??
        (viewport.minPrice + viewport.maxPrice) * 0.5;
    final baseY =
        viewport.yForPrice(basePrice).clamp(plotRect.top, plotRect.bottom);

    final dpr = layout.devicePixelRatio;
    final path = Path();
    var firstX = 0.0;
    var lastX = 0.0;

    if (viewport.barSpacing * dpr < 1.5 && endIdx - startIdx > 4) {
      int? curCol;
      var colMinC = double.infinity;
      var colMaxC = -double.infinity;
      var colLastC = 0.0;
      var colStarted = false;

      void flushCol() {
        if (curCol == null) return;
        final x = curCol / dpr;
        final yMin = viewport.yForPrice(colMinC);
        final yMax = viewport.yForPrice(colMaxC);
        final yLast = viewport.yForPrice(colLastC);
        if (!colStarted) {
          firstX = x;
          path.moveTo(x, yLast);
          colStarted = true;
        } else {
          if ((yMin - yMax).abs() > 0.5) {
            path.lineTo(x, yMin);
            path.lineTo(x, yMax);
          }
          path.lineTo(x, yLast);
        }
        lastX = x;
      }

      for (var i = startIdx; i <= endIdx; i++) {
        final col = (viewport.xForBarIndex(i.toDouble()) * dpr).floor();
        final cVal = candles[i].close;
        if (curCol != col) {
          flushCol();
          curCol = col;
          colMinC = cVal;
          colMaxC = cVal;
          colLastC = cVal;
        } else {
          if (cVal < colMinC) colMinC = cVal;
          if (cVal > colMaxC) colMaxC = cVal;
          colLastC = cVal;
        }
      }
      flushCol();
    } else {
      firstX = viewport.xForBarIndex(startIdx.toDouble());
      final firstY = viewport.yForPrice(candles[startIdx].close);
      path.moveTo(firstX, firstY);
      lastX = firstX;
      for (var i = startIdx + 1; i <= endIdx; i++) {
        final x = viewport.xForBarIndex(i.toDouble());
        final y = viewport.yForPrice(candles[i].close);
        path.lineTo(x, y);
        lastX = x;
      }
    }

    if (drawReferenceLine) {
      final baseLinePaint = Paint()
        ..color = theme.axisBorderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      const dash = 4.0;
      for (var x = plotRect.left; x < plotRect.right; x += dash * 2) {
        canvas.drawLine(
          Offset(x, baseY),
          Offset(math.min(plotRect.right, x + dash), baseY),
          baseLinePaint,
        );
      }
    }

    if (endIdx > startIdx) {
      final areaPath = Path.from(path)
        ..lineTo(lastX, baseY)
        ..lineTo(firstX, baseY)
        ..close();

      final upperClip = viewport.invertedScale
          ? Rect.fromLTRB(
              plotRect.left,
              baseY,
              plotRect.right,
              plotRect.bottom,
            )
          : Rect.fromLTRB(
              plotRect.left,
              plotRect.top,
              plotRect.right,
              baseY,
            );
      canvas.save();
      canvas.clipRect(upperClip);
      canvas.drawPath(
        areaPath,
        Paint()
          ..style = PaintingStyle.fill
          ..shader = ui.Gradient.linear(
            Offset(0, viewport.invertedScale ? plotRect.bottom : plotRect.top),
            Offset(0, baseY),
            <Color>[
              theme.bullishColor.withValues(alpha: 0.28),
              theme.bullishColor.withValues(alpha: 0.02),
            ],
          ),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = theme.bullishColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = theme.lineStrokeWidth,
      );
      canvas.restore();

      final lowerClip = viewport.invertedScale
          ? Rect.fromLTRB(
              plotRect.left,
              plotRect.top,
              plotRect.right,
              baseY,
            )
          : Rect.fromLTRB(
              plotRect.left,
              baseY,
              plotRect.right,
              plotRect.bottom,
            );
      canvas.save();
      canvas.clipRect(lowerClip);
      canvas.drawPath(
        areaPath,
        Paint()
          ..style = PaintingStyle.fill
          ..shader = ui.Gradient.linear(
            Offset(0, baseY),
            Offset(0, viewport.invertedScale ? plotRect.top : plotRect.bottom),
            <Color>[
              theme.bearishColor.withValues(alpha: 0.02),
              theme.bearishColor.withValues(alpha: 0.28),
            ],
          ),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = theme.bearishColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = theme.lineStrokeWidth,
      );
      canvas.restore();
    }
  }

  static void _paintColumns({
    required Canvas canvas,
    required Rect plotRect,
    required ChartCoordinateMapper mapper,
    required CandlePixelLayout layout,
    required FintechChartTheme theme,
    List<Color?>? barColorOverrides,
    int? minBarIndex,
    int? maxBarIndex,
  }) {
    final range = mapper.visibleBarRange();
    if (range == null) return;
    final first = math.max(range.firstIndex, minBarIndex ?? 0);
    final last = math.min(range.lastIndex, maxBarIndex ?? range.lastIndex);
    if (first > last) return;

    final candles = mapper.candles;
    final viewport = mapper.viewport;
    final dpr = layout.devicePixelRatio;
    final halfW = math.max(1.0 / dpr, layout.candleWidth * 0.45);
    final anchorY = viewport.invertedScale ? plotRect.top : plotRect.bottom;

    final bullPaint = Paint()
      ..color = theme.bullishColor
      ..style = PaintingStyle.fill;
    final bearPaint = Paint()
      ..color = theme.bearishColor
      ..style = PaintingStyle.fill;

    final bullPath = Path();
    final bearPath = Path();
    Map<Color, Path>? overridePaths;
    var bullCount = 0;
    var bearCount = 0;

    void addCol({
      required double cx,
      required double close,
      required bool isBull,
      Color? overrideColor,
    }) {
      final closeY = CandlePixelGrid.snapToPixel(viewport.yForPrice(close), dpr);
      final left = CandlePixelGrid.snapToPixel(cx - halfW, dpr);
      final right = math.max(
        left + 1.0 / dpr,
        CandlePixelGrid.snapToPixel(cx + halfW, dpr),
      );
      final rect = Rect.fromLTRB(
        left,
        math.min(closeY, anchorY),
        right,
        math.max(closeY, anchorY),
      );
      if (overrideColor != null) {
        (overridePaths ??= <Color, Path>{})
            .putIfAbsent(overrideColor, Path.new)
            .addRect(rect);
      } else if (isBull) {
        bullPath.addRect(rect);
        bullCount++;
      } else {
        bearPath.addRect(rect);
        bearCount++;
      }
    }

    if (viewport.barSpacing * dpr < 1.5 && last > first) {
      int? curCol;
      var extClose = 0.0;
      var extDist = -1.0;
      var lastBull = true;
      Color? aggColor;
      final baseRef = (viewport.minPrice + viewport.maxPrice) * 0.5;

      void flushCol() {
        if (curCol == null) return;
        addCol(
          cx: curCol / dpr,
          close: extClose,
          isBull: lastBull,
          overrideColor: aggColor,
        );
      }

      for (var i = first; i <= last; i++) {
        final c = candles[i];
        final col = (viewport.xForBarIndex(i.toDouble()) * dpr).floor();
        final ov = (barColorOverrides != null && i < barColorOverrides.length)
            ? barColorOverrides[i]
            : null;
        final dist = viewport.invertedScale
            ? (baseRef - c.close)
            : c.close;
        if (curCol != col) {
          flushCol();
          curCol = col;
          extClose = c.close;
          extDist = dist;
          lastBull = c.isBullish;
          aggColor = ov;
        } else {
          if (dist > extDist) {
            extDist = dist;
            extClose = c.close;
          }
          lastBull = c.isBullish;
          aggColor = ov ?? aggColor;
        }
      }
      flushCol();
    } else {
      for (var i = first; i <= last; i++) {
        final c = candles[i];
        final ov = (barColorOverrides != null && i < barColorOverrides.length)
            ? barColorOverrides[i]
            : null;
        addCol(
          cx: viewport.xForBarIndex(i.toDouble()),
          close: c.close,
          isBull: c.isBullish,
          overrideColor: ov,
        );
      }
    }

    if (bullCount > 0) canvas.drawPath(bullPath, bullPaint);
    if (bearCount > 0) canvas.drawPath(bearPath, bearPaint);
    if (overridePaths != null) {
      final p = Paint()..style = PaintingStyle.fill;
      for (final entry in overridePaths!.entries) {
        p.color = entry.key;
        canvas.drawPath(entry.value, p);
      }
    }
  }
}
