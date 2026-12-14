import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../rendering/render_base_chart.dart';
import '../utils/frame_safe_notifier.dart';
import 'trade_models.dart';

/// Kind of interactive trading overlay element hit by a pointer event.
enum TradeOverlayTargetKind {
  orderLine,
  orderCancel,
  positionStopLoss,
  positionTakeProfit,
  alertLine,
  executionGroup,
}

/// Hit-test result for trading overlays.
class TradeOverlayHit {
  /// Creates a [TradeOverlayHit].
  const TradeOverlayHit({
    required this.kind,
    required this.targetId,
    this.executionGroup,
  });

  /// Hit element kind.
  final TradeOverlayTargetKind kind;

  /// ID of the hit order, position, or alert (or execution timestamp key).
  final String targetId;

  /// Populated when [kind] is [TradeOverlayTargetKind.executionGroup].
  final TradeExecutionGroup? executionGroup;
}

/// Callback for price-drag updates on orders, SL/TP, and alerts.
typedef TradePriceChangedCallback = void Function(String id, double newPrice);

/// Callback for order cancellation or alert deletion.
typedef TradeIdCallback = void Function(String id);

/// Callback fired when the trader invokes Tap & Trade at a chart [price].
typedef QuickOrderRequestCallback = void Function(
  double price,
  TradeSide suggestedSide,
);

/// Callback fired on interactive trade-line drag start, update, or end.
typedef TradeDragCallback = void Function(
  TradeOverlayTargetKind kind,
  String id,
  double price,
);

/// Manages live orders, open positions, SL/TP markers, auto-trailing SL,
/// Tap-and-Trade requests, trade executions, basket legs, and price alerts.
class TradeOverlayController extends ChangeNotifier with FrameSafeNotifier {
  /// Creates a [TradeOverlayController].
  TradeOverlayController({
    List<ChartTradeOrder> orders = const <ChartTradeOrder>[],
    List<ChartTradePosition> positions = const <ChartTradePosition>[],
    List<ChartTradeExecution> executions = const <ChartTradeExecution>[],
    List<ChartPriceAlert> alerts = const <ChartPriceAlert>[],
    List<ChartBasketLeg> basketLegs = const <ChartBasketLeg>[],
    this.onOrderPriceChanged,
    this.onOrderCancelled,
    this.onPositionSlChanged,
    this.onPositionTpChanged,
    this.onAlertPriceChanged,
    this.onQuickOrderRequested,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    this.tickSize,
    this.tapAndTradeEnabled = false,
    this.showOrders = true,
    this.showPositions = true,
    this.showExecutions = true,
    this.showAlerts = true,
  }) : _orders = List<ChartTradeOrder>.of(orders),
       _positions = List<ChartTradePosition>.of(positions),
       _executions = List<ChartTradeExecution>.of(executions),
       _alerts = List<ChartPriceAlert>.of(alerts),
       _basketLegs = List<ChartBasketLeg>.of(basketLegs);

  final List<ChartTradeOrder> _orders;
  final List<ChartTradePosition> _positions;
  final List<ChartTradeExecution> _executions;
  final List<ChartPriceAlert> _alerts;
  final List<ChartBasketLeg> _basketLegs;

  /// Optional external callback when an order is dragged to a new price.
  TradePriceChangedCallback? onOrderPriceChanged;

  /// Optional external callback when an order's cancel button is tapped.
  TradeIdCallback? onOrderCancelled;

  /// Optional external callback when a position's SL line is dragged.
  TradePriceChangedCallback? onPositionSlChanged;

  /// Optional external callback when a position's TP line is dragged.
  TradePriceChangedCallback? onPositionTpChanged;

  /// Optional external callback when a price alert is dragged.
  TradePriceChangedCallback? onAlertPriceChanged;

  /// Optional external callback invoked when Tap-and-Trade or Crosshair `+`
  /// requests a new order at a target chart price.
  QuickOrderRequestCallback? onQuickOrderRequested;

  /// Optional callback invoked when a user starts dragging an order, SL, TP,
  /// or alert line.
  TradeDragCallback? onDragStart;

  /// Optional callback invoked while dragging an order, SL, TP, or alert line
  /// (with quantized price when [tickSize] is configured).
  TradeDragCallback? onDragUpdate;

  /// Optional callback invoked when the user releases a dragged order, SL, TP,
  /// or alert line (ideal for sending final broker modify requests).
  TradeDragCallback? onDragEnd;

  /// Optional instrument price tick increment (e.g. `0.05` or `0.01`) used to
  /// quantize prices when dragging orders, SL/TP, or alerts.
  double? tickSize;

  /// Quantizes [price] to the nearest multiple of [tickSize] (avoiding binary
  /// floating-point artifacts such as `.15000000000000002`).
  static double quantizePrice(double price, double? tickSize) {
    if (!price.isFinite ||
        tickSize == null ||
        tickSize <= 0 ||
        !tickSize.isFinite) {
      return price;
    }
    final inv = 1.0 / tickSize;
    final roundedInv = inv.roundToDouble();
    if ((inv - roundedInv).abs() < 1e-6 && roundedInv > 0) {
      return (price * roundedInv).roundToDouble() / roundedInv;
    }
    return (price / tickSize).roundToDouble() * tickSize;
  }

  /// Quantizes [price] using the active [tickSize].
  double snapPrice(double price) => quantizePrice(price, tickSize);

  /// When `true`, tapping empty plot space places a quick-order request at
  /// that Y price (in addition to the crosshair Y-axis `+` badge).
  bool tapAndTradeEnabled;

  /// Visibility flags.
  bool showOrders;
  bool showPositions;
  bool showExecutions;
  bool showAlerts;

  TradeExecutionGroup? _selectedExecutionGroup;

  // Hit-test target boxes recorded during paint for exact pill/button bounds.
  final Map<String, Rect> _orderCancelRects = <String, Rect>{};
  final Map<String, Rect> _executionMarkerRects = <String, Rect>{};
  final Map<String, TradeExecutionGroup> _executionGroupsByKey =
      <String, TradeExecutionGroup>{};

  /// Current active orders.
  List<ChartTradeOrder> get orders =>
      List<ChartTradeOrder>.unmodifiable(_orders);

  /// Current open positions.
  List<ChartTradePosition> get positions =>
      List<ChartTradePosition>.unmodifiable(_positions);

  /// Current trade executions.
  List<ChartTradeExecution> get executions =>
      List<ChartTradeExecution>.unmodifiable(_executions);

  /// Current price alerts.
  List<ChartPriceAlert> get alerts =>
      List<ChartPriceAlert>.unmodifiable(_alerts);

  /// Current basket legs.
  List<ChartBasketLeg> get basketLegs =>
      List<ChartBasketLeg>.unmodifiable(_basketLegs);

  /// Currently selected execution group for `TradeExecutionDetailsCard`.
  TradeExecutionGroup? get selectedExecutionGroup => _selectedExecutionGroup;

  /// Replaces all orders.
  void setOrders(List<ChartTradeOrder> next) {
    _orders
      ..clear()
      ..addAll(next);
    notifyListenersFrameSafe();
  }

  /// Replaces all positions.
  void setPositions(List<ChartTradePosition> next) {
    _positions
      ..clear()
      ..addAll(next);
    notifyListenersFrameSafe();
  }

  /// Replaces all trade executions.
  void setExecutions(List<ChartTradeExecution> next) {
    _executions
      ..clear()
      ..addAll(next);
    _selectedExecutionGroup = null;
    notifyListenersFrameSafe();
  }

  /// Replaces all price alerts.
  void setAlerts(List<ChartPriceAlert> next) {
    _alerts
      ..clear()
      ..addAll(next);
    notifyListenersFrameSafe();
  }

  /// Replaces all basket legs.
  void setBasketLegs(List<ChartBasketLeg> next) {
    _basketLegs
      ..clear()
      ..addAll(next);
    notifyListenersFrameSafe();
  }

  /// Selects or clears [group] for details card display.
  void selectExecutionGroup(TradeExecutionGroup? group) {
    if (identical(_selectedExecutionGroup, group)) return;
    _selectedExecutionGroup = group;
    notifyListenersFrameSafe();
  }

  /// Returns the current price for draggable target ([kind], [id]), or `null`.
  double? priceForTarget(TradeOverlayTargetKind kind, String id) {
    switch (kind) {
      case TradeOverlayTargetKind.orderLine:
        final idx = _orders.indexWhere((o) => o.id == id);
        return idx >= 0 ? _orders[idx].price : null;
      case TradeOverlayTargetKind.positionStopLoss:
        final idx = _positions.indexWhere((p) => p.id == id);
        return idx >= 0 ? _positions[idx].stopLossPrice : null;
      case TradeOverlayTargetKind.positionTakeProfit:
        final idx = _positions.indexWhere((p) => p.id == id);
        return idx >= 0 ? _positions[idx].takeProfitPrice : null;
      case TradeOverlayTargetKind.alertLine:
        final idx = _alerts.indexWhere((a) => a.id == id);
        return idx >= 0 ? _alerts[idx].price : null;
      case TradeOverlayTargetKind.orderCancel:
      case TradeOverlayTargetKind.executionGroup:
        return null;
    }
  }

  /// Signals the beginning of an interactive drag gesture for ([kind], [id]).
  void beginTargetDrag(TradeOverlayTargetKind kind, String id) {
    final p = priceForTarget(kind, id);
    if (p != null) {
      onDragStart?.call(kind, id, p);
    }
  }

  /// Updates an interactive drag target ([kind], [id]) to [rawPrice] (snapped
  /// to [tickSize] when set) and triggers [onDragUpdate] + type-specific
  /// price callbacks.
  void dragTargetToPrice(
    TradeOverlayTargetKind kind,
    String id,
    double rawPrice,
  ) {
    final snapped = snapPrice(rawPrice);
    switch (kind) {
      case TradeOverlayTargetKind.orderLine:
        updateOrderPrice(id, snapped);
      case TradeOverlayTargetKind.positionStopLoss:
        updatePositionStopLoss(id, snapped);
      case TradeOverlayTargetKind.positionTakeProfit:
        updatePositionTakeProfit(id, snapped);
      case TradeOverlayTargetKind.alertLine:
        updateAlertPrice(id, snapped);
      case TradeOverlayTargetKind.orderCancel:
      case TradeOverlayTargetKind.executionGroup:
        return;
    }
    onDragUpdate?.call(kind, id, snapped);
  }

  /// Signals the completion of an interactive drag gesture for ([kind], [id]).
  void endTargetDrag(TradeOverlayTargetKind kind, String id) {
    final p = priceForTarget(kind, id);
    if (p != null) {
      onDragEnd?.call(kind, id, p);
    }
  }

  /// Updates an order's price (quantized to [tickSize]) and notifies
  /// [onOrderPriceChanged].
  void updateOrderPrice(String id, double newPrice) {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx < 0) return;
    final quantized = snapPrice(newPrice);
    if ((_orders[idx].price - quantized).abs() < 1e-12) return;
    _orders[idx] = _orders[idx].copyWith(price: quantized);
    onOrderPriceChanged?.call(id, quantized);
    notifyListenersFrameSafe();
  }

  /// Cancels/removes an order locally and notifies [onOrderCancelled].
  void cancelOrder(String id) {
    final removed = _orders.any((o) => o.id == id);
    if (!removed) return;
    _orders.removeWhere((o) => o.id == id);
    onOrderCancelled?.call(id);
    notifyListenersFrameSafe();
  }

  /// Updates a position's stop-loss price (quantized to [tickSize]) and notifies
  /// [onPositionSlChanged].
  void updatePositionStopLoss(String id, double newPrice) {
    final idx = _positions.indexWhere((p) => p.id == id);
    if (idx < 0) return;
    final quantized = snapPrice(newPrice);
    final prev = _positions[idx].stopLossPrice;
    if (prev != null && (prev - quantized).abs() < 1e-12) return;
    _positions[idx] = _positions[idx].copyWith(stopLossPrice: quantized);
    onPositionSlChanged?.call(id, quantized);
    notifyListenersFrameSafe();
  }

  /// Updates a position's take-profit price (quantized to [tickSize]) and
  /// notifies [onPositionTpChanged].
  void updatePositionTakeProfit(String id, double newPrice) {
    final idx = _positions.indexWhere((p) => p.id == id);
    if (idx < 0) return;
    final quantized = snapPrice(newPrice);
    final prev = _positions[idx].takeProfitPrice;
    if (prev != null && (prev - quantized).abs() < 1e-12) return;
    _positions[idx] = _positions[idx].copyWith(takeProfitPrice: quantized);
    onPositionTpChanged?.call(id, quantized);
    notifyListenersFrameSafe();
  }

  /// Updates an alert's price (quantized to [tickSize]) and notifies
  /// [onAlertPriceChanged].
  void updateAlertPrice(String id, double newPrice) {
    final idx = _alerts.indexWhere((a) => a.id == id);
    if (idx < 0) return;
    final quantized = snapPrice(newPrice);
    if ((_alerts[idx].price - quantized).abs() < 1e-12) return;
    _alerts[idx] = _alerts[idx].copyWith(price: quantized);
    onAlertPriceChanged?.call(id, quantized);
    notifyListenersFrameSafe();
  }

  /// Ratchets stop-loss prices automatically for any open position configured
  /// with `trailingStopDistance > 0` as [markPrice] moves favorably.
  ///
  /// Returns `true` if at least one stop-loss was updated.
  bool applyLivePriceTick(double markPrice) {
    if (!markPrice.isFinite) return false;
    var updated = false;
    for (var i = 0; i < _positions.length; i++) {
      final pos = _positions[i];
      final dist = pos.trailingStopDistance;
      if (dist == null || dist <= 0 || !dist.isFinite) continue;

      final minStep = math.max(1e-9, pos.trailingStopStep);
      final currentSl = pos.stopLossPrice;

      if (pos.side == TradeSide.buy) {
        final candidate = markPrice - dist;
        if (currentSl == null || (candidate - currentSl) >= minStep) {
          _positions[i] = pos.copyWith(stopLossPrice: candidate);
          onPositionSlChanged?.call(pos.id, candidate);
          updated = true;
        }
      } else {
        final candidate = markPrice + dist;
        if (currentSl == null || (currentSl - candidate) >= minStep) {
          _positions[i] = pos.copyWith(stopLossPrice: candidate);
          onPositionSlChanged?.call(pos.id, candidate);
          updated = true;
        }
      }
    }
    if (updated) {
      notifyListenersFrameSafe();
    }
    return updated;
  }

  /// Emits [onQuickOrderRequested] for [price], suggesting [TradeSide.buy] at
  /// or below [referenceLtp] and [TradeSide.sell] above [referenceLtp].
  void requestQuickOrderAtPrice(double price, {double? referenceLtp}) {
    if (!price.isFinite) return;
    final side = (referenceLtp != null && price > referenceLtp)
        ? TradeSide.sell
        : TradeSide.buy;
    onQuickOrderRequested?.call(price, side);
  }

  /// Records hit-test rectangles computed during paint.
  void registerPaintedTargets({
    required Map<String, Rect> orderCancelRects,
    required Map<String, Rect> executionMarkerRects,
    required Map<String, TradeExecutionGroup> executionGroups,
  }) {
    _orderCancelRects
      ..clear()
      ..addAll(orderCancelRects);
    _executionMarkerRects
      ..clear()
      ..addAll(executionMarkerRects);
    _executionGroupsByKey
      ..clear()
      ..addAll(executionGroups);
  }

  /// Hit-tests interactive trading overlays at [localPos].
  TradeOverlayHit? hitTestAt(
    Offset localPos,
    CandleChartRenderDetails details, {
    double lineTolerancePx = 12.0,
  }) {
    final plotRect = details.plotRect;
    if (!plotRect.contains(localPos)) return null;

    // 1. Order cancel buttons (highest priority)
    if (showOrders) {
      for (final entry in _orderCancelRects.entries) {
        if (entry.value.inflate(4.0).contains(localPos)) {
          return TradeOverlayHit(
            kind: TradeOverlayTargetKind.orderCancel,
            targetId: entry.key,
          );
        }
      }
    }

    // 2. Execution markers
    if (showExecutions) {
      for (final entry in _executionMarkerRects.entries) {
        if (entry.value.inflate(6.0).contains(localPos)) {
          return TradeOverlayHit(
            kind: TradeOverlayTargetKind.executionGroup,
            targetId: entry.key,
            executionGroup: _executionGroupsByKey[entry.key],
          );
        }
      }
    }

    final vp = details.viewport;

    // 3. Draggable Order lines
    if (showOrders) {
      for (final o in _orders) {
        if (!o.draggable) continue;
        final y = vp.yForPrice(o.price);
        if ((localPos.dy - y).abs() <= lineTolerancePx) {
          return TradeOverlayHit(
            kind: TradeOverlayTargetKind.orderLine,
            targetId: o.id,
          );
        }
      }
    }

    // 4. Draggable Position SL / TP lines
    if (showPositions) {
      for (final p in _positions) {
        if (!p.draggableSlTp) continue;
        if (p.stopLossPrice != null) {
          final slY = vp.yForPrice(p.stopLossPrice!);
          if ((localPos.dy - slY).abs() <= lineTolerancePx) {
            return TradeOverlayHit(
              kind: TradeOverlayTargetKind.positionStopLoss,
              targetId: p.id,
            );
          }
        }
        if (p.takeProfitPrice != null) {
          final tpY = vp.yForPrice(p.takeProfitPrice!);
          if ((localPos.dy - tpY).abs() <= lineTolerancePx) {
            return TradeOverlayHit(
              kind: TradeOverlayTargetKind.positionTakeProfit,
              targetId: p.id,
            );
          }
        }
      }
    }

    // 5. Draggable Price Alerts
    if (showAlerts) {
      for (final a in _alerts) {
        if (!a.draggable) continue;
        final y = vp.yForPrice(a.price);
        if ((localPos.dy - y).abs() <= lineTolerancePx) {
          return TradeOverlayHit(
            kind: TradeOverlayTargetKind.alertLine,
            targetId: a.id,
          );
        }
      }
    }

    return null;
  }
}
