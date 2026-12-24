import 'package:flutter/foundation.dart';

import '../controllers/candle_chart_controller.dart';
import '../indicators/indicator_controller.dart';
import '../models/candle.dart';
import '../models/chart_type.dart';
import '../trading/trade_models.dart';
import '../trading/trade_overlay_controller.dart';
import '../utils/frame_safe_notifier.dart';
import 'backtest_models.dart';
import 'script_ast.dart';
import 'script_engine.dart';

/// Built-in named script template preset.
class ScriptPreset {
  /// Creates a [ScriptPreset].
  const ScriptPreset({required this.name, required this.source});

  /// Short display title for the preset chip.
  final String name;

  /// Script DSL source code.
  final String source;
}

/// Manages user-written custom DSL indicators/strategies, automatically
/// re-evaluating on candle updates and publishing plots to [IndicatorController]
/// and backtest executions to [TradeOverlayController].
class ScriptController extends ChangeNotifier with FrameSafeNotifier {
  /// Creates a [ScriptController] bound to [chartController].
  ScriptController({
    required this.chartController,
    this.indicatorController,
    this.tradeOverlayController,
    this.scriptId = 'custom_dsl_script',
    String initialSource = '',
    bool autoRun = true,
  }) : _source = initialSource {
    chartController.addListener(_onChartChanged);
    _captureSignature();
    if (autoRun && initialSource.trim().isNotEmpty) {
      evaluate();
    }
  }

  /// Standard starter DSL scripts bundled with the editor.
  static const List<ScriptPreset> presets = <ScriptPreset>[
    ScriptPreset(
      name: 'EMA Cross Strategy',
      source:
          '''strategy('EMA Cross', overlay=true, initial_capital=100000, qty=10)
fast = ema(close, 9)
slow = ema(close, 21)
p1 = plot(fast, title='Fast 9', color=color.blue, linewidth=1.6)
p2 = plot(slow, title='Slow 21', color=color.orange, linewidth=1.6)
fill(p1, p2, color=color.blue)
if crossover(fast, slow) {
  strategy.entry('Long', 'long')
}
if crossunder(fast, slow) {
  strategy.close('Long')
}''',
    ),
    ScriptPreset(
      name: 'RSI Oscillator',
      source: '''indicator('Custom RSI', overlay=false)
r = rsi(close, 14)
plot(r, title='RSI 14', color=color.purple, linewidth=1.5)
hline(70, title='OB', color=color.red)
hline(30, title='OS', color=color.green)''',
    ),
    ScriptPreset(
      name: 'Mean Reversion',
      source: '''strategy('Bollinger Reversion', overlay=true, initial_capital=100000, qty=5)
basis = sma(close, 20)
dev = 2 * stdev(close, 20)
upper = basis + dev
lower = basis - dev
pu = plot(upper, title='Upper', color=color.red)
pl = plot(lower, title='Lower', color=color.green)
plot(basis, title='Basis', color=color.gray)
fill(pu, pl, color=color.blue)
if crossunder(close, lower) {
  strategy.entry('MR Long', 'long')
}
if crossover(close, basis) {
  strategy.close('MR Long')
}''',
    ),
    ScriptPreset(
      name: 'EMA BarColor Trend',
      source: '''indicator('EMA BarColor Trend', overlay=true)
len = input.int(20, title='EMA Length')
e = ta.ema(close, len)
plot(e, title='EMA', color=color.orange, linewidth=1.8)
if close >= e {
  barcolor(color.cyan)
} else {
  barcolor(color.purple)
}''',
    ),
    ScriptPreset(
      name: 'MACD + Supertrend',
      source: '''strategy('MACD + Supertrend', overlay=true, initial_capital=100000, qty=10)
[trend, direction] = ta.supertrend(3, 10)
[macd, signal, hist] = ta.macd(close, 12, 26, 9)
isUp = direction < 0
plot(isUp ? trend : na, title='Up', color=color.green, linewidth=1.8)
plot(isUp ? na : trend, title='Down', color=color.red, linewidth=1.8)
if isUp and ta.crossover(macd, signal)
  strategy.entry('Long', 'long')
strategy.close('Long', when=not isUp)''',
    ),
  ];

  /// Bound chart controller.
  final CandleChartController chartController;

  /// Optional indicator controller receiving plotted series/bands/levels.
  final IndicatorController? indicatorController;

  /// Optional trading overlay controller receiving backtest fill chevrons.
  final TradeOverlayController? tradeOverlayController;

  /// Identifier under which custom outputs are registered on [indicatorController].
  final String scriptId;

  String _source;
  bool _enabled = true;
  ScriptSession? _session;
  bool _compileFailed = false;
  ScriptExecutionResult? _lastResult;
  String? _lastError;

  int _lastCandleCount = -1;
  int _lastHistoryRevision = -1;
  Candle? _lastHeadCandle;
  Candle? _lastTailCandle;
  CandleChartType? _lastChartType;

  /// Current script source text.
  String get source => _source;

  /// Whether custom script output is currently applied.
  bool get enabled => _enabled;

  /// Most recent successful evaluation result.
  ScriptExecutionResult? get lastResult => _lastResult;

  /// Most recent compile/runtime error message, or `null` on clean compilation.
  String? get lastError => _lastError;

  /// Latest backtest report, if the script defined strategy entries/orders.
  BacktestReport? get backtestReport => _lastResult?.backtestReport;

  /// Diagnostic count of runs over the whole series since the last [evaluate].
  /// Live ticks and new bars normally execute only the latest bars.
  int get fullRunCount => _session?.fullRunCount ?? 0;

  /// Compiles and runs [nextSource], updating attached indicator/trade overlays.
  bool applyScript(String nextSource) {
    _source = nextSource;
    _enabled = true;
    return evaluate();
  }

  /// Clears active script outputs and backtest fills without erasing [source].
  void clearOutput() {
    _enabled = false;
    _session = null;
    _lastResult = null;
    _lastError = null;
    indicatorController?.removeCustomOutput(scriptId);
    tradeOverlayController?.setExecutions(const <ChartTradeExecution>[]);
    chartController.setBarColorOverrides(null);
    notifyListenersFrameSafe();
  }

  /// Re-evaluates [source] against current chart candles. Returns `true` if
  /// compilation and evaluation succeeded cleanly.
  bool evaluate() {
    _session = null;
    _compileFailed = false;
    if (!_enabled || _source.trim().isEmpty) {
      _lastResult = null;
      _lastError = null;
      indicatorController?.removeCustomOutput(scriptId);
      chartController.setBarColorOverrides(null);
      notifyListenersFrameSafe();
      return true;
    }

    try {
      _session = ScriptSession(
        program: ScriptParser.parseSource(_source),
        outputInstanceId: scriptId,
      );
    } catch (e) {
      _compileFailed = true;
      _lastError = e.toString();
      notifyListenersFrameSafe();
      return false;
    }
    return _run(historyChanged: false, live: false);
  }

  bool _run({required bool historyChanged, required bool live}) {
    try {
      final result = _session!.update(
        chartController.displayCandles,
        historyChanged: historyChanged,
      );
      final previous = _lastResult;
      _lastResult = result;
      _lastError = null;

      if (indicatorController != null) {
        if (result.output.series.isNotEmpty ||
            result.output.levels.isNotEmpty) {
          indicatorController!.setCustomOutput(result.output);
        } else {
          indicatorController!.removeCustomOutput(scriptId);
        }
      }

      // Republishing closes an open execution card, so skip unchanged fills.
      if (tradeOverlayController != null &&
          (!live || !_sameFills(previous?.executions, result.executions))) {
        tradeOverlayController!.setExecutions(result.executions);
      }
      chartController.setBarColorOverrides(result.barColors);

      notifyListenersFrameSafe();
      return true;
    } catch (e) {
      final message = e.toString();
      if (!live || message != _lastError) {
        _lastError = message;
        notifyListenersFrameSafe();
      }
      return false;
    }
  }

  static bool _sameFills(
    List<ChartTradeExecution>? a,
    List<ChartTradeExecution> b,
  ) {
    if (a == null || a.length != b.length) return false;
    for (var i = b.length - 1; i >= 0; i--) {
      final (x, y) = (a[i], b[i]);
      if (x.id != y.id ||
          x.timestampMs != y.timestampMs ||
          x.price != y.price ||
          x.quantity != y.quantity ||
          x.side != y.side ||
          x.note != y.note) {
        return false;
      }
    }
    return true;
  }

  void _onChartChanged() {
    final list = chartController.displayCandles;
    final head = list.isEmpty ? null : list.first;
    final tail = list.isEmpty ? null : list.last;
    final historyChanged =
        chartController.historyRevision != _lastHistoryRevision ||
        chartController.chartType != _lastChartType;
    final changed =
        historyChanged ||
        list.length != _lastCandleCount ||
        head != _lastHeadCandle ||
        tail != _lastTailCandle;
    if (!changed) return;

    _captureSignature();
    if (!_enabled || _source.trim().isEmpty || _compileFailed) return;
    if (_session == null) {
      evaluate();
    } else {
      _run(historyChanged: historyChanged, live: true);
    }
  }

  void _captureSignature() {
    final list = chartController.displayCandles;
    _lastCandleCount = list.length;
    _lastHistoryRevision = chartController.historyRevision;
    _lastHeadCandle = list.isEmpty ? null : list.first;
    _lastTailCandle = list.isEmpty ? null : list.last;
    _lastChartType = chartController.chartType;
  }

  @override
  void dispose() {
    chartController.removeListener(_onChartChanged);
    super.dispose();
  }
}
