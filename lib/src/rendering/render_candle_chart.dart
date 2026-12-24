import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../controllers/compare_symbol_controller.dart';
import '../core/axis_calculator.dart';
import '../core/candle_pixel_grid.dart';
import '../core/chart_coordinates.dart';
import '../indicators/volume_profile.dart';
import '../models/candle.dart';
import '../models/chart_theme.dart';
import '../models/chart_type.dart';
import '../utils/canvas_wrapper.dart';
import '../utils/text_painter_cache.dart';
import 'render_base_chart.dart';
import 'series_painters.dart';

/// Callback invoked after [RenderCandleChart] finishes painting with the latest
/// [CandleChartRenderDetails].
typedef CandleRenderDetailsCallback = void Function(
  CandleChartRenderDetails details,
);

/// High-performance candlestick [RenderBox] implementing pixel-snapped bodies
/// and wicks, nice-step axis ticks, viewport-aware LTP line, and cached
/// axis text rendering.
class RenderCandleChart extends RenderBaseChart {
  /// Creates a [RenderCandleChart].
  RenderCandleChart({
    required super.controller,
    required super.theme,
    required super.devicePixelRatio,
    CompareSymbolController? compareController,
    this.onRenderDetails,
  }) {
    _compareController = compareController;
  }

  /// Optional comparison symbol overlay controller.
  CompareSymbolController? _compareController;

  /// Active comparison symbol controller.
  CompareSymbolController? get compareController => _compareController;
  set compareController(CompareSymbolController? value) {
    if (identical(_compareController, value)) return;
    if (attached) {
      _compareController?.removeListener(markNeedsPaint);
    }
    _compareController = value;
    if (attached) {
      _compareController?.addListener(markNeedsPaint);
    }
    markNeedsPaint();
  }

  /// Optional callback notified on each paint with computed geometry.
  CandleRenderDetailsCallback? onRenderDetails;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _compareController?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _compareController?.removeListener(markNeedsPaint);
    _disposePictureCache();
    super.detach();
  }

  final ChartTextPainterCache _textCache = ChartTextPainterCache(
    maxEntries: 256,
  );

  CandleChartRenderDetails? _lastRenderDetails;

  /// Most recently painted [CandleChartRenderDetails], if any.
  CandleChartRenderDetails? get lastRenderDetails => _lastRenderDetails;

  ui.Picture? _historyPicture;
  _HistoryPictureKey? _historyPictureKey;
  double _historyRefMinPrice = 0.0;
  double _historyRefMaxPrice = 100.0;
  ui.Picture? _volumePicture;
  _VolumePictureKey? _volumePictureKey;
  double _volumeRefMaxVol = 0.0;
  int _historyPictureBuildCount = 0;
  int _historyPictureHitCount = 0;

  String? _lastLtpText;
  TextStyle? _lastLtpStyle;
  TextPainter? _ltpLabelTp;
  int? _lastCdSecond;
  TextStyle? _lastCdStyle;
  TextPainter? _cdLabelTp;

  /// Number of times historical grid/watermark/candles were recorded into the
  /// GPU `ui.Picture` cache.
  int get historyPictureBuildCount => _historyPictureBuildCount;

  /// Number of paints served from the cached historical `ui.Picture`.
  int get historyPictureHitCount => _historyPictureHitCount;

  /// Whether a cached historical `ui.Picture` is currently held.
  bool get hasHistoryPicture => _historyPicture != null;

  void _disposePictureCache() {
    _historyPicture?.dispose();
    _historyPicture = null;
    _historyPictureKey = null;
    _volumePicture?.dispose();
    _volumePicture = null;
    _volumePictureKey = null;
  }

  TextPainter _obtainLtpTextPainter(String text, TextStyle style) {
    if (_ltpLabelTp != null && _lastLtpText == text && _lastLtpStyle == style) {
      return _ltpLabelTp!;
    }
    _ltpLabelTp?.dispose();
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    _lastLtpText = text;
    _lastLtpStyle = style;
    _ltpLabelTp = tp;
    return tp;
  }

  TextPainter _obtainCountdownTextPainter(
    int barEndMs,
    int nowMs,
    TextStyle style,
  ) {
    final remainingSec = math.max(0, ((barEndMs - nowMs) / 1000).ceil());
    if (_cdLabelTp != null &&
        _lastCdSecond == remainingSec &&
        _lastCdStyle == style) {
      return _cdLabelTp!;
    }
    _cdLabelTp?.dispose();
    final text = formatBarCountdown(remainingSec * 1000);
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    _lastCdSecond = remainingSec;
    _lastCdStyle = style;
    _cdLabelTp = tp;
    return tp;
  }

  final Paint _bgPaint = Paint();
  final Paint _gridPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _sessionBreakPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _volBullPaint = Paint()..style = PaintingStyle.fill;
  final Paint _volBearPaint = Paint()..style = PaintingStyle.fill;
  final Paint _borderPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _ltpLinePaint = Paint()..style = PaintingStyle.stroke;
  final Paint _ltpPillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _hlDotFillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _hlDotRingPaint = Paint()..style = PaintingStyle.stroke;

  /// Computes plot, Y-axis, and X-axis bounds for [targetSize].
  Rect computePlotRect([Size? targetSize]) {
    final s = targetSize ?? size;
    final cfg = controller.config;
    final plotW = math.max(1.0, s.width - cfg.yAxisWidth);
    final plotH = math.max(1.0, s.height - cfg.xAxisHeight);
    return Rect.fromLTWH(0, 0, plotW, plotH);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;

    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    final details = paintCanvas(canvas, size);
    canvas.restore();

    _lastRenderDetails = details;
    onRenderDetails?.call(details);
  }

  /// Paints the chart surface directly onto [canvas] at [paintSize] without
  /// requiring attachment to a live [PipelineOwner] (also used for offscreen
  /// snapshot export).
  CandleChartRenderDetails paintCanvas(Canvas canvas, Size paintSize) {
    final cfg = controller.config;
    final plotRect = computePlotRect(paintSize);
    final yAxisRect = Rect.fromLTWH(
      plotRect.right,
      0,
      math.max(0.0, paintSize.width - plotRect.right),
      plotRect.height,
    );
    final xAxisRect = Rect.fromLTWH(
      0,
      plotRect.bottom,
      plotRect.width,
      math.max(0.0, paintSize.height - plotRect.bottom),
    );

    final mapper = controller.createMapper(plotRect);
    final viewport = mapper.viewport;
    final pixelLayout = CandlePixelGrid.computeLayout(
      barSpacing: viewport.barSpacing,
      devicePixelRatio: devicePixelRatio,
      minWickWidth: theme.wickStrokeWidth,
    );

    // 1. Axis tick calculations
    final customFormatter =
        (viewport.scaleMode == PriceScaleMode.linear ||
            viewport.scaleMode == PriceScaleMode.logarithmic)
        ? cfg.priceFormatter
        : null;
    final yTicks = AxisTickCalculator.computeYTicks(
      viewport: viewport,
      decimalPlaces: cfg.decimalPlaces,
      formatter: customFormatter,
    );
    final xTicks = AxisTickCalculator.computeXTicks(
      mapper: mapper,
      utcOffsetMinutes: controller.marketHours?.utcOffsetMinutes ?? 0,
    );

    // 2–3. Background + Grid + Session breaks + Watermark + Volume + Series
    // Single-pass visible stats avoids multiple full-window loops per frame.
    final candles = mapper.candles;
    final n = candles.length;
    final visibleRange = mapper.visibleBarRange();
    final _VisibleStats? visibleStats = visibleRange == null
        ? null
        : _computeVisibleStats(
            candles,
            visibleRange.firstIndex,
            visibleRange.lastIndex,
          );
    final maxVisibleVolume = visibleStats?.maxVolume ?? 0.0;

    final useCache =
        attached &&
        cfg.enablePictureCache &&
        paintSize.width > 0 &&
        paintSize.height > 0 &&
        n >= 2;

    if (!useCache) {
      _disposePictureCache();
      _bgPaint.color = theme.backgroundColor;
      canvas.drawRect(Offset.zero & paintSize, _bgPaint);

      canvas.save();
      canvas.clipRect(plotRect);

      _paintStaticPlotBackground(
        canvas: canvas,
        plotRect: plotRect,
        mapper: mapper,
        yTicks: yTicks,
        xTicks: xTicks,
        cfg: cfg,
      );

      if (cfg.showVolumeOverlay) {
        _paintVolumeOverlay(
          canvas,
          plotRect,
          mapper,
          pixelLayout,
          cfg,
          maxVol: maxVisibleVolume,
        );
      }

      if (cfg.showVolumeProfile) {
        _paintVolumeProfile(canvas, plotRect, mapper, cfg);
      }

      ChartSeriesPainter.paint(
        canvas: canvas,
        plotRect: plotRect,
        mapper: mapper,
        layout: pixelLayout,
        theme: theme,
        chartType: controller.chartType,
        barColorOverrides: controller.barColorOverrides,
      );
    } else {
      final histMaxIdx = n - 2;
      final overrides = controller.barColorOverrides;
      int? visibleOverrideHash;
      if (overrides != null && visibleRange != null) {
        final endHashIdx = math.min(visibleRange.lastIndex, histMaxIdx);
        if (visibleRange.firstIndex <= endHashIdx &&
            visibleRange.firstIndex < overrides.length) {
          visibleOverrideHash = Object.hashAll(<Object?>[
            for (
              var i = visibleRange.firstIndex;
              i <= endHashIdx && i < overrides.length;
              i++
            )
              overrides[i],
          ]);
        }
      }

      _bgPaint.color = theme.backgroundColor;
      canvas.drawRect(Offset.zero & paintSize, _bgPaint);

      canvas.save();
      canvas.clipRect(plotRect);

      // Grid/session-breaks/watermark are cheap and vary directly with ticks.
      _paintStaticPlotBackground(
        canvas: canvas,
        plotRect: plotRect,
        mapper: mapper,
        yTicks: yTicks,
        xTicks: xTicks,
        cfg: cfg,
      );

      // Historical Volume Picture (reused via vertical bottom-anchored GPU scale on spikes).
      if (cfg.showVolumeOverlay && maxVisibleVolume > 0.0) {
        final volKey = _VolumePictureKey(
          plotRect: plotRect,
          devicePixelRatio: devicePixelRatio,
          bullColor: theme.bullishColor,
          bearColor: theme.bearishColor,
          rightBarIndex: viewport.rightBarIndex,
          barSpacing: viewport.barSpacing,
          volumeOverlayHeightFraction: cfg.volumeOverlayHeightFraction,
          candlesLength: n,
          firstTimestampMs: candles.first.timestampMs,
          historyRevision: controller.historyRevision,
          penultimateCandle: candles[histMaxIdx],
        );
        final vScale =
            (_volumePicture != null &&
                _volumePictureKey == volKey &&
                _volumeRefMaxVol > 0.0)
            ? (_volumeRefMaxVol / maxVisibleVolume)
            : 0.0;
        final canTransformVol = vScale >= 0.25 && vScale <= 4.0;
        if (!canTransformVol) {
          final volRecorder = ui.PictureRecorder();
          final volCanvas = Canvas(volRecorder);
          _paintVolumeOverlay(
            volCanvas,
            plotRect,
            mapper,
            pixelLayout,
            cfg,
            maxVol: maxVisibleVolume,
            minBarIndex: 0,
            maxBarIndex: histMaxIdx,
          );
          _volumePicture?.dispose();
          _volumePicture = volRecorder.endRecording();
          _volumePictureKey = volKey;
          _volumeRefMaxVol = maxVisibleVolume;
          canvas.drawPicture(_volumePicture!);
        } else if ((vScale - 1.0).abs() <= 1e-6) {
          canvas.drawPicture(_volumePicture!);
        } else {
          canvas.save();
          canvas.translate(0.0, plotRect.bottom * (1.0 - vScale));
          canvas.scale(1.0, vScale);
          canvas.drawPicture(_volumePicture!);
          canvas.restore();
        }
      } else {
        _volumePicture?.dispose();
        _volumePicture = null;
        _volumePictureKey = null;
      }

      // Historical Series Picture (reused via GPU Y-affine transform on volatile swings!).
      final allowAffineY =
          viewport.scaleMode == PriceScaleMode.linear &&
          !viewport.invertedScale &&
          controller.chartType != CandleChartType.baseline;
      final cacheKey = _HistoryPictureKey(
        paintSize: paintSize,
        devicePixelRatio: devicePixelRatio,
        chartType: controller.chartType,
        theme: theme,
        rightBarIndex: viewport.rightBarIndex,
        barSpacing: viewport.barSpacing,
        scaleMode: viewport.scaleMode,
        invertedScale: viewport.invertedScale,
        exactMinPrice: allowAffineY ? null : viewport.minPrice,
        exactMaxPrice: allowAffineY ? null : viewport.maxPrice,
        scaleAnchorPrice: viewport.scaleAnchorPrice,
        candlesLength: n,
        firstTimestampMs: candles.first.timestampMs,
        historyRevision: controller.historyRevision,
        penultimateCandle: candles[histMaxIdx],
        visibleOverrideHash: visibleOverrideHash,
      );

      final curSpan = viewport.maxPrice - viewport.minPrice;
      final refSpan = _historyRefMaxPrice - _historyRefMinPrice;
      final yScale = (allowAffineY && curSpan > 1e-12 && refSpan > 1e-12)
          ? (refSpan / curSpan)
          : 1.0;
      final bool canReuseHistory =
          _historyPicture != null &&
          _historyPictureKey == cacheKey &&
          (!allowAffineY || (yScale >= 0.65 && yScale <= 1.55));

      if (canReuseHistory) {
        _historyPictureHitCount++;
        if (allowAffineY && (yScale - 1.0).abs() > 1e-6 ||
            (allowAffineY &&
                (viewport.minPrice - _historyRefMinPrice).abs() > 1e-9)) {
          final yRefMinInCur = viewport.yForPrice(_historyRefMinPrice);
          final ty = yRefMinInCur - yScale * plotRect.bottom;
          canvas.save();
          canvas.translate(0.0, ty);
          canvas.scale(1.0, yScale);
          canvas.drawPicture(_historyPicture!);
          canvas.restore();
        } else {
          canvas.drawPicture(_historyPicture!);
        }
      } else {
        final recorder = ui.PictureRecorder();
        final picCanvas = Canvas(recorder);
        ChartSeriesPainter.paint(
          canvas: picCanvas,
          plotRect: plotRect,
          mapper: mapper,
          layout: pixelLayout,
          theme: theme,
          chartType: controller.chartType,
          barColorOverrides: overrides,
          minBarIndex: 0,
          maxBarIndex: histMaxIdx,
          drawBaselineReference: true,
        );

        _historyPicture?.dispose();
        _historyPicture = recorder.endRecording();
        _historyPictureKey = cacheKey;
        _historyRefMinPrice = viewport.minPrice;
        _historyRefMaxPrice = viewport.maxPrice;
        _historyPictureBuildCount++;
        canvas.drawPicture(_historyPicture!);
      }

      // Live tail pass above cached history picture.
      if (cfg.showVolumeOverlay) {
        _paintVolumeOverlay(
          canvas,
          plotRect,
          mapper,
          pixelLayout,
          cfg,
          maxVol: maxVisibleVolume,
          minBarIndex: n - 1,
          maxBarIndex: n - 1,
        );
      }

      if (cfg.showVolumeProfile) {
        _paintVolumeProfile(canvas, plotRect, mapper, cfg);
      }

      final isConnectedLine =
          controller.chartType == CandleChartType.line ||
          controller.chartType == CandleChartType.stepLine ||
          controller.chartType == CandleChartType.area ||
          controller.chartType == CandleChartType.baseline;
      ChartSeriesPainter.paint(
        canvas: canvas,
        plotRect: plotRect,
        mapper: mapper,
        layout: pixelLayout,
        theme: theme,
        chartType: controller.chartType,
        barColorOverrides: overrides,
        minBarIndex: isConnectedLine ? math.max(0, n - 2) : n - 1,
        maxBarIndex: n - 1,
        drawBaselineReference: false,
      );
    }

    if (_compareController != null && _compareController!.series.isNotEmpty) {
      _paintCompareSeries(canvas, plotRect, mapper, cfg);
    }

    if (cfg.showHighLowLabels && visibleStats != null) {
      _paintHighLowCallouts(canvas, plotRect, mapper, cfg, visibleStats);
    }

    if (cfg.showLtpLine && controller.latestCandle != null) {
      final latest = controller.latestCandle!;
      final ltpColor = cfg.useDirectionalLtpColor
          ? (latest.isBullish ? theme.bullishColor : theme.bearishColor)
          : theme.ltpLineColor;
      _paintLtpLine(canvas, plotRect, viewport, latest.close, ltpColor);
    }

    canvas.restore(); // End plot clip

    // 4. Axis borders & labels
    if (cfg.showAxisBorders) {
      _paintAxisBorders(canvas, plotRect, paintSize);
    }
    _paintYAxis(canvas, yAxisRect, viewport, yTicks, cfg);
    _paintXAxis(canvas, xAxisRect, xTicks);

    return CandleChartRenderDetails(
      size: paintSize,
      plotRect: plotRect,
      yAxisRect: yAxisRect,
      xAxisRect: xAxisRect,
      viewport: viewport,
      mapper: mapper,
      pixelLayout: pixelLayout,
    );
  }

  void _paintStaticPlotBackground({
    required Canvas canvas,
    required Rect plotRect,
    required ChartCoordinateMapper mapper,
    required List<YAxisTick> yTicks,
    required List<XAxisTick> xTicks,
    required CandleChartConfig cfg,
  }) {
    if (cfg.showGrid && (cfg.showHorizontalGrid || cfg.showVerticalGrid)) {
      _paintGrid(
        canvas,
        plotRect,
        yTicks,
        xTicks,
        horizontal: cfg.showHorizontalGrid,
        vertical: cfg.showVerticalGrid,
      );
    }
    if (cfg.showSessionBreaks) {
      _paintSessionBreaks(canvas, plotRect, mapper);
    }
    if (cfg.showWatermark) {
      _paintWatermark(canvas, plotRect, cfg);
    }
  }

  _VisibleStats _computeVisibleStats(
    List<Candle> candles,
    int firstIndex,
    int lastIndex,
  ) {
    var maxVol = 0.0;
    var highIdx = firstIndex;
    var lowIdx = firstIndex;
    var maxHigh = candles[firstIndex].high;
    var minLow = candles[firstIndex].low;
    final firstVol = candles[firstIndex].volume;
    if (firstVol.isFinite && firstVol > maxVol) maxVol = firstVol;

    for (var i = firstIndex + 1; i <= lastIndex; i++) {
      final c = candles[i];
      if (c.volume.isFinite && c.volume > maxVol) maxVol = c.volume;
      if (c.high > maxHigh) {
        maxHigh = c.high;
        highIdx = i;
      }
      if (c.low < minLow) {
        minLow = c.low;
        lowIdx = i;
      }
    }
    return _VisibleStats(
      maxVolume: maxVol,
      highIdx: highIdx,
      maxHigh: maxHigh,
      lowIdx: lowIdx,
      minLow: minLow,
    );
  }

  void _paintGrid(
    Canvas canvas,
    Rect plotRect,
    List<YAxisTick> yTicks,
    List<XAxisTick> xTicks, {
    required bool horizontal,
    required bool vertical,
  }) {
    _gridPaint
      ..color = theme.gridColor
      ..strokeWidth = theme.gridStrokeWidth;

    if (horizontal) {
      for (final tick in yTicks) {
        final y = CandlePixelGrid.snapToPixelCenter(
          tick.y,
          devicePixelRatio,
          strokeWidth: theme.gridStrokeWidth,
        );
        canvas.drawLine(
          Offset(plotRect.left, y),
          Offset(plotRect.right, y),
          _gridPaint,
        );
      }
    }

    if (vertical) {
      for (final tick in xTicks) {
        final x = CandlePixelGrid.snapToPixelCenter(
          tick.x,
          devicePixelRatio,
          strokeWidth: theme.gridStrokeWidth,
        );
        canvas.drawLine(
          Offset(x, plotRect.top),
          Offset(x, plotRect.bottom),
          _gridPaint,
        );
      }
    }
  }

  void _paintWatermark(Canvas canvas, Rect plotRect, CandleChartConfig cfg) {
    final primaryText =
        (cfg.watermarkText != null && cfg.watermarkText!.trim().isNotEmpty)
        ? cfg.watermarkText!
        : controller.timeframe.label;
    final secondaryText = cfg.watermarkSecondaryText;
    final baseColor =
        cfg.watermarkColor ??
        (theme.axisTextStyle.color ?? const Color(0xFF94A3B8)).withValues(
          alpha: 0.14,
        );

    final primaryTp = _textCache.obtain(
      primaryText,
      TextStyle(
        color: baseColor,
        fontSize: cfg.watermarkFontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
    );

    if (secondaryText != null && secondaryText.trim().isNotEmpty) {
      final subTp = _textCache.obtain(
        secondaryText,
        TextStyle(
          color: baseColor,
          fontSize: math.max(12.0, cfg.watermarkFontSize * 0.45),
          fontWeight: FontWeight.w500,
        ),
      );
      final totalH = primaryTp.height + 4.0 + subTp.height;
      final top = plotRect.center.dy - totalH * 0.5;
      primaryTp.paint(
        canvas,
        Offset(plotRect.center.dx - primaryTp.width * 0.5, top),
      );
      subTp.paint(
        canvas,
        Offset(
          plotRect.center.dx - subTp.width * 0.5,
          top + primaryTp.height + 4.0,
        ),
      );
    } else {
      primaryTp.paint(
        canvas,
        Offset(
          plotRect.center.dx - primaryTp.width * 0.5,
          plotRect.center.dy - primaryTp.height * 0.5,
        ),
      );
    }
  }

  void _paintLtpLine(
    Canvas canvas,
    Rect plotRect,
    ChartViewport viewport,
    double lastClose,
    Color ltpColor,
  ) {
    final y = CandlePixelGrid.snapToPixelCenter(
      viewport.yForPrice(lastClose),
      devicePixelRatio,
    );
    if (y < plotRect.top || y > plotRect.bottom) return;

    _ltpLinePaint
      ..color = ltpColor
      ..strokeWidth = 1.0;

    canvas.drawDashedLineViewportAware(
      p1: Offset(plotRect.left, y),
      p2: Offset(plotRect.right, y),
      viewport: plotRect,
      paint: _ltpLinePaint,
      dashLength: theme.ltpDashLength,
      gapLength: theme.ltpGapLength,
    );
  }

  void _paintAxisBorders(Canvas canvas, Rect plotRect, Size paintSize) {
    _borderPaint
      ..color = theme.axisBorderColor
      ..strokeWidth = 1.0;

    final rightX = CandlePixelGrid.snapToPixelCenter(
      plotRect.right,
      devicePixelRatio,
    );
    final bottomY = CandlePixelGrid.snapToPixelCenter(
      plotRect.bottom,
      devicePixelRatio,
    );

    canvas.drawLine(
      Offset(rightX, 0),
      Offset(rightX, paintSize.height),
      _borderPaint,
    );
    canvas.drawLine(
      Offset(0, bottomY),
      Offset(paintSize.width, bottomY),
      _borderPaint,
    );
  }

  void _paintVolumeOverlay(
    Canvas canvas,
    Rect plotRect,
    ChartCoordinateMapper mapper,
    CandlePixelLayout pixelLayout,
    CandleChartConfig cfg, {
    required double maxVol,
    int? minBarIndex,
    int? maxBarIndex,
  }) {
    final range = mapper.visibleBarRange();
    if (range == null || mapper.candles.isEmpty || maxVol <= 0.0) return;

    final first = math.max(range.firstIndex, minBarIndex ?? 0);
    final last = math.min(range.lastIndex, maxBarIndex ?? range.lastIndex);
    if (first > last) return;

    final maxHeight = plotRect.height * cfg.volumeOverlayHeightFraction;
    final dpr = devicePixelRatio;
    final halfW = math.max(0.5 / dpr, pixelLayout.candleWidth * 0.5);
    _volBullPaint.color = theme.bullishColor.withValues(alpha: 0.22);
    _volBearPaint.color = theme.bearishColor.withValues(alpha: 0.22);

    final bullPath = Path();
    final bearPath = Path();
    var bullCount = 0;
    var bearCount = 0;
    final dxStep = mapper.viewport.barSpacing;
    final xStart = mapper.viewport.xForBarIndex(first.toDouble());

    if (dxStep * dpr < 1.5 && last > first) {
      int? curCol;
      var maxColVol = 0.0;
      var colBull = true;

      void flushVolCol() {
        if (curCol == null || maxColVol <= 0.0) return;
        final barH = (maxColVol / maxVol) * maxHeight;
        final cx = curCol / dpr;
        final rect = Rect.fromLTRB(
          cx - halfW,
          plotRect.bottom - barH,
          cx + halfW,
          plotRect.bottom,
        );
        if (colBull) {
          bullPath.addRect(rect);
          bullCount++;
        } else {
          bearPath.addRect(rect);
          bearCount++;
        }
      }

      var cx = xStart;
      for (var i = first; i <= last; i++, cx += dxStep) {
        final c = mapper.candles[i];
        final v = (c.volume.isFinite && c.volume > 0) ? c.volume : 0.0;
        final col = (cx * dpr).floor();
        if (curCol != col) {
          flushVolCol();
          curCol = col;
          maxColVol = v;
          colBull = c.isBullish;
        } else if (v >= maxColVol) {
          maxColVol = v;
          colBull = c.isBullish;
        }
      }
      flushVolCol();
    } else {
      var cx = xStart;
      for (var i = first; i <= last; i++, cx += dxStep) {
        final c = mapper.candles[i];
        if (!c.volume.isFinite || c.volume <= 0) continue;
        final barH = (c.volume / maxVol) * maxHeight;
        final rect = Rect.fromLTRB(
          cx - halfW,
          plotRect.bottom - barH,
          cx + halfW,
          plotRect.bottom,
        );
        if (c.isBullish) {
          bullPath.addRect(rect);
          bullCount++;
        } else {
          bearPath.addRect(rect);
          bearCount++;
        }
      }
    }

    if (bullCount > 0) canvas.drawPath(bullPath, _volBullPaint);
    if (bearCount > 0) canvas.drawPath(bearPath, _volBearPaint);
  }

  void _paintCompareSeries(
    Canvas canvas,
    Rect plotRect,
    ChartCoordinateMapper mapper,
    CandleChartConfig cfg,
  ) {
    final comp = _compareController;
    final range = mapper.visibleBarRange();
    if (comp == null || range == null || mapper.candles.isEmpty) return;

    final primary = mapper.candles;
    final vp = mapper.viewport;
    final startIdx = math.max(0, range.firstIndex - 1);
    final endIdx = math.min(primary.length - 1, range.lastIndex + 1);
    final anchorPrimary = primary[range.firstIndex].close;

    var tagIndex = 0;
    for (final s in comp.series) {
      if (!s.visible || s.candles.isEmpty) continue;
      final anchorComp = s.closeAtOrBefore(
        primary[range.firstIndex].timestampMs,
      );
      if (anchorComp == null || !anchorComp.isFinite) continue;

      final path = Path();
      var started = false;
      double? lastCompVal;
      for (var i = startIdx; i <= endIdx; i++) {
        final rawComp = s.closeAtOrBefore(primary[i].timestampMs);
        if (rawComp == null || !rawComp.isFinite) continue;
        lastCompVal = rawComp;
        final mappedPrice =
            (s.normalizeToPercentage &&
                anchorComp.abs() > 1e-9 &&
                anchorPrimary.abs() > 1e-9)
            ? anchorPrimary * (rawComp / anchorComp)
            : rawComp;
        final x = vp.xForBarIndex(i.toDouble());
        final y = vp.yForPrice(mappedPrice);
        if (!y.isFinite) continue;
        if (!started) {
          path.moveTo(x, y);
          started = true;
        } else {
          path.lineTo(x, y);
        }
      }
      if (!started) continue;

      canvas.drawPath(
        path,
        Paint()
          ..color = s.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = s.strokeWidth
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );

      if (lastCompVal != null && anchorComp.abs() > 1e-9) {
        final pct = ((lastCompVal - anchorComp) / anchorComp) * 100.0;
        final pctSign = pct >= 0 ? '+' : '';
        final label = s.normalizeToPercentage
            ? '${s.symbol} $pctSign${pct.toStringAsFixed(2)}%'
            : '${s.symbol} ${lastCompVal.toStringAsFixed(cfg.decimalPlaces)}';
        final tp = _textCache.obtain(
          label,
          TextStyle(color: s.color, fontSize: 10, fontWeight: FontWeight.w700),
        );
        final double top = plotRect.top + 8.0 + tagIndex * (tp.height + 6.0);
        final double left = math
            .max(plotRect.left + 8.0, plotRect.right - tp.width - 14.0)
            .toDouble();
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              left - 4.0,
              top - 2.0,
              tp.width + 8.0,
              tp.height + 4.0,
            ),
            const Radius.circular(4.0),
          ),
          Paint()..color = theme.backgroundColor.withValues(alpha: 0.78),
        );
        tp.paint(canvas, Offset(left, top));
        tagIndex++;
      }
    }
  }

  void _paintVolumeProfile(
    Canvas canvas,
    Rect plotRect,
    ChartCoordinateMapper mapper,
    CandleChartConfig cfg,
  ) {
    final range = mapper.visibleBarRange();
    if (range == null || mapper.candles.isEmpty) return;

    final result = VolumeProfileCalculator.compute(
      candles: mapper.candles,
      firstIndex: range.firstIndex,
      lastIndex: range.lastIndex,
      binCount: cfg.volumeProfileBins.clamp(6, 64),
    );
    if (result == null || result.maxBinVolume <= 0) return;

    final vp = mapper.viewport;
    final maxBarW =
        plotRect.width * cfg.volumeProfileWidthFraction.clamp(0.08, 0.5);

    if (cfg.showVolumeProfileValueArea) {
      final yVah = vp.yForPrice(result.vahPrice);
      final yVal = vp.yForPrice(result.valPrice);
      final vaTop = math.min(yVah, yVal).clamp(plotRect.top, plotRect.bottom);
      final vaBottom = math
          .max(yVah, yVal)
          .clamp(plotRect.top, plotRect.bottom);
      if (vaBottom > vaTop) {
        canvas.drawRect(
          Rect.fromLTRB(plotRect.left, vaTop, plotRect.right, vaBottom),
          Paint()
            ..color = const Color(0xFF38BDF8).withValues(alpha: 0.05)
            ..style = PaintingStyle.fill,
        );
      }
    }

    for (var b = 0; b < result.bins.length; b++) {
      final bin = result.bins[b];
      if (bin.totalVolume <= 0) continue;
      final y1 = vp.yForPrice(bin.minPrice);
      final y2 = vp.yForPrice(bin.maxPrice);
      final top = math.min(y1, y2) + 0.5;
      final bottom = math.max(y1, y2) - 0.5;
      if (bottom <= plotRect.top || top >= plotRect.bottom) continue;

      final inVa =
          bin.midPrice >= result.valPrice && bin.midPrice <= result.vahPrice;
      final alpha = b == result.pocBinIndex ? 0.45 : (inVa ? 0.30 : 0.14);
      final totalW = (bin.totalVolume / result.maxBinVolume) * maxBarW;
      final buyRatio = (bin.buyVolume / bin.totalVolume).clamp(0.0, 1.0);
      final buyW = totalW * buyRatio;
      final sellW = totalW - buyW;
      final rightX = plotRect.right;

      if (sellW > 0.5) {
        canvas.drawRect(
          Rect.fromLTRB(
            rightX - totalW,
            top,
            rightX - buyW,
            math.max(top + 1.0, bottom),
          ),
          Paint()..color = theme.bearishColor.withValues(alpha: alpha),
        );
      }
      if (buyW > 0.5) {
        canvas.drawRect(
          Rect.fromLTRB(
            rightX - buyW,
            top,
            rightX,
            math.max(top + 1.0, bottom),
          ),
          Paint()..color = theme.bullishColor.withValues(alpha: alpha),
        );
      }
    }

    // Highlighted Point of Control (POC) horizontal reference line + tag
    final pocY = vp.yForPrice(result.pocPrice);
    if (pocY >= plotRect.top && pocY <= plotRect.bottom) {
      const pocColor = Color(0xFFF59E0B);
      canvas.drawLine(
        Offset(plotRect.left, pocY),
        Offset(plotRect.right, pocY),
        Paint()
          ..color = pocColor.withValues(alpha: 0.85)
          ..strokeWidth = 1.25,
      );
      final pocText =
          'POC ${vp.formatDisplayValue(result.pocPrice, decimalPlaces: cfg.decimalPlaces)}';
      final tp = _textCache.obtain(
        pocText,
        const TextStyle(
          color: Color(0xFF0F172A),
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
      );
      final tagW = tp.width + 8.0;
      final tagH = tp.height + 4.0;
      final double tagTop = (pocY - tagH * 0.5)
          .clamp(plotRect.top, math.max(plotRect.top, plotRect.bottom - tagH))
          .toDouble();
      final tagLeft = plotRect.left + 8.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(tagLeft, tagTop, tagW, tagH),
          const Radius.circular(3.0),
        ),
        Paint()..color = pocColor,
      );
      tp.paint(canvas, Offset(tagLeft + 4.0, tagTop + 2.0));
    }
  }

  void _paintHighLowCallouts(
    Canvas canvas,
    Rect plotRect,
    ChartCoordinateMapper mapper,
    CandleChartConfig cfg,
    _VisibleStats stats,
  ) {
    final vp = mapper.viewport;
    _hlDotFillPaint.color =
        theme.axisTextStyle.color ?? const Color(0xFF94A3B8);
    _hlDotRingPaint
      ..color = theme.backgroundColor
      ..strokeWidth = 1.0;

    void drawExtremum(int barIndex, double price, {required bool isHigh}) {
      final x = CandlePixelGrid.snapToPixelCenter(
        vp.xForBarIndex(barIndex.toDouble()),
        devicePixelRatio,
      );
      final y = CandlePixelGrid.snapToPixelCenter(
        vp.yForPrice(price),
        devicePixelRatio,
      );
      if (!x.isFinite || !y.isFinite) return;
      if (x < plotRect.left || x > plotRect.right) return;

      canvas.drawCircle(Offset(x, y), 2.5, _hlDotFillPaint);
      canvas.drawCircle(Offset(x, y), 2.5, _hlDotRingPaint);

      final label = cfg.priceFormatter != null
          ? cfg.priceFormatter!(price)
          : AxisTickCalculator.formatPrice(
              price,
              decimalPlaces: cfg.decimalPlaces,
            );
      final tp = _textCache.obtain(
        label,
        theme.axisTextStyle.copyWith(fontSize: 10, fontWeight: FontWeight.w600),
      );
      final placeLeft = x + tp.width + 10.0 > plotRect.right;
      final labelX = placeLeft ? (x - tp.width - 5.0) : (x + 5.0);
      final double labelY = (isHigh ? (y - tp.height - 2.0) : (y + 2.0))
          .clamp(
            plotRect.top + 2.0,
            math.max(plotRect.top + 2.0, plotRect.bottom - tp.height - 2.0),
          )
          .toDouble();
      tp.paint(
        canvas,
        Offset(
          labelX.clamp(
            plotRect.left + 2.0,
            math.max(plotRect.left + 2.0, plotRect.right - tp.width - 2.0),
          ),
          labelY,
        ),
      );
    }

    drawExtremum(stats.highIdx, stats.maxHigh, isHigh: true);
    drawExtremum(stats.lowIdx, stats.minLow, isHigh: false);
  }

  void _paintSessionBreaks(
    Canvas canvas,
    Rect plotRect,
    ChartCoordinateMapper mapper,
  ) {
    if (controller.timeframe.durationMs >= Duration.millisecondsPerDay) return;
    // When zoomed far out into multi-week/all-history ranges, suppress dense
    // intraday session dividers to avoid 40+ vertical dashed lines cluttering.
    if (mapper.viewport.barSpacing * devicePixelRatio < 1.5) return;
    final range = mapper.visibleBarRange();
    if (range == null || mapper.candles.length < 2) return;

    const dayMs = Duration.millisecondsPerDay;
    final offsetMs = (controller.marketHours?.utcOffsetMinutes ?? 0) * 60000;
    _sessionBreakPaint
      ..color = theme.axisBorderColor.withValues(alpha: 0.55)
      ..strokeWidth = 1.0;

    final start = math.max(0, range.firstIndex - 1);
    final candles = mapper.candles;
    final dxStep = mapper.viewport.barSpacing;
    var rawX = mapper.viewport.xForBarIndex(start.toDouble());
    var prevDay = (candles[start].timestampMs + offsetMs) ~/ dayMs;

    final path = Path();
    var hasBreak = false;
    final topY = plotRect.top;
    final botY = plotRect.bottom;

    for (var i = start + 1; i <= range.lastIndex; i++) {
      rawX += dxStep;
      final curDay = (candles[i].timestampMs + offsetMs) ~/ dayMs;
      if (curDay != prevDay) {
        final x = CandlePixelGrid.snapToPixelCenter(rawX, devicePixelRatio);
        if (x >= plotRect.left && x <= plotRect.right) {
          hasBreak = true;
          for (var y = topY; y < botY; y += 8.0) {
            path
              ..moveTo(x, y)
              ..lineTo(x, math.min(botY, y + 4.0));
          }
        }
        prevDay = curDay;
      }
    }
    if (hasBreak) {
      canvas.drawPath(path, _sessionBreakPaint);
    }
  }

  /// Formats [remainingMs] cleanly as `MM:SS` or `HH:MM:SS` for the Y-axis
  /// bar-close countdown pill.
  static String formatBarCountdown(int remainingMs) {
    final clampedSecs = math.max(0, (remainingMs / 1000).ceil());
    final hours = clampedSecs ~/ 3600;
    final mins = (clampedSecs % 3600) ~/ 60;
    final secs = clampedSecs % 60;
    final mm = mins.toString().padLeft(2, '0');
    final ss = secs.toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$mm:$ss';
    }
    return '$mm:$ss';
  }

  void _paintYAxis(
    Canvas canvas,
    Rect yAxisRect,
    ChartViewport viewport,
    List<YAxisTick> ticks,
    CandleChartConfig cfg,
  ) {
    if (yAxisRect.width <= 0 || yAxisRect.height <= 0) return;

    canvas.save();
    canvas.clipRect(yAxisRect);

    // Precompute LTP + optional countdown pill bounds so colliding Y ticks
    // are skipped rather than drawn underneath/overlapping the countdown text.
    final latest = controller.latestCandle;
    var hasLtpPill = false;
    double ltpPillTop = 0.0;
    double ltpPillHeight = 0.0;
    double occupiedBottom = 0.0;
    TextPainter? ltpTp;
    TextPainter? cdTp;
    double cdTop = 0.0;
    var ltpPillColor = theme.ltpLineColor;

    if (cfg.showLtpLine && latest != null) {
      final y = viewport.yForPrice(latest.close);
      if (y >= yAxisRect.top && y <= yAxisRect.bottom) {
        hasLtpPill = true;
        ltpPillColor = cfg.useDirectionalLtpColor
            ? (latest.isBullish ? theme.bullishColor : theme.bearishColor)
            : theme.ltpLineColor;
        final label = viewport.formatDisplayValue(
          latest.close,
          decimalPlaces: cfg.decimalPlaces,
          priceFormatter: cfg.priceFormatter,
        );
        ltpTp = _obtainLtpTextPainter(label, theme.ltpPillTextStyle);
        ltpPillHeight = ltpTp.height + 6.0;
        ltpPillTop = (y - ltpPillHeight * 0.5)
            .clamp(
              yAxisRect.top,
              math.max(yAxisRect.top, yAxisRect.bottom - ltpPillHeight),
            )
            .toDouble();
        occupiedBottom = ltpPillTop + ltpPillHeight;

        if (cfg.showBarCountdown) {
          final barEndMs = latest.timestampMs + controller.timeframe.durationMs;
          final nowMs = DateTime.now().millisecondsSinceEpoch;
          cdTp = _obtainCountdownTextPainter(
            barEndMs,
            nowMs,
            theme.ltpPillTextStyle.copyWith(fontSize: 9.5),
          );
          cdTop = ltpPillTop + ltpPillHeight + 1.0;
          if (cdTop + cdTp.height + 3.0 <= yAxisRect.bottom) {
            occupiedBottom = cdTop + cdTp.height + 3.0;
          } else {
            cdTp = null;
          }
        }
      }
    }

    for (final tick in ticks) {
      final tp = _textCache.obtain(tick.label, theme.axisTextStyle);
      final double textY = (tick.y - tp.height * 0.5)
          .clamp(
            yAxisRect.top + 2.0,
            math.max(yAxisRect.top + 2.0, yAxisRect.bottom - tp.height - 2.0),
          )
          .toDouble();
      if (hasLtpPill) {
        final tickBottom = textY + tp.height;
        if (tickBottom >= ltpPillTop - 2.0 && textY <= occupiedBottom + 2.0) {
          continue;
        }
      }
      tp.paint(canvas, Offset(yAxisRect.left + 8.0, textY));
    }

    // LTP price + countdown pills on Y axis
    if (hasLtpPill && ltpTp != null) {
      final pillRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          yAxisRect.left + 3.0,
          ltpPillTop,
          math.max(0.0, yAxisRect.width - 6.0),
          ltpPillHeight,
        ),
        const Radius.circular(3.0),
      );
      _ltpPillPaint.color = ltpPillColor;
      canvas.drawRRect(pillRect, _ltpPillPaint);
      ltpTp.paint(canvas, Offset(yAxisRect.left + 8.0, ltpPillTop + 3.0));

      if (cdTp != null) {
        final cdRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            yAxisRect.left + 3.0,
            cdTop,
            math.max(0.0, yAxisRect.width - 6.0),
            cdTp.height + 3.0,
          ),
          const Radius.circular(3.0),
        );
        _ltpPillPaint.color = ltpPillColor.withValues(alpha: 0.78);
        canvas.drawRRect(cdRect, _ltpPillPaint);
        cdTp.paint(canvas, Offset(yAxisRect.left + 8.0, cdTop + 1.5));
      }
    }

    canvas.restore();
  }

  void _paintXAxis(Canvas canvas, Rect xAxisRect, List<XAxisTick> ticks) {
    if (xAxisRect.width <= 0 || xAxisRect.height <= 0) return;

    canvas.save();
    canvas.clipRect(xAxisRect);

    for (final tick in ticks) {
      final tp = _textCache.obtain(tick.label, theme.axisTextStyle);
      final textX = tick.x - tp.width * 0.5;
      final textY = xAxisRect.top + (xAxisRect.height - tp.height) * 0.5;
      if (textX < xAxisRect.left + 2.0 ||
          textX + tp.width > xAxisRect.right - 2.0) {
        continue;
      }
      tp.paint(canvas, Offset(textX, textY));
    }

    canvas.restore();
  }

  @override
  void dispose() {
    _disposePictureCache();
    _ltpLabelTp?.dispose();
    _ltpLabelTp = null;
    _cdLabelTp?.dispose();
    _cdLabelTp = null;
    _textCache.clear();
    super.dispose();
  }
}

class _VisibleStats {
  const _VisibleStats({
    required this.maxVolume,
    required this.highIdx,
    required this.maxHigh,
    required this.lowIdx,
    required this.minLow,
  });

  final double maxVolume;
  final int highIdx;
  final double maxHigh;
  final int lowIdx;
  final double minLow;
}

class _VolumePictureKey {
  const _VolumePictureKey({
    required this.plotRect,
    required this.devicePixelRatio,
    required this.bullColor,
    required this.bearColor,
    required this.rightBarIndex,
    required this.barSpacing,
    required this.volumeOverlayHeightFraction,
    required this.candlesLength,
    required this.firstTimestampMs,
    required this.historyRevision,
    required this.penultimateCandle,
  });

  final Rect plotRect;
  final double devicePixelRatio;
  final Color bullColor;
  final Color bearColor;
  final double rightBarIndex;
  final double barSpacing;
  final double volumeOverlayHeightFraction;
  final int candlesLength;
  final int firstTimestampMs;
  final int historyRevision;
  final Candle penultimateCandle;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is _VolumePictureKey &&
            other.plotRect == plotRect &&
            other.devicePixelRatio == devicePixelRatio &&
            other.bullColor == bullColor &&
            other.bearColor == bearColor &&
            other.rightBarIndex == rightBarIndex &&
            other.barSpacing == barSpacing &&
            other.volumeOverlayHeightFraction == volumeOverlayHeightFraction &&
            other.candlesLength == candlesLength &&
            other.firstTimestampMs == firstTimestampMs &&
            other.historyRevision == historyRevision &&
            other.penultimateCandle == penultimateCandle);
  }

  @override
  int get hashCode => Object.hash(
    plotRect,
    devicePixelRatio,
    bullColor,
    bearColor,
    rightBarIndex,
    barSpacing,
    volumeOverlayHeightFraction,
    candlesLength,
    firstTimestampMs,
    historyRevision,
    penultimateCandle,
  );
}

class _HistoryPictureKey {
  const _HistoryPictureKey({
    required this.paintSize,
    required this.devicePixelRatio,
    required this.chartType,
    required this.theme,
    required this.rightBarIndex,
    required this.barSpacing,
    required this.scaleMode,
    required this.invertedScale,
    required this.exactMinPrice,
    required this.exactMaxPrice,
    required this.scaleAnchorPrice,
    required this.candlesLength,
    required this.firstTimestampMs,
    required this.historyRevision,
    required this.penultimateCandle,
    required this.visibleOverrideHash,
  });

  final Size paintSize;
  final double devicePixelRatio;
  final CandleChartType chartType;
  final FintechChartTheme theme;
  final double rightBarIndex;
  final double barSpacing;
  final PriceScaleMode scaleMode;
  final bool invertedScale;
  final double? exactMinPrice;
  final double? exactMaxPrice;
  final double? scaleAnchorPrice;
  final int candlesLength;
  final int firstTimestampMs;
  final int historyRevision;
  final Candle penultimateCandle;
  final int? visibleOverrideHash;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is _HistoryPictureKey &&
            other.paintSize == paintSize &&
            other.devicePixelRatio == devicePixelRatio &&
            other.chartType == chartType &&
            other.theme == theme &&
            other.rightBarIndex == rightBarIndex &&
            other.barSpacing == barSpacing &&
            other.scaleMode == scaleMode &&
            other.invertedScale == invertedScale &&
            other.exactMinPrice == exactMinPrice &&
            other.exactMaxPrice == exactMaxPrice &&
            other.scaleAnchorPrice == scaleAnchorPrice &&
            other.candlesLength == candlesLength &&
            other.firstTimestampMs == firstTimestampMs &&
            other.historyRevision == historyRevision &&
            other.penultimateCandle == penultimateCandle &&
            other.visibleOverrideHash == visibleOverrideHash);
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    paintSize,
    devicePixelRatio,
    chartType,
    theme,
    rightBarIndex,
    barSpacing,
    scaleMode,
    invertedScale,
    exactMinPrice,
    exactMaxPrice,
    scaleAnchorPrice,
    candlesLength,
    firstTimestampMs,
    historyRevision,
    penultimateCandle,
    visibleOverrideHash,
  ]);
}
