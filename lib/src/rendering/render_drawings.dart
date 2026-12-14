import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../core/axis_calculator.dart';
import '../core/chart_coordinates.dart';
import '../drawing/chart_draw_controller.dart';
import '../drawing/drawing_builder_controller.dart';
import '../drawing/drawing_models.dart';
import '../drawing/drawing_types.dart';
import '../drawing/painters/drawing_paint_utils.dart';
import '../drawing/painters/elliot_wave_painter.dart';
import '../drawing/painters/fib_and_gann_painter.dart';
import '../drawing/painters/line_and_channel_painter.dart';
import '../drawing/painters/range_position_vwap_painter.dart';
import '../drawing/painters/shapes_and_annotations_painter.dart';
import '../models/chart_type.dart';
import '../models/chart_theme.dart';
import '../rendering/render_base_chart.dart';
import '../utils/text_painter_cache.dart';

/// Isolated [LeafRenderObjectWidget] painting persisted drawings, selection
/// handles, active placement previews, and magnet snap indicators.
class CandleChartDrawingsOverlay extends LeafRenderObjectWidget {
  /// Creates a [CandleChartDrawingsOverlay].
  const CandleChartDrawingsOverlay({
    super.key,
    required this.chartController,
    required this.drawController,
    this.builderController,
    required this.theme,
    required this.detailsProvider,
  });

  /// Chart controller (repaints drawings when pan/zoom changes).
  final CandleChartController chartController;

  /// Persisted drawings controller.
  final ChartDrawController drawController;

  /// Optional interactive placement builder controller.
  final ChartDrawingBuilderController? builderController;

  /// Visual theme tokens.
  final FintechChartTheme theme;

  /// Supplies latest [CandleChartRenderDetails] from the chart layer.
  final CandleChartRenderDetails? Function() detailsProvider;

  @override
  DrawingsRenderObject createRenderObject(BuildContext context) {
    return DrawingsRenderObject(
      chartController: chartController,
      drawController: drawController,
      builderController: builderController,
      theme: theme,
      detailsProvider: detailsProvider,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    DrawingsRenderObject renderObject,
  ) {
    renderObject
      ..chartController = chartController
      ..drawController = drawController
      ..builderController = builderController
      ..theme = theme
      ..detailsProvider = detailsProvider;
  }
}

/// Dedicated [RenderBox] dispatching all 37 drawing tool types to their
/// specialized modular painters.
///
/// [hitTestSelf] always returns `false` so pointer/gesture dispatch flows
/// consistently through `FintechCandleChart`.
class DrawingsRenderObject extends RenderBox {
  /// Creates a [DrawingsRenderObject].
  DrawingsRenderObject({
    required this._chartController,
    required this._drawController,
    required this._builderController,
    required this._theme,
    required this.detailsProvider,
  });

  CandleChartController _chartController;
  ChartDrawController _drawController;
  ChartDrawingBuilderController? _builderController;
  FintechChartTheme _theme;

  /// Supplies current chart geometry.
  CandleChartRenderDetails? Function() detailsProvider;

  final ChartTextPainterCache _textCache = ChartTextPainterCache(
    maxEntries: 96,
  );

  ui.Picture? _drawingsPicture;
  bool _drawingsDirty = true;
  Rect? _picPlotRect;
  double? _picRightBarIndex;
  double? _picBarSpacing;
  double? _picMinPrice;
  double? _picMaxPrice;
  PriceScaleMode? _picScaleMode;
  bool? _picInvertedScale;
  int? _picCandleCount;

  void _disposeDrawingsPicture() {
    _drawingsPicture?.dispose();
    _drawingsPicture = null;
    _drawingsDirty = true;
  }

  void _onDrawingsChanged() {
    _drawingsDirty = true;
    markNeedsPaint();
  }

  void _onChartChanged() {
    if (_drawController.hideAll ||
        (_drawController.drawings.isEmpty &&
            !(_builderController?.isBuilding ?? false))) {
      return;
    }
    markNeedsPaint();
  }

  /// Chart controller.
  CandleChartController get chartController => _chartController;
  set chartController(CandleChartController value) {
    if (identical(_chartController, value)) return;
    if (attached) _chartController.removeListener(_onChartChanged);
    _chartController = value;
    if (attached) _chartController.addListener(_onChartChanged);
    markNeedsPaint();
  }

  /// Drawing state controller.
  ChartDrawController get drawController => _drawController;
  set drawController(ChartDrawController value) {
    if (identical(_drawController, value)) return;
    if (attached) _drawController.removeListener(_onDrawingsChanged);
    _drawController = value;
    if (attached) _drawController.addListener(_onDrawingsChanged);
    _drawingsDirty = true;
    markNeedsPaint();
  }

  /// Interactive builder controller.
  ChartDrawingBuilderController? get builderController => _builderController;
  set builderController(ChartDrawingBuilderController? value) {
    if (identical(_builderController, value)) return;
    if (attached) _builderController?.removeListener(markNeedsPaint);
    _builderController = value;
    if (attached) _builderController?.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  /// Active theme.
  FintechChartTheme get theme => _theme;
  set theme(FintechChartTheme value) {
    if (_theme == value) return;
    _theme = value;
    _drawingsDirty = true;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _chartController.addListener(_onChartChanged);
    _drawController.addListener(_onDrawingsChanged);
    _builderController?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _chartController.removeListener(_onChartChanged);
    _drawController.removeListener(_onDrawingsChanged);
    _builderController?.removeListener(markNeedsPaint);
    _disposeDrawingsPicture();
    super.detach();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
  }

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;
    final details = detailsProvider();
    if (details == null) return;

    final mapper = details.mapper;
    _drawController.checkVisiblePagination(mapper);

    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.clipRect(details.plotRect);

    final decimalPlaces = _chartController.config.decimalPlaces;

    if (!_drawController.hideAll && _drawController.drawings.isNotEmpty) {
      final vp = details.viewport;
      final hasLiveVwap = _drawController.drawings.any(
        (d) => !d.isHidden && d.type == DrawingType.anchoredVwap,
      );
      final candleLen = mapper.candles.length;
      final bool cacheValid =
          !_drawingsDirty &&
          !hasLiveVwap &&
          _drawingsPicture != null &&
          _picPlotRect == details.plotRect &&
          _picRightBarIndex == vp.rightBarIndex &&
          _picBarSpacing == vp.barSpacing &&
          _picMinPrice == vp.minPrice &&
          _picMaxPrice == vp.maxPrice &&
          _picScaleMode == vp.scaleMode &&
          _picInvertedScale == vp.invertedScale &&
          _picCandleCount == candleLen;

      if (cacheValid) {
        canvas.drawPicture(_drawingsPicture!);
      } else {
        final recorder = ui.PictureRecorder();
        final picCanvas = Canvas(recorder);
        for (final drawing in _drawController.drawings) {
          if (drawing.isHidden) continue;
          if (!_isDrawingVisibleInPlot(drawing, details.plotRect, mapper)) {
            continue;
          }
          final isSelected = drawing.id == _drawController.selectedDrawingId;
          final isHovered = drawing.id == _drawController.hoveredDrawingId;
          _paintDrawing(
            canvas: picCanvas,
            plotRect: details.plotRect,
            mapper: mapper,
            drawing: drawing,
            showHandles: isSelected || isHovered,
            isSelected: isSelected,
            decimalPlaces: decimalPlaces,
          );
        }
        _drawingsPicture?.dispose();
        _drawingsPicture = recorder.endRecording();
        _drawingsDirty = false;
        _picPlotRect = details.plotRect;
        _picRightBarIndex = vp.rightBarIndex;
        _picBarSpacing = vp.barSpacing;
        _picMinPrice = vp.minPrice;
        _picMaxPrice = vp.maxPrice;
        _picScaleMode = vp.scaleMode;
        _picInvertedScale = vp.invertedScale;
        _picCandleCount = candleLen;
        canvas.drawPicture(_drawingsPicture!);
      }
    } else {
      _disposeDrawingsPicture();
    }

    final builder = _builderController;
    if (builder != null && builder.isBuilding) {
      final preview = builder.buildPreviewDrawing();
      if (preview != null) {
        _paintDrawing(
          canvas: canvas,
          plotRect: details.plotRect,
          mapper: mapper,
          drawing: preview,
          showHandles: true,
          isSelected: true,
          decimalPlaces: decimalPlaces,
        );
      }
      final snap = builder.previewResolution;
      if (snap != null && details.plotRect.contains(snap.screenOffset)) {
        _paintMagnetTarget(canvas, snap.screenOffset, snap.didSnap);
      }
    }

    canvas.restore();

    final selected = _drawController.selectedDrawing;
    if (selected != null && !selected.isHidden && !_drawController.hideAll) {
      canvas.save();
      canvas.translate(offset.dx, offset.dy);
      _paintSelectedAxisHighlights(canvas, details, selected, decimalPlaces);
      canvas.restore();
    }
  }

  void _paintSelectedAxisHighlights(
    Canvas canvas,
    CandleChartRenderDetails details,
    ChartDrawingData drawing,
    int decimalPlaces,
  ) {
    final vp = details.viewport;
    final mapper = details.mapper;
    final yAxis = details.yAxisRect;
    final xAxis = details.xAxisRect;
    final accent = drawing.style.color;
    final pillStyle = _theme.crosshairPillTextStyle.copyWith(fontSize: 10);
    final utcOffsetMs =
        (_chartController.marketHours?.utcOffsetMinutes ?? 0) * 60000;

    // Show up to first 3 anchors cleanly on X/Y axes (avoids clutter on Brush).
    final maxAnchors = drawing.anchors.length > 3 ? 2 : drawing.anchors.length;
    for (var i = 0; i < maxAnchors; i++) {
      final anchor = drawing.anchors[i];
      if (yAxis.width > 0 && yAxis.height > 0) {
        final y = vp.yForPrice(anchor.price);
        if (y.isFinite && y >= yAxis.top && y <= yAxis.bottom) {
          DrawingPaintUtils.drawLabelBadge(
            canvas: canvas,
            textCache: _textCache,
            text: AxisTickCalculator.formatPrice(
              anchor.price,
              decimalPlaces: decimalPlaces,
            ),
            anchor: Offset(yAxis.center.dx, y),
            textStyle: pillStyle,
            backgroundColor: _theme.crosshairPillColor,
            borderColor: accent,
            clampInsideBounds: yAxis,
          );
        }
      }
      if (xAxis.width > 0 && xAxis.height > 0) {
        final x = mapper.xOffsetByTime(anchor.timestampMs);
        if (x.isFinite && x >= xAxis.left && x <= xAxis.right) {
          final local = DateTime.fromMillisecondsSinceEpoch(
            anchor.timestampMs + utcOffsetMs,
            isUtc: true,
          );
          DrawingPaintUtils.drawLabelBadge(
            canvas: canvas,
            textCache: _textCache,
            text: AxisTickCalculator.formatTimestamp(
              local: local,
              timeframe: mapper.timeframe,
              isDayBoundary: false,
            ),
            anchor: Offset(x, xAxis.center.dy),
            textStyle: pillStyle,
            backgroundColor: _theme.crosshairPillColor,
            borderColor: accent,
            clampInsideBounds: xAxis,
          );
        }
      }
    }
  }

  static bool _isDrawingVisibleInPlot(
    ChartDrawingData drawing,
    Rect plotRect,
    ChartCoordinateMapper mapper,
  ) {
    if (drawing.anchors.isEmpty) return false;

    // Unbounded / infinitely extending tools may intersect the plot even when
    // their anchors lie completely off-screen.
    switch (drawing.type) {
      case DrawingType.horizontalLine:
      case DrawingType.horizontalRay:
      case DrawingType.verticalLine:
      case DrawingType.extendedLine:
      case DrawingType.ray:
      case DrawingType.parallelChannel:
      case DrawingType.fibonacciRetracement:
      case DrawingType.fibonacciExtension:
      case DrawingType.gannFan:
      case DrawingType.anchoredVwap:
      case DrawingType.anchorText:
        return true;
      case DrawingType.trendline:
        if ((drawing.properties['extendLeft'] as bool? ?? false) ||
            (drawing.properties['extendRight'] as bool? ?? false)) {
          return true;
        }
      default:
        break;
    }

    var minX = double.infinity;
    var maxX = -double.infinity;
    var minY = double.infinity;
    var maxY = -double.infinity;
    final vp = mapper.viewport;
    for (final a in drawing.anchors) {
      final x = mapper.xOffsetByTime(a.timestampMs);
      final y = vp.yForPrice(a.price);
      if (!x.isFinite || !y.isFinite) continue;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    if (!minX.isFinite || !maxX.isFinite) return false;
    final bounds = Rect.fromLTRB(minX, minY, maxX, maxY).inflate(72.0);
    return bounds.overlaps(plotRect);
  }

  void _paintDrawing({
    required Canvas canvas,
    required Rect plotRect,
    required ChartCoordinateMapper mapper,
    required ChartDrawingData drawing,
    required bool showHandles,
    required bool isSelected,
    required int decimalPlaces,
  }) {
    paintSingleDrawing(
      canvas: canvas,
      plotRect: plotRect,
      mapper: mapper,
      drawing: drawing,
      theme: theme,
      textCache: _textCache,
      showHandles: showHandles,
      isSelected: isSelected,
      decimalPlaces: decimalPlaces,
    );
  }

  /// Paints a single [drawing] onto [canvas] using shared modular painters.
  static void paintSingleDrawing({
    required Canvas canvas,
    required Rect plotRect,
    required ChartCoordinateMapper mapper,
    required ChartDrawingData drawing,
    required FintechChartTheme theme,
    required ChartTextPainterCache textCache,
    bool showHandles = false,
    bool isSelected = false,
    int decimalPlaces = 2,
  }) {
    if (drawing.anchors.isEmpty) return;
    final pts = DrawingBarCoordinates.toScreenOffsets(drawing.anchors, mapper);

    final strokePaint = Paint()
      ..color = drawing.style.color
      ..strokeWidth = drawing.style.strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = drawing.style.fillColor
      ..style = PaintingStyle.fill;

    switch (drawing.type.group) {
      case DrawingToolGroup.cursors:
        return;

      case DrawingToolGroup.lines:
        LineAndChannelPainter.paint(
          canvas: canvas,
          plotRect: plotRect,
          mapper: mapper,
          drawing: drawing,
          pts: pts,
          strokePaint: strokePaint,
          fillPaint: fillPaint,
          theme: theme,
          textCache: textCache,
          decimalPlaces: decimalPlaces,
        );

      case DrawingToolGroup.fibAndGann:
        FibAndGannPainter.paint(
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

      case DrawingToolGroup.elliotWaves:
        ElliotWavePainter.paint(
          canvas: canvas,
          plotRect: plotRect,
          drawing: drawing,
          pts: pts,
          strokePaint: strokePaint,
          theme: theme,
          textCache: textCache,
        );

      case DrawingToolGroup.shapes || DrawingToolGroup.annotations:
        ShapesAndAnnotationsPainter.paint(
          canvas: canvas,
          plotRect: plotRect,
          drawing: drawing,
          pts: pts,
          strokePaint: strokePaint,
          fillPaint: fillPaint,
          theme: theme,
          textCache: textCache,
        );

      case DrawingToolGroup.measurementAndTrading:
        RangePositionVwapPainter.paint(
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
    }

    if (showHandles) {
      _paintHandlesStatic(
        canvas,
        pts,
        drawing.style.color,
        theme.backgroundColor,
        isSelected,
      );
    }
  }

  static void _paintHandlesStatic(
    Canvas canvas,
    List<Offset> pts,
    Color strokeColor,
    Color innerColor,
    bool isSelected,
  ) {
    final outer = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.fill;
    final inner = Paint()
      ..color = innerColor
      ..style = PaintingStyle.fill;
    final radius = isSelected ? 5.5 : 4.0;
    for (final p in pts) {
      canvas.drawCircle(p, radius, outer);
      canvas.drawCircle(p, radius - 2.0, inner);
    }
  }

  void _paintMagnetTarget(Canvas canvas, Offset pos, bool snapped) {
    final ring = Paint()
      ..color = snapped ? theme.ltpLineColor : theme.crosshairLineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = snapped ? 2.0 : 1.0;
    canvas.drawCircle(pos, snapped ? 7.0 : 5.0, ring);
  }

  @override
  void dispose() {
    _disposeDrawingsPicture();
    _textCache.clear();
    super.dispose();
  }
}
