import 'package:flutter/widgets.dart';

import '../core/axis_calculator.dart';
import '../trading/trade_models.dart';
import '../trading/trade_overlay_controller.dart';

/// Pure-`widgets.dart` detail card shown when a grouped execution marker is
/// tapped on the chart.
class TradeExecutionDetailsCard extends StatelessWidget {
  /// Creates a [TradeExecutionDetailsCard].
  const TradeExecutionDetailsCard({
    super.key,
    required this.tradeController,
    this.decimalPlaces = 2,
    this.backgroundColor = const Color(0xFF111827),
    this.borderColor = const Color(0xFF262E3D),
    this.foregroundColor = const Color(0xFFE2E8F0),
    this.buyColor = const Color(0xFF16A34A),
    this.sellColor = const Color(0xFFEF4444),
  });

  /// Trading overlay controller providing [selectedExecutionGroup].
  final TradeOverlayController tradeController;

  /// Price formatting precision.
  final int decimalPlaces;

  /// Card fill color.
  final Color backgroundColor;

  /// Card border color.
  final Color borderColor;

  /// Default text color.
  final Color foregroundColor;

  /// Buy badge color.
  final Color buyColor;

  /// Sell badge color.
  final Color sellColor;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: tradeController,
      builder: (BuildContext context, _) {
        final group = tradeController.selectedExecutionGroup;
        if (group == null) return const SizedBox.shrink();

        final sideColor = group.side == TradeSide.buy ? buyColor : sellColor;
        final sideLabel = group.side == TradeSide.buy ? 'BUY' : 'SELL';

        return Container(
          constraints: const BoxConstraints(maxWidth: 260),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    '$sideLabel (${group.count} fills)',
                    style: TextStyle(
                      color: sideColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    key: const ValueKey<String>('close_exec_details'),
                    onTap: () => tradeController.selectExecutionGroup(null),
                    child: Text(
                      '×',
                      style: TextStyle(color: foregroundColor, fontSize: 15),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Avg: ${AxisTickCalculator.formatPrice(group.averagePrice, decimalPlaces: decimalPlaces)} · Qty: ${group.totalQuantity.toStringAsFixed(0)}',
                style: TextStyle(
                  color: foregroundColor.withValues(alpha: 0.85),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 6),
              for (final exec in group.executions.take(5))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '• ${exec.quantity.toStringAsFixed(0)} @ ${AxisTickCalculator.formatPrice(exec.price, decimalPlaces: decimalPlaces)}${exec.note != null ? ' (${exec.note})' : ''}',
                    style: TextStyle(color: foregroundColor, fontSize: 11),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
