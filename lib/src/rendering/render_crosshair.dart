import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../controllers/crosshair_controller.dart';
import '../core/axis_calculator.dart';
import '../core/candle_pixel_grid.dart';
import '../models/chart_theme.dart';
import '../rendering/render_base_chart.dart';
import '../utils/canvas_wrapper.dart';
import '../utils/text_painter_cache.dart';

/// Isolated [LeafRenderObjectWidget] painting crosshair lines and axis pills
/// without repainting the underlying candle layer.
class CrossHairOverlay extends LeafRenderObjectWidget {
  /// Creates a [CrossHairOverlay].
  const CrossHairOverlay({
    super.key,
    required this.controller,
    required this.theme,
    required this.devicePixelRatio,
    required this.detailsProvider,
    this.decimalPlaces = 2,
    this.priceFormatter,
    this.utcOffsetMinutes = 0,
    this.showQuickOrderButton = false,
  });

  /// Crosshair state controller.
  final CrossHairController controller;

  /// Visual theme tokens.
  final FintechChartTheme theme;

  /// Device pixel ratio for hairline snapping.
  final double devicePixelRatio;

  /// Callback returning latest [CandleChartRenderDetails] from the chart layer.
  final CandleChartRenderDetails? Function() detailsProvider;

  /// Decimal precision for the Y-axis crosshair price pill.
  final int decimalPlaces;

  /// Optional custom price formatter for the crosshair Y pill.
  final String Function(double price)? priceFormatter;

  /// Exchange UTC offset in minutes for the X-axis timestamp pill.
  final int utcOffsetMinutes;

  /// Whether to paint an interactive `+` Tap-and-Trade badge adjacent to the
  /// crosshair Y-axis price pill.
  final bool showQuickOrderButton;

  @override
  CrossHairRenderObject createRenderObject(BuildContext context) {
    return CrossHairRenderObject(
      controller: controller,
      theme: theme,
      devicePixelRatio: devicePixelRatio,
      detailsProvider: detailsProvider,
      decimalPlaces: decimalPlaces,
      priceFormatter: priceFormatter,
      utcOffsetMinutes: utcOffsetMinutes,
      showQuickOrderButton: showQuickOrderButton,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    CrossHairRenderObject renderObject,
  ) {
    renderObject
      ..controller = controller
      ..theme = theme
      ..devicePixelRatio = devicePixelRatio
      ..detailsProvider = detailsProvider
      ..decimalPlaces = decimalPlaces
      ..priceFormatter = priceFormatter
      ..utcOffsetMinutes = utcOffsetMinutes
      ..showQuickOrderButton = showQuickOrderButton;
  }
}

/// Dedicated [RenderBox] for painting the crosshair overlay.
///
/// [hitTestSelf] always returns `false` so pointer events pass directly to the
/// underlying chart gesture/drawing layers.
class CrossHairRenderObject extends RenderBox {
  /// Creates a [CrossHairRenderObject].
  CrossHairRenderObject({
    required this._controller,
    required this._theme,
    required this._devicePixelRatio,
    required this.detailsProvider,
    this.decimalPlaces = 2,
    this.priceFormatter,
    this.utcOffsetMinutes = 0,
    this.showQuickOrderButton = false,
  });

  CrossHairController _controller;
  FintechChartTheme _theme;
  double _devicePixelRatio;

  /// Supplies current chart geometry.
  CandleChartRenderDetails? Function() detailsProvider;

  /// Decimal places for Y price badge.
  int decimalPlaces;

  /// Optional custom price formatter for the crosshair Y pill.
  String Function(double price)? priceFormatter;

  /// Exchange timezone offset for X timestamp badge.
  int utcOffsetMinutes;

  /// Whether to paint the `+` quick-order button left of the Y-axis pill.
  bool showQuickOrderButton;

  final ChartTextPainterCache _textCache = ChartTextPainterCache(
    maxEntries: 64,
  );
  final Paint _linePaint = Paint()..style = PaintingStyle.stroke;
  final Paint _pillPaint = Paint()..style = PaintingStyle.fill;

  /// Active crosshair controller.
  CrossHairController get controller => _controller;
  set controller(CrossHairController value) {
    if (identical(_controller, value)) return;
    if (attached) {
      _controller.removeListener(markNeedsPaint);
    }
    _controller = value;
    if (attached) {
      _controller.addListener(markNeedsPaint);
    }
    markNeedsPaint();
  }

  /// Active theme.
  FintechChartTheme get theme => _theme;
  set theme(FintechChartTheme value) {
    if (_theme == value) return;
    _theme = value;
    markNeedsPaint();
  }

  /// Active device pixel ratio.
  double get devicePixelRatio => _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _controller.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _controller.removeListener(markNeedsPaint);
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
    final state = _controller.state;
    if (!state.isActive || size.isEmpty) {
      _controller.setQuickOrderButtonRect(null);
      _controller.setAxisPillRects();
      return;
    }

    final details = detailsProvider();
    if (details == null) {
      _controller.setQuickOrderButtonRect(null);
      _controller.setAxisPillRects();
      return;
    }

    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);

    final plotRect = details.plotRect;
    final x = CandlePixelGrid.snapToPixelCenter(
      state.position.dx,
      _devicePixelRatio,
    );
    final y = CandlePixelGrid.snapToPixelCenter(
      state.position.dy,
      _devicePixelRatio,
    );

    // 1. Dashed vertical line (always) + horizontal line (local hover only) clipped to plotRect.
    canvas.save();
    canvas.clipRect(plotRect);
    _linePaint
      ..color = _theme.crosshairLineColor
      ..strokeWidth = 1.0;

    canvas.drawDashedLineViewportAware(
      p1: Offset(x, plotRect.top),
      p2: Offset(x, plotRect.bottom),
      viewport: plotRect,
      paint: _linePaint,
      dashLength: 4.0,
      gapLength: 4.0,
    );
    if (!state.isSynced) {
      canvas.drawDashedLineViewportAware(
        p1: Offset(plotRect.left, y),
        p2: Offset(plotRect.right, y),
        viewport: plotRect,
        paint: _linePaint,
        dashLength: 4.0,
        gapLength: 4.0,
      );
    }
    canvas.restore();

    // 2. Y-axis price pill (only when pointer hovers this pane directly)
    final yAxisRect = details.yAxisRect;
    Rect? renderedYPillRect;
    Rect? renderedXPillRect;
    if (!state.isSynced && yAxisRect.width > 0 && yAxisRect.height > 0) {
      final priceText = details.viewport.formatDisplayValue(
        state.snappedPrice,
        decimalPlaces: decimalPlaces,
        priceFormatter: priceFormatter,
      );
      final tp = _textCache.obtain(priceText, _theme.crosshairPillTextStyle);
      final pillH = tp.height + 6.0;
      final double pillTop = (y - pillH * 0.5)
          .clamp(
            yAxisRect.top,
            math.max(yAxisRect.top, yAxisRect.bottom - pillH),
          )
          .toDouble();
      final pillBounds = Rect.fromLTWH(
        yAxisRect.left + 3.0,
        pillTop,
        math.max(0.0, yAxisRect.width - 6.0),
        pillH,
      );
      renderedYPillRect = pillBounds;
      final pillRect = RRect.fromRectAndRadius(
        pillBounds,
        const Radius.circular(3.0),
      );
      _pillPaint.color = _theme.crosshairPillColor;
      canvas.drawRRect(pillRect, _pillPaint);
      tp.paint(canvas, Offset(yAxisRect.left + 8.0, pillTop + 3.0));

      if (showQuickOrderButton) {
        final btnSize = pillH;
        final btnLeft = math.max(
          plotRect.left + 2.0,
          yAxisRect.left - btnSize - 2.0,
        );
        final btnRect = Rect.fromLTWH(btnLeft, pillTop, btnSize, btnSize);
        _pillPaint.color = _theme.ltpLineColor;
        canvas.drawOval(btnRect, _pillPaint);
        final plusTp = _textCache.obtain(
          '+',
          _theme.ltpPillTextStyle.copyWith(fontSize: 13),
        );
        plusTp.paint(
          canvas,
          Offset(
            btnRect.center.dx - plusTp.width * 0.5,
            btnRect.center.dy - plusTp.height * 0.5,
          ),
        );
        _controller.setQuickOrderButtonRect(btnRect);
      } else {
        _controller.setQuickOrderButtonRect(null);
      }
    } else {
      _controller.setQuickOrderButtonRect(null);
    }

    // 3. X-axis timestamp pill
    final xAxisRect = details.xAxisRect;
    if (xAxisRect.width > 0 &&
        xAxisRect.height > 0 &&
        state.snappedTimeMs != 0) {
      final local = DateTime.fromMillisecondsSinceEpoch(
        state.snappedTimeMs + utcOffsetMinutes * Duration.millisecondsPerMinute,
        isUtc: true,
      );
      final timeText = AxisTickCalculator.formatTimestamp(
        local: local,
        timeframe: details.mapper.timeframe,
        isDayBoundary: false,
      );
      final tp = _textCache.obtain(timeText, _theme.crosshairPillTextStyle);
      final pillW = tp.width + 12.0;
      final pillH = math.min(xAxisRect.height - 2.0, tp.height + 6.0);
      final double pillLeft = (x - pillW * 0.5)
          .clamp(
            xAxisRect.left,
            math.max(xAxisRect.left, xAxisRect.right - pillW),
          )
          .toDouble();
      final pillTop = xAxisRect.top + (xAxisRect.height - pillH) * 0.5;
      final pillBounds = Rect.fromLTWH(pillLeft, pillTop, pillW, pillH);
      renderedXPillRect = pillBounds;
      final pillRect = RRect.fromRectAndRadius(
        pillBounds,
        const Radius.circular(3.0),
      );
      _pillPaint.color = _theme.crosshairPillColor;
      canvas.drawRRect(pillRect, _pillPaint);
      tp.paint(
        canvas,
        Offset(pillLeft + 6.0, pillTop + (pillH - tp.height) * 0.5),
      );
    }

    _controller.setAxisPillRects(
      xAxisPillRect: renderedXPillRect,
      yAxisPillRect: renderedYPillRect,
    );

    canvas.restore();
  }

  @override
  void dispose() {
    _textCache.clear();
    super.dispose();
  }
}
