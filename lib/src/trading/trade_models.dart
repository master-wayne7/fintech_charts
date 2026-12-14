import 'dart:ui';

import '../models/candle.dart';

/// Order/position direction.
enum TradeSide { buy, sell }

/// Price comparison rule for a [ChartPriceAlert].
enum AlertCondition { crossing, above, below }

/// Open or pending order rendered as an interactive horizontal chart marker.
class ChartTradeOrder {
  /// Creates a [ChartTradeOrder].
  const ChartTradeOrder({
    required this.id,
    required this.side,
    required this.quantity,
    required this.price,
    this.label = 'LIMIT',
    this.draggable = true,
    this.orderGroupId,
    this.color,
  });

  /// Unique order identifier.
  final String id;

  /// Buy or Sell side.
  final TradeSide side;

  /// Order quantity.
  final double quantity;

  /// Limit / trigger price.
  final double price;

  /// Order type tag (e.g., `'LIMIT'`, `'SL'`, `'TP'`).
  final String label;

  /// Whether dragging vertically modifies [price].
  final bool draggable;

  /// Optional grouping identifier for bracket/OCO legs.
  final String? orderGroupId;

  /// Optional custom accent color.
  final Color? color;

  /// Returns a copy with overridden fields.
  ChartTradeOrder copyWith({
    String? id,
    TradeSide? side,
    double? quantity,
    double? price,
    String? label,
    bool? draggable,
    String? orderGroupId,
    Color? color,
  }) {
    return ChartTradeOrder(
      id: id ?? this.id,
      side: side ?? this.side,
      quantity: quantity ?? this.quantity,
      price: price ?? this.price,
      label: label ?? this.label,
      draggable: draggable ?? this.draggable,
      orderGroupId: orderGroupId ?? this.orderGroupId,
      color: color ?? this.color,
    );
  }
}

/// Active open position with live P&L and optional draggable SL/TP legs.
class ChartTradePosition {
  /// Creates a [ChartTradePosition].
  const ChartTradePosition({
    required this.id,
    required this.side,
    required this.quantity,
    required this.averagePrice,
    this.stopLossPrice,
    this.takeProfitPrice,
    this.trailingStopDistance,
    this.trailingStopStep = 0.0,
    this.label = 'POS',
    this.draggableSlTp = true,
  });

  /// Unique position identifier.
  final String id;

  /// Long (`buy`) or Short (`sell`) position.
  final TradeSide side;

  /// Open quantity.
  final double quantity;

  /// Average entry price.
  final double averagePrice;

  /// Optional attached stop-loss price.
  final double? stopLossPrice;

  /// Optional attached take-profit price.
  final double? takeProfitPrice;

  /// Optional auto-trailing stop-loss distance in price units (e.g. `15.0`).
  ///
  /// When non-null and positive, favorable price ticks automatically ratchet
  /// [stopLossPrice] toward [trailingStopDistance] from the live price.
  final double? trailingStopDistance;

  /// Minimum price advance before ratcheting [stopLossPrice] (default `0.0`).
  final double trailingStopStep;

  /// Display tag.
  final String label;

  /// Whether attached SL/TP lines can be dragged vertically.
  final bool draggableSlTp;

  /// Computes unrealized P&L against [markPrice].
  double unrealizedPnl(double markPrice) {
    final diff = markPrice - averagePrice;
    final signed = side == TradeSide.buy ? diff : -diff;
    return signed * quantity;
  }

  /// Returns a copy with overridden fields.
  ChartTradePosition copyWith({
    String? id,
    TradeSide? side,
    double? quantity,
    double? averagePrice,
    double? stopLossPrice,
    double? takeProfitPrice,
    double? trailingStopDistance,
    double? trailingStopStep,
    String? label,
    bool? draggableSlTp,
    bool clearStopLoss = false,
    bool clearTakeProfit = false,
    bool clearTrailingStop = false,
  }) {
    return ChartTradePosition(
      id: id ?? this.id,
      side: side ?? this.side,
      quantity: quantity ?? this.quantity,
      averagePrice: averagePrice ?? this.averagePrice,
      stopLossPrice: clearStopLoss
          ? null
          : (stopLossPrice ?? this.stopLossPrice),
      takeProfitPrice: clearTakeProfit
          ? null
          : (takeProfitPrice ?? this.takeProfitPrice),
      trailingStopDistance: clearTrailingStop
          ? null
          : (trailingStopDistance ?? this.trailingStopDistance),
      trailingStopStep: trailingStopStep ?? this.trailingStopStep,
      label: label ?? this.label,
      draggableSlTp: draggableSlTp ?? this.draggableSlTp,
    );
  }
}

/// Historical trade fill plotted on the candle bar where it executed.
class ChartTradeExecution {
  /// Creates a [ChartTradeExecution].
  const ChartTradeExecution({
    required this.id,
    required this.timestampMs,
    required this.price,
    required this.quantity,
    required this.side,
    this.note,
  });

  /// Execution identifier.
  final String id;

  /// Execution timestamp in UTC milliseconds.
  final int timestampMs;

  /// Fill price.
  final double price;

  /// Filled quantity.
  final double quantity;

  /// Buy or Sell side.
  final TradeSide side;

  /// Optional execution note/tag.
  final String? note;
}

/// Group of [ChartTradeExecution]s sharing the same candle bar/side so multiple
/// fills collapse cleanly into a single marker with a count badge.
class TradeExecutionGroup {
  /// Creates a [TradeExecutionGroup].
  const TradeExecutionGroup({
    required this.barIndex,
    required this.timestampMs,
    required this.side,
    required this.executions,
    required this.averagePrice,
    required this.totalQuantity,
  });

  /// Matched candle index in `displayCandles` (or `-1` if outside loaded bars).
  final int barIndex;

  /// Representative timestamp.
  final int timestampMs;

  /// Predominant/group side.
  final TradeSide side;

  /// Member executions in chronological order.
  final List<ChartTradeExecution> executions;

  /// Quantity-weighted average fill price.
  final double averagePrice;

  /// Total quantity across [executions].
  final double totalQuantity;

  /// Number of chevrons/fills in this group.
  int get count => executions.length;

  /// Whether a count badge should be shown (`count > 1`).
  bool get showsCounter => executions.length > 1;
}

/// Groups raw [ChartTradeExecution]s by candle bar index and side.
abstract final class TradeExecutionGrouping {
  /// Groups [executions] onto [candles] for [timeframeMs].
  static List<TradeExecutionGroup> groupByBar({
    required List<ChartTradeExecution> executions,
    required List<Candle> candles,
    required int timeframeMs,
  }) {
    if (executions.isEmpty) return const <TradeExecutionGroup>[];

    final buckets = <(int barIdx, TradeSide side), List<ChartTradeExecution>>{};

    for (final exec in executions) {
      final barIdx = _findBarIndex(candles, exec.timestampMs, timeframeMs);
      final key = (barIdx, exec.side);
      buckets.putIfAbsent(key, () => <ChartTradeExecution>[]).add(exec);
    }

    final groups = <TradeExecutionGroup>[];
    for (final entry in buckets.entries) {
      final members = entry.value
        ..sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
      var sumPQ = 0.0;
      var sumQ = 0.0;
      for (final m in members) {
        final q = m.quantity > 0 ? m.quantity : 1.0;
        sumPQ += m.price * q;
        sumQ += q;
      }
      final barIdx = entry.key.$1;
      final repTs = (barIdx >= 0 && barIdx < candles.length)
          ? candles[barIdx].timestampMs
          : members.first.timestampMs;

      groups.add(
        TradeExecutionGroup(
          barIndex: barIdx,
          timestampMs: repTs,
          side: entry.key.$2,
          executions: List<ChartTradeExecution>.unmodifiable(members),
          averagePrice: sumQ > 0 ? sumPQ / sumQ : members.first.price,
          totalQuantity: sumQ,
        ),
      );
    }

    groups.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    return groups;
  }

  static int _findBarIndex(
    List<Candle> candles,
    int timestampMs,
    int timeframeMs,
  ) {
    if (candles.isEmpty) return -1;
    var low = 0;
    var high = candles.length - 1;
    while (low <= high) {
      final mid = low + ((high - low) >> 1);
      final ts = candles[mid].timestampMs;
      if (ts == timestampMs) return mid;
      if (ts < timestampMs) {
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    // `high` is the latest candle starting before `timestampMs`.
    if (high >= 0 && timestampMs - candles[high].timestampMs < timeframeMs) {
      return high;
    }
    if (low < candles.length &&
        (candles[low].timestampMs - timestampMs).abs() < timeframeMs) {
      return low;
    }
    return high.clamp(0, candles.length - 1);
  }
}

/// Interactive horizontal price alert marker.
class ChartPriceAlert {
  /// Creates a [ChartPriceAlert].
  const ChartPriceAlert({
    required this.id,
    required this.price,
    this.condition = AlertCondition.crossing,
    this.message = 'Alert',
    this.triggered = false,
    this.draggable = true,
  });

  /// Unique alert ID.
  final String id;

  /// Trigger price level.
  final double price;

  /// Comparison condition.
  final AlertCondition condition;

  /// User label or alert message.
  final String message;

  /// Whether the alert has already fired.
  final bool triggered;

  /// Whether dragging vertically moves [price].
  final bool draggable;

  /// Returns a copy with overridden fields.
  ChartPriceAlert copyWith({
    String? id,
    double? price,
    AlertCondition? condition,
    String? message,
    bool? triggered,
    bool? draggable,
  }) {
    return ChartPriceAlert(
      id: id ?? this.id,
      price: price ?? this.price,
      condition: condition ?? this.condition,
      message: message ?? this.message,
      triggered: triggered ?? this.triggered,
      draggable: draggable ?? this.draggable,
    );
  }
}

/// Option/strategy basket leg indicator displayed on strike price.
class ChartBasketLeg {
  /// Creates a [ChartBasketLeg].
  const ChartBasketLeg({
    required this.id,
    required this.label,
    required this.strikePrice,
    required this.side,
    required this.quantity,
    this.isActive = false,
  });

  /// Leg identifier.
  final String id;

  /// Strike/contract label (e.g., `'24000 CE'`).
  final String label;

  /// Underlying/contract price level.
  final double strikePrice;

  /// Buy or Sell leg.
  final TradeSide side;

  /// Leg quantity.
  final double quantity;

  /// Whether this leg is highlighted as active.
  final bool isActive;
}
