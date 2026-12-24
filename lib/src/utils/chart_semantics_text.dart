import '../controllers/candle_chart_controller.dart';
import '../models/candle.dart';
import '../trading/trade_models.dart';

/// Builds the spoken descriptions used by the chart's semantics nodes.
abstract final class ChartSemanticsText {
  static const List<String> _months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// Formats [value] like the price axis (honoring a custom formatter).
  static String price(CandleChartController chart, double value) {
    final formatter = chart.config.priceFormatter;
    return formatter != null
        ? formatter(value)
        : value.toStringAsFixed(chart.config.decimalPlaces);
  }

  /// Formats a quantity without rounding away fractional sizes.
  static String quantity(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();

  /// One-line summary: symbol, timeframe, last price, and change.
  static String summary(CandleChartController chart, String? symbol) {
    final name = symbol == null || symbol.isEmpty
        ? 'Price chart'
        : '$symbol price chart';
    final tf = chart.timeframe;
    final head = '$name, ${tf.value} ${tf.unit.name} timeframe';
    final candles = chart.displayCandles;
    if (candles.isEmpty) return '$head, no data';

    final last = candles.last;
    final base = candles.length >= 2
        ? candles[candles.length - 2].close
        : last.open;
    final diff = last.close - base;
    final change = diff == 0
        ? 'unchanged'
        : '${diff > 0 ? 'up' : 'down'} ${price(chart, diff.abs())}'
              '${base.abs() > 1e-9 ? ', ${(diff / base * 100).abs().toStringAsFixed(2)} percent' : ''}';
    return '$head, last price ${price(chart, last.close)}, $change';
  }

  /// Exchange-local date/time and OHLCV readout for [candle].
  static String candle(CandleChartController chart, Candle candle) {
    final local = DateTime.fromMillisecondsSinceEpoch(
      candle.timestampMs +
          (chart.marketHours?.utcOffsetMinutes ?? 0) *
              Duration.millisecondsPerMinute,
      isUtc: true,
    );
    String two(int v) => v.toString().padLeft(2, '0');
    final time = switch (chart.timeframe.unit) {
      TimeframeUnit.second =>
        ' ${two(local.hour)}:${two(local.minute)}:${two(local.second)}',
      TimeframeUnit.minute ||
      TimeframeUnit.hour => ' ${two(local.hour)}:${two(local.minute)}',
      TimeframeUnit.day || TimeframeUnit.week || TimeframeUnit.month => '',
    };
    return '${_months[local.month - 1]} ${local.day} ${local.year}$time, '
        'open ${price(chart, candle.open)}, '
        'high ${price(chart, candle.high)}, '
        'low ${price(chart, candle.low)}, '
        'close ${price(chart, candle.close)}'
        '${candle.volume > 0 ? ', volume ${quantity(candle.volume)}' : ''}';
  }

  /// Describes a working [order].
  static String order(CandleChartController chart, ChartTradeOrder order) =>
      '${order.side == TradeSide.buy ? 'Buy' : 'Sell'} ${order.label} order, '
      '${quantity(order.quantity)} at ${price(chart, order.price)}';

  /// Describes an open [position] with live P&L and attached SL/TP.
  static String position(
    CandleChartController chart,
    ChartTradePosition position,
  ) {
    final last = chart.latestCandle?.close;
    final pnl = last == null ? null : position.unrealizedPnl(last);
    return <String>[
      '${position.side == TradeSide.buy ? 'Long' : 'Short'} position '
          '${position.label}',
      '${quantity(position.quantity)} at average '
          '${price(chart, position.averagePrice)}',
      if (pnl != null)
        'unrealized ${pnl >= 0 ? 'profit' : 'loss'} '
            '${pnl.abs().toStringAsFixed(chart.config.decimalPlaces)}',
      if (position.stopLossPrice != null)
        'stop loss ${price(chart, position.stopLossPrice!)}',
      if (position.takeProfitPrice != null)
        'take profit ${price(chart, position.takeProfitPrice!)}',
    ].join(', ');
  }

  /// Describes a price [alert].
  static String alert(CandleChartController chart, ChartPriceAlert alert) =>
      'Price alert ${alert.message}, ${alert.condition.name} '
      '${price(chart, alert.price)}${alert.triggered ? ', triggered' : ''}';
}
