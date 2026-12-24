import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../controllers/crosshair_controller.dart';
import '../core/axis_calculator.dart';
import '../core/candle_pixel_grid.dart';
import '../core/chart_coordinates.dart';
import '../indicators/indicator_controller.dart';
import '../indicators/indicator_models.dart';
import '../models/candle.dart';
import '../models/chart_theme.dart';
import '../rendering/render_base_chart.dart';
import '../rendering/render_crosshair.dart';
import '../utils/canvas_wrapper.dart';
import '../utils/text_painter_cache.dart';
import '../widgets/chart_pointer_listener.dart';
import '../widgets/live_readout.dart';

/// Shared viewport-culled painter for [IndicatorOutput] clouds, levels, lines,
/// histograms, and dots.
abstract final class IndicatorSeriesRenderer {
  /// Paints [output] inside [plotRect] using [viewport] and [visibleRange].
  static void paint({
    required Canvas canvas,
    required Rect plotRect,
    required ChartViewport viewport,
    required List<Candle> candles,
    required VisibleBarRange? visibleRange,
    required IndicatorOutput output,
    required CandlePixelLayout layout,
    required FintechChartTheme theme,
    required ChartTextPainterCache textCache,
    int decimalPlaces = 2,
  }) {
    // 1. Horizontal reference levels
    for (final lvl in output.levels) {
      final y = CandlePixelGrid.snapToPixelCenter(
        viewport.yForPrice(lvl.value),
        layout.devicePixelRatio,
      );
      if (y < plotRect.top - 2 || y > plotRect.bottom + 2) continue;
      final paint = Paint()
        ..color = lvl.color
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke;
      if (lvl.dashed) {
        canvas.drawDashedLineViewportAware(
          p1: Offset(plotRect.left, y),
          p2: Offset(plotRect.right, y),
          viewport: plotRect,
          paint: paint,
          dashLength: 4.0,
          gapLength: 4.0,
        );
      } else {
        canvas.drawLine(
          Offset(plotRect.left, y),
          Offset(plotRect.right, y),
          paint,
        );
      }
      if (lvl.label != null && lvl.label!.isNotEmpty) {
        final tp = textCache.obtain(
          lvl.label!,
          theme.axisTextStyle.copyWith(color: lvl.color, fontSize: 10),
        );
        tp.paint(canvas, Offset(plotRect.left + 4, y - tp.height - 1));
      }
    }

    if (visibleRange == null || candles.isEmpty) return;

    final startIdx = math.max(0, visibleRange.firstIndex - 1);
    final endIdx = math.min(candles.length - 1, visibleRange.lastIndex + 1);
    if (startIdx > endIdx) return;

    // 2. Shaded cloud bands
    for (final band in output.bands) {
      if (band.upperSeriesIndex >= output.series.length ||
          band.lowerSeriesIndex >= output.series.length) {
        continue;
      }
      final upper = output.series[band.upperSeriesIndex].values;
      final lower = output.series[band.lowerSeriesIndex].values;
      _paintCloudBand(
        canvas: canvas,
        viewport: viewport,
        upper: upper,
        lower: lower,
        startIdx: startIdx,
        endIdx: endIdx,
        band: band,
      );
    }

    // 3. Individual series
    for (final series in output.series) {
      _paintSeries(
        canvas: canvas,
        plotRect: plotRect,
        viewport: viewport,
        candles: candles,
        series: series,
        startIdx: startIdx,
        endIdx: endIdx,
        layout: layout,
      );
    }
  }

  static void _paintCloudBand({
    required Canvas canvas,
    required ChartViewport viewport,
    required List<double?> upper,
    required List<double?> lower,
    required int startIdx,
    required int endIdx,
    required IndicatorCloudBand band,
  }) {
    final bullBandPaint = Paint()
      ..color = band.fillColor
      ..style = PaintingStyle.fill;
    final bearBandPaint = band.bearishFillColor != null
        ? (Paint()
            ..color = band.bearishFillColor!
            ..style = PaintingStyle.fill)
        : bullBandPaint;

    var segStart = -1;
    for (var i = startIdx; i <= endIdx + 1; i++) {
      final valid =
          i <= endIdx &&
          i < upper.length &&
          i < lower.length &&
          upper[i] != null &&
          lower[i] != null;
      if (valid && segStart < 0) {
        segStart = i;
      } else if (!valid && segStart >= 0) {
        final segEnd = i - 1;
        if (segEnd > segStart) {
          if (band.bearishFillColor == null &&
              _staysAbove(upper, lower, segStart, segEnd)) {
            // Ready-made triangles: filling a large path costs far more. The
            // band's own lines cover the edges, which are not anti-aliased.
            final points = Float32List((segEnd - segStart + 1) * 4);
            var k = 0;
            for (var j = segStart; j <= segEnd; j++) {
              final x = viewport.xForBarIndex(j.toDouble());
              points[k++] = x;
              points[k++] = viewport.yForPrice(upper[j]!);
              points[k++] = x;
              points[k++] = viewport.yForPrice(lower[j]!);
            }
            final vertices = ui.Vertices.raw(
              ui.VertexMode.triangleStrip,
              points,
            );
            canvas.drawVertices(vertices, BlendMode.srcOver, bullBandPaint);
            vertices.dispose();
          } else if (band.bearishFillColor == null) {
            final path = Path();
            for (var j = segStart; j <= segEnd; j++) {
              final x = viewport.xForBarIndex(j.toDouble());
              final y = viewport.yForPrice(upper[j]!);
              if (j == segStart) {
                path.moveTo(x, y);
              } else {
                path.lineTo(x, y);
              }
            }
            for (var j = segEnd; j >= segStart; j--) {
              path.lineTo(
                viewport.xForBarIndex(j.toDouble()),
                viewport.yForPrice(lower[j]!),
              );
            }
            path.close();
            canvas.drawPath(path, bullBandPaint);
          } else {
            // Batch bullish/bearish quads into 2 Paths when clouds can cross (Ichimoku).
            final bullCloudPath = Path();
            final bearCloudPath = Path();
            var hasBull = false;
            var hasBear = false;
            for (var j = segStart + 1; j <= segEnd; j++) {
              final x0 = viewport.xForBarIndex((j - 1).toDouble());
              final x1 = viewport.xForBarIndex(j.toDouble());
              final u0 = viewport.yForPrice(upper[j - 1]!);
              final u1 = viewport.yForPrice(upper[j]!);
              final l0 = viewport.yForPrice(lower[j - 1]!);
              final l1 = viewport.yForPrice(lower[j]!);
              final isBull = upper[j]! >= lower[j]!;
              final target = isBull ? bullCloudPath : bearCloudPath;
              target
                ..moveTo(x0, u0)
                ..lineTo(x1, u1)
                ..lineTo(x1, l1)
                ..lineTo(x0, l0)
                ..close();
              if (isBull) {
                hasBull = true;
              } else {
                hasBear = true;
              }
            }
            if (hasBull) canvas.drawPath(bullCloudPath, bullBandPaint);
            if (hasBear) canvas.drawPath(bearCloudPath, bearBandPaint);
          }
        }
        segStart = -1;
      }
    }
  }

  /// Whether [upper] never drops below [lower] between the two bars. Where
  /// they cross, triangles would overlap and shade twice.
  static bool _staysAbove(
    List<double?> upper,
    List<double?> lower,
    int first,
    int last,
  ) {
    for (var i = first; i <= last; i++) {
      if (upper[i]! < lower[i]!) return false;
    }
    return true;
  }

  static void _paintSeries({
    required Canvas canvas,
    required Rect plotRect,
    required ChartViewport viewport,
    required List<Candle> candles,
    required IndicatorPlotSeries series,
    required int startIdx,
    required int endIdx,
    required CandlePixelLayout layout,
  }) {
    final values = series.values;
    final dpr = layout.devicePixelRatio;
    final subPixel = viewport.barSpacing * dpr < 1.5 && endIdx - startIdx > 4;

    switch (series.style) {
      case IndicatorPlotStyle.line || IndicatorPlotStyle.stepLine:
        final paint = Paint()
          ..color = series.color
          ..strokeWidth = series.strokeWidth
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;

        final stepped = series.style == IndicatorPlotStyle.stepLine;
        Path? path;
        if (subPixel && !stepped) {
          int? curCol;
          var colMinV = double.infinity;
          var colMaxV = -double.infinity;
          var colLastV = 0.0;

          void flushCol() {
            if (curCol == null) return;
            final x = curCol / dpr;
            final yLast = viewport.yForPrice(colLastV);
            if (path == null) {
              path = Path()..moveTo(x, yLast);
            } else {
              final yMin = viewport.yForPrice(colMinV);
              final yMax = viewport.yForPrice(colMaxV);
              if ((yMin - yMax).abs() > 0.5) {
                path!
                  ..lineTo(x, yMin)
                  ..lineTo(x, yMax);
              }
              path!.lineTo(x, yLast);
            }
          }

          for (var i = startIdx; i <= endIdx && i < values.length; i++) {
            final v = values[i];
            if (v == null || !v.isFinite) {
              flushCol();
              curCol = null;
              if (path != null) {
                canvas.drawPath(path!, paint);
                path = null;
              }
              continue;
            }
            final col = (viewport.xForBarIndex(i.toDouble()) * dpr).floor();
            if (curCol != col) {
              flushCol();
              curCol = col;
              colMinV = v;
              colMaxV = v;
              colLastV = v;
            } else {
              if (v < colMinV) colMinV = v;
              if (v > colMaxV) colMaxV = v;
              colLastV = v;
            }
          }
          flushCol();
          if (path != null) {
            canvas.drawPath(path!, paint);
          }
        } else {
          double? prevY;
          for (var i = startIdx; i <= endIdx && i < values.length; i++) {
            final v = values[i];
            if (v == null || !v.isFinite) {
              if (path != null) {
                canvas.drawPath(path, paint);
                path = null;
              }
              prevY = null;
              continue;
            }
            final x = viewport.xForBarIndex(i.toDouble());
            final y = viewport.yForPrice(v);
            if (path == null) {
              path = Path()..moveTo(x, y);
            } else {
              if (stepped && prevY != null) {
                path.lineTo(x, prevY);
              }
              path.lineTo(x, y);
            }
            prevY = y;
          }
          if (path != null) {
            canvas.drawPath(path, paint);
          }
        }

      case IndicatorPlotStyle.dots:
        final paint = Paint()
          ..color = series.color
          ..style = PaintingStyle.fill;
        final radius = math.max(1.5, series.strokeWidth * 0.8);
        int? lastCol;
        for (var i = startIdx; i <= endIdx && i < values.length; i++) {
          final v = values[i];
          if (v == null || !v.isFinite) continue;
          if (subPixel) {
            final col = (viewport.xForBarIndex(i.toDouble()) * dpr).floor();
            if (col == lastCol) continue;
            lastCol = col;
          }
          canvas.drawCircle(
            Offset(viewport.xForBarIndex(i.toDouble()), viewport.yForPrice(v)),
            radius,
            paint,
          );
        }

      case IndicatorPlotStyle.histogram:
        final baseVal = (0.0)
            .clamp(viewport.minPrice, viewport.maxPrice)
            .toDouble();
        final baseY = viewport.yForPrice(baseVal);
        final halfW = math.max(0.5 / dpr, layout.candleWidth * 0.5);
        final posPaint = Paint()..color = series.color.withValues(alpha: 0.78);
        final negPaint = Paint()
          ..color = (series.negativeColor ?? series.color).withValues(
            alpha: 0.78,
          );

        final posPath = Path();
        final negPath = Path();
        var posCount = 0;
        var negCount = 0;

        if (subPixel) {
          int? curCol;
          var bestV = 0.0;
          var bestAbs = -1.0;
          var bestPos = true;

          void flushHistCol() {
            if (curCol == null || bestAbs < 0) return;
            final cx = curCol / dpr;
            final y = viewport.yForPrice(bestV);
            final rect = Rect.fromLTRB(
              cx - halfW,
              math.min(y, baseY),
              cx + halfW,
              math.max(y, baseY),
            );
            if (bestPos) {
              posPath.addRect(rect);
              posCount++;
            } else {
              negPath.addRect(rect);
              negCount++;
            }
          }

          for (var i = startIdx; i <= endIdx && i < values.length; i++) {
            final v = values[i];
            if (v == null || !v.isFinite) continue;
            final col = (viewport.xForBarIndex(i.toDouble()) * dpr).floor();
            final isPositive = series.id == 'volume'
                ? (i < candles.length ? candles[i].isBullish : true)
                : v >= 0.0;
            final mag = v.abs();
            if (curCol != col) {
              flushHistCol();
              curCol = col;
              bestV = v;
              bestAbs = mag;
              bestPos = isPositive;
            } else if (mag >= bestAbs) {
              bestV = v;
              bestAbs = mag;
              bestPos = isPositive;
            }
          }
          flushHistCol();
        } else {
          for (var i = startIdx; i <= endIdx && i < values.length; i++) {
            final v = values[i];
            if (v == null || !v.isFinite) continue;
            final cx = viewport.xForBarIndex(i.toDouble());
            final y = viewport.yForPrice(v);
            final isPositive = series.id == 'volume'
                ? (i < candles.length ? candles[i].isBullish : true)
                : v >= 0.0;
            final rect = Rect.fromLTRB(
              cx - halfW,
              math.min(y, baseY),
              cx + halfW,
              math.max(y, baseY),
            );
            if (isPositive) {
              posPath.addRect(rect);
              posCount++;
            } else {
              negPath.addRect(rect);
              negCount++;
            }
          }
        }

        if (posCount > 0) canvas.drawPath(posPath, posPaint);
        if (negCount > 0) canvas.drawPath(negPath, negPaint);
    }
  }
}

/// Overlay layer rendering all visible [IndicatorPlacement.overlay] indicators
/// on the main candlestick chart.
class MainChartIndicatorsOverlay extends LeafRenderObjectWidget {
  /// Creates a [MainChartIndicatorsOverlay].
  const MainChartIndicatorsOverlay({
    super.key,
    required this.chartController,
    required this.indicatorController,
    required this.theme,
    required this.detailsProvider,
  });

  /// Chart controller (repaints on pan/zoom/candles).
  final CandleChartController chartController;

  /// Indicator controller.
  final IndicatorController indicatorController;

  /// Visual theme tokens.
  final FintechChartTheme theme;

  /// Supplies latest [CandleChartRenderDetails].
  final CandleChartRenderDetails? Function() detailsProvider;

  @override
  MainIndicatorsRenderObject createRenderObject(BuildContext context) {
    return MainIndicatorsRenderObject(
      chartController: chartController,
      indicatorController: indicatorController,
      theme: theme,
      detailsProvider: detailsProvider,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    MainIndicatorsRenderObject renderObject,
  ) {
    renderObject
      ..chartController = chartController
      ..indicatorController = indicatorController
      ..theme = theme
      ..detailsProvider = detailsProvider;
  }
}

/// Dedicated [RenderBox] for main-chart overlay indicators.
class MainIndicatorsRenderObject extends RenderBox {
  /// Creates a [MainIndicatorsRenderObject].
  MainIndicatorsRenderObject({
    required this._chartController,
    required this._indicatorController,
    required this._theme,
    required this.detailsProvider,
  });

  CandleChartController _chartController;
  IndicatorController _indicatorController;
  FintechChartTheme _theme;

  /// Supplies current chart geometry.
  CandleChartRenderDetails? Function() detailsProvider;

  final ChartTextPainterCache _textCache = ChartTextPainterCache(
    maxEntries: 64,
  );

  CandleChartController get chartController => _chartController;
  set chartController(CandleChartController value) {
    if (identical(_chartController, value)) return;
    if (attached) _chartController.removeListener(markNeedsPaint);
    _chartController = value;
    if (attached) _chartController.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  IndicatorController get indicatorController => _indicatorController;
  set indicatorController(IndicatorController value) {
    if (identical(_indicatorController, value)) return;
    if (attached) _indicatorController.removeListener(markNeedsPaint);
    _indicatorController = value;
    if (attached) _indicatorController.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  FintechChartTheme get theme => _theme;
  set theme(FintechChartTheme value) {
    if (_theme == value) return;
    _theme = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _chartController.addListener(markNeedsPaint);
    _indicatorController.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _chartController.removeListener(markNeedsPaint);
    _indicatorController.removeListener(markNeedsPaint);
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

    final overlays = _indicatorController.overlayOutputs;
    if (overlays.isEmpty) return;

    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.clipRect(details.plotRect);

    final visibleRange = details.mapper.visibleBarRange();
    for (final out in overlays) {
      IndicatorSeriesRenderer.paint(
        canvas: canvas,
        plotRect: details.plotRect,
        viewport: details.viewport,
        candles: details.mapper.candles,
        visibleRange: visibleRange,
        output: out,
        layout: details.pixelLayout,
        theme: _theme,
        textCache: _textCache,
        decimalPlaces: _chartController.config.decimalPlaces,
      );
    }

    canvas.restore();
  }

  @override
  void dispose() {
    _textCache.clear();
    super.dispose();
  }
}

/// Interactive sub-chart pane rendering an [IndicatorPlacement.subchart]
/// indicator synchronized horizontally and via crosshair with the main chart.
class SubChartIndicatorPane extends StatefulWidget {
  /// Creates a [SubChartIndicatorPane].
  const SubChartIndicatorPane({
    super.key,
    required this.chartController,
    required this.indicatorController,
    required this.indicatorId,
    this.crosshairSyncController,
    this.theme,
  });

  /// Main chart controller supplying shared X scroll/zoom & candle series.
  final CandleChartController chartController;

  /// Indicator controller supplying computed series.
  final IndicatorController indicatorController;

  /// ID of the sub-chart indicator rendered by this pane.
  final String indicatorId;

  /// Optional crosshair sync coordinator shared with the main chart.
  final CrosshairSyncController? crosshairSyncController;

  /// Visual theme tokens.
  final FintechChartTheme? theme;

  @override
  State<SubChartIndicatorPane> createState() => _SubChartIndicatorPaneState();
}

class _SubChartIndicatorPaneState extends State<SubChartIndicatorPane> {
  final GlobalKey _renderKey = GlobalKey();
  final CrossHairController _crossHair = CrossHairController();
  final Object _syncOwner = Object();
  bool _applyingExternalSync = false;
  bool _hoveringPane = false;
  bool _hoveringLegend = false;

  _SubChartRenderObject? get _renderObject =>
      _renderKey.currentContext?.findRenderObject() as _SubChartRenderObject?;

  @override
  void initState() {
    super.initState();
    _crossHair.addListener(_onLocalCrossHairChanged);
    widget.crosshairSyncController?.addListener(_onSyncChanged);
  }

  @override
  void didUpdateWidget(covariant SubChartIndicatorPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(
      oldWidget.crosshairSyncController,
      widget.crosshairSyncController,
    )) {
      oldWidget.crosshairSyncController?.removeListener(_onSyncChanged);
      widget.crosshairSyncController?.addListener(_onSyncChanged);
    }
  }

  @override
  void dispose() {
    widget.crosshairSyncController?.removeListener(_onSyncChanged);
    _crossHair.removeListener(_onLocalCrossHairChanged);
    _crossHair.dispose();
    super.dispose();
  }

  void _onLocalCrossHairChanged() {
    final sync = widget.crosshairSyncController;
    if (sync == null || _applyingExternalSync) return;
    final st = _crossHair.state;
    if (st.isActive) {
      sync.publish(owner: _syncOwner, timestampMs: st.snappedTimeMs);
    } else {
      sync.clear(owner: _syncOwner);
    }
  }

  void _onSyncChanged() {
    final sync = widget.crosshairSyncController;
    if (sync == null || identical(sync.activeDriver, _syncOwner)) return;
    final details = _renderObject?.lastDetails;
    if (details == null) return;

    _applyingExternalSync = true;
    try {
      if (sync.isActive && sync.timestampMs != null) {
        _crossHair.updateFromSyncedTimestamp(
          timestampMs: sync.timestampMs!,
          details: details,
        );
      } else {
        _crossHair.hide();
      }
    } finally {
      _applyingExternalSync = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveTheme = widget.theme ?? FintechChartTheme.dark();
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final textColor = effectiveTheme.surfaceTextColor;
    final labelColor =
        effectiveTheme.axisTextStyle.color ?? const Color(0xFF94A3B8);

    // Keep heavy canvas & crosshair layers outside ListenableBuilder so live ticks
    // repaint RenderObjects directly without rebuilding widget subtrees.
    return MouseRegion(
      onEnter: (_) => setState(() => _hoveringPane = true),
      onExit: (_) => setState(() {
        _hoveringPane = false;
        _hoveringLegend = false;
      }),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          ChartPointerListener(
            onChartPointerEvent: (ChartPointerEvent event) {
              final details = _renderObject?.lastDetails;
              if (details == null) return;
              if (event is ChartPointerHoverEvent) {
                _crossHair.updateFromLocalPosition(
                  event.localPosition,
                  details,
                );
              } else if (event is ChartPointerExitEvent) {
                _crossHair.hide();
              } else if (event is ChartPointerScrollEvent) {
                final factor = event.scrollDelta.dy < 0 ? 1.1 : 0.9;
                widget.chartController.zoomX(
                  factor,
                  plotRect: details.plotRect,
                  focalX: event.localPosition.dx,
                );
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (DragUpdateDetails d) {
                final plotW =
                    _renderObject?.lastDetails?.plotRect.width ?? 400.0;
                widget.chartController.scrollByPixels(
                  d.delta.dx,
                  plotWidth: plotW,
                );
              },
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  RepaintBoundary(
                    child: _SubChartLeaf(
                      key: _renderKey,
                      chartController: widget.chartController,
                      indicatorController: widget.indicatorController,
                      indicatorId: widget.indicatorId,
                      theme: effectiveTheme,
                      devicePixelRatio: dpr,
                    ),
                  ),
                  RepaintBoundary(
                    child: CrossHairOverlay(
                      controller: _crossHair,
                      theme: effectiveTheme,
                      devicePixelRatio: dpr,
                      detailsProvider: () => _renderObject?.lastDetails,
                      decimalPlaces:
                          widget.chartController.config.decimalPlaces,
                      utcOffsetMinutes:
                          widget
                              .chartController
                              .marketHours
                              ?.utcOffsetMinutes ??
                          0,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 4,
            left: 8,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => setState(() => _hoveringLegend = true),
              onExit: (_) => setState(() => _hoveringLegend = false),
              child: LiveReadoutBuilder(
                listenable: widget.indicatorController,
                structure: () => <Object?>[
                  widget.indicatorController
                      .outputFor(widget.indicatorId)
                      ?.title,
                ],
                builder: (BuildContext context) {
                  final output = widget.indicatorController.outputFor(
                    widget.indicatorId,
                  );
                  final title = output?.title ?? widget.indicatorId;
                  String? liveVal;
                  Color accentValColor = effectiveTheme.ltpLineColor;
                  if (output != null && output.series.isNotEmpty) {
                    for (final s in output.series) {
                      for (var i = s.values.length - 1; i >= 0; i--) {
                        final v = s.values[i];
                        if (v != null && v.isFinite) {
                          liveVal = v.toStringAsFixed(2);
                          accentValColor = s.color;
                          break;
                        }
                      }
                      if (liveVal != null) break;
                    }
                  }
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _hoveringLegend
                          ? effectiveTheme.surfaceBackgroundColor
                          : effectiveTheme.backgroundColor.withValues(
                              alpha: 0.65,
                            ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          title,
                          style: effectiveTheme.axisTextStyle.copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _hoveringLegend ? textColor : labelColor,
                          ),
                        ),
                        if (liveVal != null) ...<Widget>[
                          const SizedBox(width: 5),
                          Text(
                            liveVal,
                            style: effectiveTheme.axisTextStyle.copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: accentValColor,
                            ),
                          ),
                        ],
                        if (_hoveringLegend) ...<Widget>[
                          const SizedBox(width: 6),
                          GestureDetector(
                            key: ValueKey<String>(
                              'sub_hide_${widget.indicatorId}',
                            ),
                            onTap: () => widget.indicatorController
                                .toggleVisibility(widget.indicatorId),
                            child: Text(
                              'Hide',
                              style: TextStyle(
                                color: textColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            key: ValueKey<String>(
                              'sub_remove_${widget.indicatorId}',
                            ),
                            onTap: () => widget.indicatorController
                                .removeIndicator(widget.indicatorId),
                            child: Text(
                              '✕',
                              style: TextStyle(
                                color: effectiveTheme.bearishColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          if (_hoveringPane)
            Positioned(
              top: 4,
              right: widget.chartController.config.yAxisWidth + 8,
              child: ListenableBuilder(
                listenable: widget.indicatorController,
                builder: (BuildContext context, _) {
                  final subs = widget.indicatorController.subChartConfigs;
                  final subIdx = subs.indexWhere(
                    (c) => c.id == widget.indicatorId,
                  );
                  final canMoveUp = subIdx > 0;
                  final canMoveDown = subIdx >= 0 && subIdx < subs.length - 1;
                  if (!canMoveUp && !canMoveDown) {
                    return const SizedBox.shrink();
                  }
                  return Container(
                    key: ValueKey<String>('sub_reorder_${widget.indicatorId}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: effectiveTheme.surfaceBackgroundColor,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: effectiveTheme.axisBorderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        GestureDetector(
                          key: ValueKey<String>('sub_up_${widget.indicatorId}'),
                          onTap: canMoveUp
                              ? () => widget.indicatorController.moveSubChart(
                                  widget.indicatorId,
                                  -1,
                                )
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '↑',
                              style: TextStyle(
                                color: canMoveUp
                                    ? textColor
                                    : textColor.withValues(alpha: 0.3),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        GestureDetector(
                          key: ValueKey<String>(
                            'sub_down_${widget.indicatorId}',
                          ),
                          onTap: canMoveDown
                              ? () => widget.indicatorController.moveSubChart(
                                  widget.indicatorId,
                                  1,
                                )
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '↓',
                              style: TextStyle(
                                color: canMoveDown
                                    ? textColor
                                    : textColor.withValues(alpha: 0.3),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _SubChartLeaf extends LeafRenderObjectWidget {
  const _SubChartLeaf({
    super.key,
    required this.chartController,
    required this.indicatorController,
    required this.indicatorId,
    required this.theme,
    required this.devicePixelRatio,
  });

  final CandleChartController chartController;
  final IndicatorController indicatorController;
  final String indicatorId;
  final FintechChartTheme theme;
  final double devicePixelRatio;

  @override
  _SubChartRenderObject createRenderObject(BuildContext context) {
    return _SubChartRenderObject(
      chartController: chartController,
      indicatorController: indicatorController,
      indicatorId: indicatorId,
      theme: theme,
      devicePixelRatio: devicePixelRatio,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _SubChartRenderObject renderObject,
  ) {
    renderObject
      ..chartController = chartController
      ..indicatorController = indicatorController
      ..indicatorId = indicatorId
      ..theme = theme
      ..devicePixelRatio = devicePixelRatio;
  }
}

class _SubChartRenderObject extends RenderBox {
  _SubChartRenderObject({
    required this._chartController,
    required this._indicatorController,
    required this._indicatorId,
    required this._theme,
    required this._devicePixelRatio,
  });

  CandleChartController _chartController;
  IndicatorController _indicatorController;
  String _indicatorId;
  FintechChartTheme _theme;
  double _devicePixelRatio;

  final ChartTextPainterCache _textCache = ChartTextPainterCache(
    maxEntries: 96,
  );
  CandleChartRenderDetails? _lastDetails;

  CandleChartRenderDetails? get lastDetails => _lastDetails;

  set chartController(CandleChartController value) {
    if (identical(_chartController, value)) return;
    if (attached) _chartController.removeListener(markNeedsPaint);
    _chartController = value;
    if (attached) _chartController.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  set indicatorController(IndicatorController value) {
    if (identical(_indicatorController, value)) return;
    if (attached) _indicatorController.removeListener(markNeedsPaint);
    _indicatorController = value;
    if (attached) _indicatorController.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  set indicatorId(String value) {
    if (_indicatorId == value) return;
    _indicatorId = value;
    markNeedsPaint();
  }

  set theme(FintechChartTheme value) {
    if (_theme == value) return;
    _theme = value;
    markNeedsPaint();
  }

  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _chartController.addListener(markNeedsPaint);
    _indicatorController.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _chartController.removeListener(markNeedsPaint);
    _indicatorController.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;

    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);

    final cfg = _chartController.config;
    final plotRect = Rect.fromLTWH(
      0,
      0,
      math.max(1.0, size.width - cfg.yAxisWidth),
      math.max(1.0, size.height),
    );
    final yAxisRect = Rect.fromLTWH(
      plotRect.right,
      0,
      math.max(0.0, size.width - plotRect.right),
      plotRect.height,
    );

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = _theme.backgroundColor,
    );

    final output = _indicatorController.outputFor(_indicatorId);
    final candles = _chartController.displayCandles;

    final mainVp = _chartController.buildViewport(plotRect);
    final mainMapper = ChartCoordinateMapper(
      candles: candles,
      viewport: mainVp,
      timeframe: _chartController.timeframe,
      marketHours: _chartController.marketHours,
    );
    final visibleRange = mainMapper.visibleBarRange();

    final (minY, maxY) = _computeVisibleYBounds(output, visibleRange);
    final subVp = ChartViewport(
      plotRect: plotRect,
      rightBarIndex: mainVp.rightBarIndex,
      barSpacing: mainVp.barSpacing,
      minPrice: minY,
      maxPrice: maxY,
    );
    final subMapper = ChartCoordinateMapper(
      candles: candles,
      viewport: subVp,
      timeframe: _chartController.timeframe,
      marketHours: _chartController.marketHours,
    );

    final pixelLayout = CandlePixelGrid.computeLayout(
      barSpacing: subVp.barSpacing,
      devicePixelRatio: _devicePixelRatio,
    );

    final yTicks = AxisTickCalculator.computeYTicks(
      viewport: subVp,
      targetTickCount: 3,
      decimalPlaces: 2,
    );

    // Plot area
    canvas.save();
    canvas.clipRect(plotRect);

    if (cfg.showGrid) {
      final gp = Paint()
        ..color = _theme.gridColor
        ..strokeWidth = _theme.gridStrokeWidth;
      for (final t in yTicks) {
        final y = CandlePixelGrid.snapToPixelCenter(t.y, _devicePixelRatio);
        canvas.drawLine(
          Offset(plotRect.left, y),
          Offset(plotRect.right, y),
          gp,
        );
      }
    }

    if (output != null) {
      IndicatorSeriesRenderer.paint(
        canvas: canvas,
        plotRect: plotRect,
        viewport: subVp,
        candles: candles,
        visibleRange: visibleRange,
        output: output,
        layout: pixelLayout,
        theme: _theme,
        textCache: _textCache,
      );
    }

    canvas.restore();

    // Right Y-axis separator & ticks
    final borderX = CandlePixelGrid.snapToPixelCenter(
      plotRect.right,
      _devicePixelRatio,
    );
    canvas.drawLine(
      Offset(borderX, 0),
      Offset(borderX, size.height),
      Paint()
        ..color = _theme.axisBorderColor
        ..strokeWidth = 1.0,
    );

    canvas.save();
    canvas.clipRect(yAxisRect);
    for (final t in yTicks) {
      final tp = _textCache.obtain(t.label, _theme.axisTextStyle);
      final double textY = (t.y - tp.height * 0.5)
          .clamp(
            yAxisRect.top + 2.0,
            math.max(yAxisRect.top + 2.0, yAxisRect.bottom - tp.height - 2.0),
          )
          .toDouble();
      tp.paint(canvas, Offset(yAxisRect.left + 8.0, textY));
    }
    canvas.restore();

    canvas.restore();

    _lastDetails = CandleChartRenderDetails(
      size: size,
      plotRect: plotRect,
      yAxisRect: yAxisRect,
      xAxisRect: Rect.zero,
      viewport: subVp,
      mapper: subMapper,
      pixelLayout: pixelLayout,
    );
  }

  (double, double) _computeVisibleYBounds(
    IndicatorOutput? output,
    VisibleBarRange? range,
  ) {
    if (output == null) return (0.0, 100.0);
    if (output.yMinHint != null && output.yMaxHint != null) {
      return (output.yMinHint!, output.yMaxHint!);
    }

    var minV = output.yMinHint ?? double.infinity;
    var maxV = output.yMaxHint ?? -double.infinity;

    if (range != null) {
      for (final s in output.series) {
        final end = math.min(range.lastIndex, s.values.length - 1);
        for (var i = range.firstIndex; i <= end; i++) {
          final v = s.values[i];
          if (v == null || !v.isFinite) continue;
          if (v < minV) minV = v;
          if (v > maxV) maxV = v;
        }
      }
    }

    if (!minV.isFinite || !maxV.isFinite) return (0.0, 100.0);
    var span = maxV - minV;
    if (span <= 1e-9) span = math.max(1.0, maxV.abs() * 0.1);
    final pad = span * 0.1;
    final finalMin = output.yMinHint ?? (minV - pad);
    final finalMax = output.yMaxHint ?? (maxV + pad);
    return finalMax > finalMin
        ? (finalMin, finalMax)
        : (finalMin, finalMin + 1.0);
  }

  @override
  void dispose() {
    _textCache.clear();
    super.dispose();
  }
}
