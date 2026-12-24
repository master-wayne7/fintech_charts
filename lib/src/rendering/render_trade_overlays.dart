import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../core/axis_calculator.dart';
import '../core/candle_pixel_grid.dart';
import '../drawing/painters/drawing_paint_utils.dart';
import '../models/chart_theme.dart';
import '../rendering/render_base_chart.dart';
import '../trading/trade_models.dart';
import '../trading/trade_overlay_controller.dart';
import '../utils/canvas_wrapper.dart';
import '../utils/chart_semantics_text.dart';
import '../utils/text_painter_cache.dart';
import 'render_chart_semantics.dart';

/// Isolated [LeafRenderObjectWidget] painting orders, positions, SL/TP lines,
/// basket legs, price alerts, and grouped execution markers.
class TradeOverlaysLayer extends LeafRenderObjectWidget {
  /// Creates a [TradeOverlaysLayer].
  const TradeOverlaysLayer({
    super.key,
    required this.chartController,
    required this.tradeController,
    required this.theme,
    required this.devicePixelRatio,
    required this.detailsProvider,
    this.interactive = true,
  });

  /// Chart controller supplying live LTP & viewport updates.
  final CandleChartController chartController;

  /// Trading overlay state controller.
  final TradeOverlayController tradeController;

  /// Theme colors and typography.
  final FintechChartTheme theme;

  /// Device pixel ratio for hairline alignment.
  final double devicePixelRatio;

  /// Supplies latest [CandleChartRenderDetails].
  final CandleChartRenderDetails? Function() detailsProvider;

  /// Whether assistive technology may cancel orders.
  final bool interactive;

  @override
  TradeOverlaysRenderObject createRenderObject(BuildContext context) {
    return TradeOverlaysRenderObject(
      chartController: chartController,
      tradeController: tradeController,
      theme: theme,
      devicePixelRatio: devicePixelRatio,
      detailsProvider: detailsProvider,
      interactive: interactive,
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    TradeOverlaysRenderObject renderObject,
  ) {
    renderObject
      ..chartController = chartController
      ..tradeController = tradeController
      ..theme = theme
      ..devicePixelRatio = devicePixelRatio
      ..detailsProvider = detailsProvider
      ..interactive = interactive
      ..textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
  }
}

/// Dedicated [RenderBox] for trading markers and overlays.
class TradeOverlaysRenderObject extends RenderBox
    with ThrottledSemanticsUpdate {
  /// Creates a [TradeOverlaysRenderObject].
  TradeOverlaysRenderObject({
    required this._chartController,
    required this._tradeController,
    required this._theme,
    required this._devicePixelRatio,
    required this.detailsProvider,
    this._interactive = true,
    this._textDirection = TextDirection.ltr,
  });

  CandleChartController _chartController;
  TradeOverlayController _tradeController;
  FintechChartTheme _theme;
  double _devicePixelRatio;
  bool _interactive;
  TextDirection _textDirection;

  Map<String, Rect> _cancelRects = const <String, Rect>{};
  Map<String, SemanticsNode> _semanticsNodes = <String, SemanticsNode>{};

  /// Supplies latest chart geometry.
  CandleChartRenderDetails? Function() detailsProvider;

  final ChartTextPainterCache _textCache = ChartTextPainterCache(
    maxEntries: 96,
  );

  void _onChartChanged() {
    final hasAnyOverlay =
        _tradeController.basketLegs.isNotEmpty ||
        (_tradeController.showAlerts && _tradeController.alerts.isNotEmpty) ||
        (_tradeController.showPositions &&
            _tradeController.positions.isNotEmpty) ||
        (_tradeController.showOrders && _tradeController.orders.isNotEmpty) ||
        (_tradeController.showExecutions &&
            _tradeController.executions.isNotEmpty);
    if (!hasAnyOverlay) return;
    markNeedsPaint();
    scheduleSemanticsUpdate();
  }

  void _onTradeChanged() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  CandleChartController get chartController => _chartController;
  set chartController(CandleChartController value) {
    if (identical(_chartController, value)) return;
    if (attached) _chartController.removeListener(_onChartChanged);
    _chartController = value;
    if (attached) _chartController.addListener(_onChartChanged);
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  TradeOverlayController get tradeController => _tradeController;
  set tradeController(TradeOverlayController value) {
    if (identical(_tradeController, value)) return;
    if (attached) _tradeController.removeListener(_onTradeChanged);
    _tradeController = value;
    if (attached) _tradeController.addListener(_onTradeChanged);
    _onTradeChanged();
  }

  FintechChartTheme get theme => _theme;
  set theme(FintechChartTheme value) {
    if (_theme == value) return;
    _theme = value;
    markNeedsPaint();
  }

  double get devicePixelRatio => _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  /// Whether assistive technology may cancel orders.
  bool get interactive => _interactive;
  set interactive(bool value) {
    if (_interactive == value) return;
    _interactive = value;
    markNeedsSemanticsUpdate();
  }

  /// Reading direction of the spoken labels.
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _chartController.addListener(_onChartChanged);
    _tradeController.addListener(_onTradeChanged);
  }

  @override
  void detach() {
    _chartController.removeListener(_onChartChanged);
    _tradeController.removeListener(_onTradeChanged);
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

    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);

    final plotRect = details.plotRect;
    final vp = details.viewport;
    final decimals = _chartController.config.decimalPlaces;
    final lastClose = _chartController.latestCandle?.close;

    final cancelRects = <String, Rect>{};
    final execRects = <String, Rect>{};
    final execGroupsMap = <String, TradeExecutionGroup>{};

    canvas.save();
    canvas.clipRect(plotRect);

    // 1. Basket legs (dotted strike reference lines)
    for (final leg in _tradeController.basketLegs) {
      final y = CandlePixelGrid.snapToPixelCenter(
        vp.yForPrice(leg.strikePrice),
        _devicePixelRatio,
      );
      if (y < plotRect.top - 10 || y > plotRect.bottom + 10) continue;
      final color = leg.side == TradeSide.buy
          ? _theme.bullishColor
          : _theme.bearishColor;
      canvas.drawDashedLineViewportAware(
        p1: Offset(plotRect.left, y),
        p2: Offset(plotRect.right, y),
        viewport: plotRect,
        paint: Paint()
          ..color = color.withValues(alpha: leg.isActive ? 0.9 : 0.45)
          ..strokeWidth = leg.isActive ? 1.5 : 1.0,
        dashLength: 2.0,
        gapLength: 4.0,
      );
      DrawingPaintUtils.drawLabelBadge(
        canvas: canvas,
        textCache: _textCache,
        text: '${leg.side == TradeSide.buy ? 'B' : 'S'} ${leg.label}',
        anchor: Offset(plotRect.left + 48, y - 10),
        textStyle: _theme.crosshairPillTextStyle.copyWith(fontSize: 10),
        backgroundColor: color.withValues(alpha: leg.isActive ? 0.9 : 0.65),
        clampInsideBounds: plotRect,
      );
    }

    // 2. Price Alerts
    if (_tradeController.showAlerts) {
      for (final alert in _tradeController.alerts) {
        final y = CandlePixelGrid.snapToPixelCenter(
          vp.yForPrice(alert.price),
          _devicePixelRatio,
        );
        if (y < plotRect.top - 12 || y > plotRect.bottom + 12) continue;
        final color = alert.triggered
            ? const Color(0xFF94A3B8)
            : const Color(0xFFF59E0B);
        canvas.drawDashedLineViewportAware(
          p1: Offset(plotRect.left, y),
          p2: Offset(plotRect.right, y),
          viewport: plotRect,
          paint: Paint()
            ..color = color
            ..strokeWidth = 1.25,
          dashLength: 5.0,
          gapLength: 4.0,
        );
        DrawingPaintUtils.drawLabelBadge(
          canvas: canvas,
          textCache: _textCache,
          text:
              '${alert.message} @ ${AxisTickCalculator.formatPrice(alert.price, decimalPlaces: decimals)}',
          anchor: Offset(plotRect.right - 72, y),
          textStyle: _theme.crosshairPillTextStyle.copyWith(fontSize: 10),
          backgroundColor: color,
          clampInsideBounds: plotRect,
        );
      }
    }

    // 3. Open Positions + SL/TP
    if (_tradeController.showPositions) {
      for (final pos in _tradeController.positions) {
        final color = pos.side == TradeSide.buy
            ? _theme.bullishColor
            : _theme.bearishColor;

        if (pos.stopLossPrice != null) {
          final slY = CandlePixelGrid.snapToPixelCenter(
            vp.yForPrice(pos.stopLossPrice!),
            _devicePixelRatio,
          );
          if (slY >= plotRect.top - 12 && slY <= plotRect.bottom + 12) {
            canvas.drawDashedLineViewportAware(
              p1: Offset(plotRect.left, slY),
              p2: Offset(plotRect.right, slY),
              viewport: plotRect,
              paint: Paint()
                ..color = _theme.bearishColor
                ..strokeWidth = 1.25,
              dashLength: 4.0,
              gapLength: 3.0,
            );
            DrawingPaintUtils.drawLabelBadge(
              canvas: canvas,
              textCache: _textCache,
              text:
                  'SL ${AxisTickCalculator.formatPrice(pos.stopLossPrice!, decimalPlaces: decimals)}',
              anchor: Offset(plotRect.right - 54, slY),
              textStyle: _theme.crosshairPillTextStyle.copyWith(fontSize: 10),
              backgroundColor: _theme.bearishColor,
              clampInsideBounds: plotRect,
            );
          }
        }

        if (pos.takeProfitPrice != null) {
          final tpY = CandlePixelGrid.snapToPixelCenter(
            vp.yForPrice(pos.takeProfitPrice!),
            _devicePixelRatio,
          );
          if (tpY >= plotRect.top - 12 && tpY <= plotRect.bottom + 12) {
            canvas.drawDashedLineViewportAware(
              p1: Offset(plotRect.left, tpY),
              p2: Offset(plotRect.right, tpY),
              viewport: plotRect,
              paint: Paint()
                ..color = _theme.bullishColor
                ..strokeWidth = 1.25,
              dashLength: 4.0,
              gapLength: 3.0,
            );
            DrawingPaintUtils.drawLabelBadge(
              canvas: canvas,
              textCache: _textCache,
              text:
                  'TP ${AxisTickCalculator.formatPrice(pos.takeProfitPrice!, decimalPlaces: decimals)}',
              anchor: Offset(plotRect.right - 54, tpY),
              textStyle: _theme.crosshairPillTextStyle.copyWith(fontSize: 10),
              backgroundColor: _theme.bullishColor,
              clampInsideBounds: plotRect,
            );
          }
        }

        final entryY = CandlePixelGrid.snapToPixelCenter(
          vp.yForPrice(pos.averagePrice),
          _devicePixelRatio,
        );
        if (entryY >= plotRect.top - 12 && entryY <= plotRect.bottom + 12) {
          canvas.drawLine(
            Offset(plotRect.left, entryY),
            Offset(plotRect.right, entryY),
            Paint()
              ..color = color
              ..strokeWidth = 1.5,
          );
          final pnl = lastClose != null ? pos.unrealizedPnl(lastClose) : 0.0;
          final sign = pnl >= 0 ? '+' : '';
          final qtyLabel = pos.quantity == pos.quantity.roundToDouble()
              ? pos.quantity.toInt().toString()
              : pos.quantity.toStringAsFixed(1);
          DrawingPaintUtils.drawLabelBadge(
            canvas: canvas,
            textCache: _textCache,
            text:
                '${pos.label} $qtyLabel · $sign${pnl.toStringAsFixed(decimals)}',
            anchor: Offset(plotRect.right - 74, entryY),
            textStyle: _theme.crosshairPillTextStyle.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
            backgroundColor: pnl >= 0
                ? _theme.bullishColor
                : _theme.bearishColor,
            clampInsideBounds: plotRect,
          );
        }
      }
    }

    // 4. Active Orders with cancel badge
    if (_tradeController.showOrders) {
      for (final order in _tradeController.orders) {
        final y = CandlePixelGrid.snapToPixelCenter(
          vp.yForPrice(order.price),
          _devicePixelRatio,
        );
        if (y < plotRect.top - 14 || y > plotRect.bottom + 14) continue;

        final color =
            order.color ??
            (order.side == TradeSide.buy
                ? _theme.bullishColor
                : _theme.bearishColor);
        canvas.drawDashedLineViewportAware(
          p1: Offset(plotRect.left, y),
          p2: Offset(plotRect.right, y),
          viewport: plotRect,
          paint: Paint()
            ..color = color
            ..strokeWidth = 1.35,
          dashLength: 6.0,
          gapLength: 4.0,
        );

        final qtyStr = order.quantity == order.quantity.roundToDouble()
            ? order.quantity.toInt().toString()
            : order.quantity.toStringAsFixed(1);
        final text =
            '${order.label} $qtyStr @ ${AxisTickCalculator.formatPrice(order.price, decimalPlaces: decimals)}';
        final tp = _textCache.obtain(
          text,
          _theme.crosshairPillTextStyle.copyWith(fontSize: 10),
        );
        const cancelW = 18.0;
        final pillW = tp.width + 12.0 + cancelW;
        final pillH = tp.height + 6.0;
        final double pillLeft = math.max(
          plotRect.left + 4.0,
          plotRect.right - pillW - 10.0,
        );
        final double pillTop = (y - pillH * 0.5)
            .clamp(
              plotRect.top + 2.0,
              math.max(plotRect.top + 2.0, plotRect.bottom - pillH - 2.0),
            )
            .toDouble();

        final pillRect = Rect.fromLTWH(pillLeft, pillTop, pillW, pillH);
        canvas.drawRRect(
          RRect.fromRectAndRadius(pillRect, const Radius.circular(4)),
          Paint()..color = color,
        );
        tp.paint(canvas, Offset(pillLeft + 6.0, pillTop + 3.0));

        final cancelRect = Rect.fromLTWH(
          pillRect.right - cancelW,
          pillTop,
          cancelW,
          pillH,
        );
        cancelRects[order.id] = cancelRect;
        final xTp = _textCache.obtain(
          '×',
          _theme.crosshairPillTextStyle.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        );
        xTp.paint(
          canvas,
          Offset(
            cancelRect.center.dx - xTp.width * 0.5,
            cancelRect.center.dy - xTp.height * 0.5,
          ),
        );
      }
    }

    // 5. Grouped Trade Execution Markers
    if (_tradeController.showExecutions &&
        _tradeController.executions.isNotEmpty) {
      final groups = TradeExecutionGrouping.groupByBar(
        executions: _tradeController.executions,
        candles: details.mapper.candles,
        timeframeMs: details.mapper.timeframe.durationMs,
      );

      for (final g in groups) {
        final x = g.barIndex >= 0
            ? vp.xForBarIndex(g.barIndex.toDouble())
            : details.mapper.xOffsetByTime(g.timestampMs);
        if (x < plotRect.left - 12 || x > plotRect.right + 12) continue;

        final isBuy = g.side == TradeSide.buy;
        final candle =
            (g.barIndex >= 0 && g.barIndex < details.mapper.candles.length)
            ? details.mapper.candles[g.barIndex]
            : null;
        final anchorPrice = candle != null
            ? (isBuy ? candle.low : candle.high)
            : g.averagePrice;
        final baseY = vp.yForPrice(anchorPrice);
        final tipY = isBuy ? baseY + 8.0 : baseY - 8.0;
        final color = isBuy ? _theme.bullishColor : _theme.bearishColor;

        final path = _chevronPath(Offset(x, tipY), isBuy: isBuy);
        canvas.drawPath(path, Paint()..color = color);

        final bounds = Rect.fromCenter(
          center: Offset(x, isBuy ? tipY + 6.0 : tipY - 6.0),
          width: 18,
          height: 18,
        );
        final key = '${g.timestampMs}_${g.side.name}';
        execRects[key] = bounds;
        execGroupsMap[key] = g;

        if (g.showsCounter) {
          DrawingPaintUtils.drawLabelBadge(
            canvas: canvas,
            textCache: _textCache,
            text: '${g.count}',
            anchor: Offset(x + 10, isBuy ? tipY + 12 : tipY - 12),
            textStyle: _theme.crosshairPillTextStyle.copyWith(
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
            backgroundColor: _theme.crosshairPillColor,
            borderColor: color,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            radius: 8,
          );
        }
      }
    }

    canvas.restore(); // End plot clip
    canvas.restore();

    _cancelRects = cancelRects;
    _tradeController.registerPaintedTargets(
      orderCancelRects: cancelRects,
      executionMarkerRects: execRects,
      executionGroups: execGroupsMap,
    );
  }

  bool get _hasSemantics =>
      (_tradeController.showOrders && _tradeController.orders.isNotEmpty) ||
      (_tradeController.showPositions &&
          _tradeController.positions.isNotEmpty) ||
      (_tradeController.showAlerts && _tradeController.alerts.isNotEmpty);

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = _hasSemantics;
  }

  @override
  void assembleSemanticsNode(
    SemanticsNode node,
    SemanticsConfiguration config,
    Iterable<SemanticsNode> children,
  ) {
    final details = detailsProvider();
    final plotRect = details?.plotRect ?? (Offset.zero & size);
    final nodes = <String, SemanticsNode>{};

    void add(String key, Rect rect, String label, {VoidCallback? onTap}) {
      if (nodes.containsKey(key)) return;
      final child =
          _semanticsNodes[key] ?? SemanticsNode(showOnScreen: showOnScreen);
      final childConfig = SemanticsConfiguration()
        ..isSemanticBoundary = true
        ..textDirection = _textDirection
        ..label = label
        ..sortKey = OrdinalSortKey(nodes.length.toDouble());
      if (onTap != null) {
        childConfig
          ..isButton = true
          ..onTap = onTap;
      }
      child
        ..rect = rect
        ..updateWith(config: childConfig);
      nodes[key] = child;
    }

    // Off-screen price levels are pinned to the nearest plot edge so they stay
    // reachable.
    Rect lineRect(double price) {
      const height = 24.0;
      final y = details?.viewport.yForPrice(price) ?? plotRect.center.dy;
      final top = (y - height / 2)
          .clamp(plotRect.top, math.max(plotRect.top, plotRect.bottom - height))
          .toDouble();
      return Rect.fromLTWH(plotRect.left, top, plotRect.width, height);
    }

    if (_tradeController.showPositions) {
      for (final pos in _tradeController.positions) {
        add(
          'position:${pos.id}',
          lineRect(pos.averagePrice),
          ChartSemanticsText.position(_chartController, pos),
        );
      }
    }
    if (_tradeController.showOrders) {
      for (final order in _tradeController.orders) {
        final label = ChartSemanticsText.order(_chartController, order);
        final rect = lineRect(order.price);
        add('order:${order.id}', rect, label);
        if (_interactive) {
          add(
            'cancel:${order.id}',
            _cancelRects[order.id] ??
                Rect.fromLTRB(
                  rect.right - rect.height,
                  rect.top,
                  rect.right,
                  rect.bottom,
                ),
            'Cancel $label',
            onTap: () => _tradeController.cancelOrder(order.id),
          );
        }
      }
    }
    if (_tradeController.showAlerts) {
      for (final alert in _tradeController.alerts) {
        add(
          'alert:${alert.id}',
          lineRect(alert.price),
          ChartSemanticsText.alert(_chartController, alert),
        );
      }
    }

    _semanticsNodes = nodes;
    super.assembleSemanticsNode(node, config, nodes.values.toList());
  }

  @override
  void clearSemantics() {
    super.clearSemantics();
    _semanticsNodes = <String, SemanticsNode>{};
  }

  static Path _chevronPath(Offset tip, {required bool isBuy}) {
    final sign = isBuy ? 1.0 : -1.0;
    return Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - 5.5, tip.dy + sign * 8.0)
      ..lineTo(tip.dx + 5.5, tip.dy + sign * 8.0)
      ..close();
  }

  @override
  void dispose() {
    _textCache.clear();
    super.dispose();
  }
}
