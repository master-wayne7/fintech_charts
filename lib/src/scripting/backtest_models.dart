import 'dart:ui';

import '../indicators/indicator_models.dart';
import '../trading/trade_models.dart';

/// Closed round-trip trade recorded during a DSL strategy backtest.
class BacktestTrade {
  /// Creates a [BacktestTrade].
  const BacktestTrade({
    required this.entryId,
    required this.side,
    required this.quantity,
    required this.entryBarIndex,
    required this.exitBarIndex,
    required this.entryTimestampMs,
    required this.exitTimestampMs,
    required this.entryPrice,
    required this.exitPrice,
    required this.pnl,
    required this.returnPercent,
    this.commissionPaid = 0.0,
    this.exitReason = 'close',
  });

  /// Strategy entry identifier (e.g. `'Long'`).
  final String entryId;

  /// Entry direction (`buy` = long, `sell` = short).
  final TradeSide side;

  /// Executed quantity.
  final double quantity;

  /// Bar index of entry execution.
  final int entryBarIndex;

  /// Bar index of exit execution.
  final int exitBarIndex;

  /// Entry bar timestamp in UTC milliseconds.
  final int entryTimestampMs;

  /// Exit bar timestamp in UTC milliseconds.
  final int exitTimestampMs;

  /// Fill price at entry.
  final double entryPrice;

  /// Fill price at exit.
  final double exitPrice;

  /// Net realized profit/loss after commissions.
  final double pnl;

  /// Return on position notional in percent.
  final double returnPercent;

  /// Total round-trip commission deducted.
  final double commissionPaid;

  /// Reason the trade exited (e.g. `'close'`, `'reversal'`, `'stop'`, `'limit'`).
  final String exitReason;

  /// Whether the trade closed profitably.
  bool get isWinner => pnl > 0;
}

/// Summary metrics and equity curve produced by a DSL strategy backtest.
class BacktestReport {
  /// Creates a [BacktestReport].
  const BacktestReport({
    required this.strategyTitle,
    required this.initialCapital,
    required this.finalEquity,
    required this.netProfit,
    required this.netProfitPercent,
    required this.grossProfit,
    required this.grossLoss,
    required this.totalTrades,
    required this.winningTrades,
    required this.losingTrades,
    required this.winRate,
    required this.profitFactor,
    required this.maxDrawdown,
    required this.maxDrawdownPercent,
    required this.trades,
    required this.equityCurve,
    required this.executions,
  });

  /// Strategy name from `strategy(...)`.
  final String strategyTitle;

  /// Starting account capital.
  final double initialCapital;

  /// Ending account equity after closing/marking open positions.
  final double finalEquity;

  /// `finalEquity - initialCapital`.
  final double netProfit;

  /// Percentage return over [initialCapital].
  final double netProfitPercent;

  /// Sum of positive closed trade P&Ls.
  final double grossProfit;

  /// Positive magnitude of summed losing closed trade P&Ls.
  final double grossLoss;

  /// Total number of closed trades.
  final int totalTrades;

  /// Count of winning closed trades (`pnl > 0`).
  final int winningTrades;

  /// Count of non-winning closed trades (`pnl <= 0`).
  final int losingTrades;

  /// Ratio of winning trades to total trades in `[0.0, 1.0]`.
  final double winRate;

  /// `grossProfit / grossLoss` (`double.infinity` if `grossLoss == 0` and `grossProfit > 0`).
  final double profitFactor;

  /// Maximum peak-to-trough equity drop in currency units.
  final double maxDrawdown;

  /// Maximum peak-to-trough equity drop in percent `[0..100]`.
  final double maxDrawdownPercent;

  /// Closed round-trip trade ledger.
  final List<BacktestTrade> trades;

  /// Account equity at each bar close (`candles.length` entries).
  final List<double> equityCurve;

  /// Bar-by-bar entry & exit fills formatted as [ChartTradeExecution] markers.
  final List<ChartTradeExecution> executions;
}

/// Combined output produced by compiling and executing a chart script over a
/// candle series.
class ScriptExecutionResult {
  /// Creates a [ScriptExecutionResult].
  const ScriptExecutionResult({
    required this.title,
    required this.overlay,
    required this.output,
    this.executions = const <ChartTradeExecution>[],
    this.barColors,
    this.backtestReport,
  });

  /// Script title from `indicator(...)` or `strategy(...)`.
  final String title;

  /// Whether plots target the main price pane (`true`) or a sub-pane (`false`).
  final bool overlay;

  /// Computed indicator series, cloud bands, and horizontal levels ready for
  /// `IndicatorController.setCustomOutput`.
  final IndicatorOutput output;

  /// Strategy fill markers (empty for pure indicators).
  final List<ChartTradeExecution> executions;

  /// Optional per-bar candle colors populated by `barcolor(...)`.
  final List<Color?>? barColors;

  /// Backtest performance report (`null` when the script contains no strategy).
  final BacktestReport? backtestReport;
}
