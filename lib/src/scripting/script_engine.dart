import 'dart:math' as math;
import 'dart:ui';

import '../indicators/indicator_models.dart';
import '../indicators/window_indicators.dart';
import '../models/candle.dart';
import '../trading/trade_models.dart';
import 'backtest_models.dart';
import 'script_ast.dart';
import 'script_studies.dart';

/// Compiles and evaluates custom Pine-inspired scripts over OHLCV [Candle]s,
/// generating plot outputs (`plot`, `hline`, `fill`) and optional backtested
/// strategy fills & metrics (`strategy.entry`, `strategy.close`, `strategy.exit`).
class ScriptEngine {
  /// Compiles [source] and executes it against [candles].
  ///
  /// Throws [ScriptCompileException] on syntax/compile errors.
  static ScriptExecutionResult run({
    required String source,
    required List<Candle> candles,
    String outputInstanceId = 'custom_script',
  }) {
    final program = ScriptParser.parseSource(source);
    return executeProgram(
      program: program,
      candles: candles,
      outputInstanceId: outputInstanceId,
    );
  }

  /// Executes a pre-parsed [ScriptProgram] over [candles].
  static ScriptExecutionResult executeProgram({
    required ScriptProgram program,
    required List<Candle> candles,
    String outputInstanceId = 'custom_script',
  }) {
    final vm = _ScriptVm(
      program: program,
      candles: candles,
      outputInstanceId: outputInstanceId,
    );
    return vm.run();
  }
}

/// Runs one parsed script repeatedly over a live candle series.
///
/// The first [update] executes every bar. Later calls keep the state before
/// the latest bar and execute only that bar plus any new ones, producing the
/// same result as [ScriptEngine.executeProgram] over the whole series.
class ScriptSession {
  /// Creates a [ScriptSession] for [program].
  ScriptSession({
    required this.program,
    this.outputInstanceId = 'custom_script',
  });

  /// Parsed script to run.
  final ScriptProgram program;

  /// Identifier assigned to the generated output.
  final String outputInstanceId;

  _ScriptVm? _vm;
  int _fullRunCount = 0;

  /// Diagnostic count of runs that executed the whole series.
  int get fullRunCount => _fullRunCount;

  /// Brings the script up to date with [candles].
  ///
  /// Set [historyChanged] when bars before the previous latest bar may differ
  /// (see `CandleChartController.historyRevision`).
  ScriptExecutionResult update(
    List<Candle> candles, {
    bool historyChanged = false,
  }) {
    var vm = _vm;
    if (vm == null || historyChanged || !vm.canContinueWith(candles)) {
      _fullRunCount++;
      vm = _vm = _ScriptVm(
        program: program,
        candles: candles,
        outputInstanceId: outputInstanceId,
      );
    } else {
      vm.candles = candles;
    }
    return vm.run();
  }
}

class _PlotTrack {
  _PlotTrack({
    required this.id,
    required this.title,
    required this.color,
    required this.style,
    required this.strokeWidth,
    required int length,
  }) : values = List<double?>.filled(length, null, growable: true);

  final String id;
  final String title;
  final Color color;
  final IndicatorPlotStyle style;
  final double strokeWidth;
  final List<double?> values;
}

class _OpenPosition {
  _OpenPosition({
    required this.entryId,
    required this.side,
    required this.quantity,
    required this.entryBarIndex,
    required this.entryTimestampMs,
    required this.entryPrice,
  });

  final String entryId;
  final TradeSide side;
  final double quantity;
  final int entryBarIndex;
  final int entryTimestampMs;
  final double entryPrice;
  double? stopPrice;
  double? limitPrice;
  String? exitId;

  _OpenPosition clone() =>
      _OpenPosition(
          entryId: entryId,
          side: side,
          quantity: quantity,
          entryBarIndex: entryBarIndex,
          entryTimestampMs: entryTimestampMs,
          entryPrice: entryPrice,
        )
        ..stopPrice = stopPrice
        ..limitPrice = limitPrice
        ..exitId = exitId;
}

class _TaState {
  final List<double> inputs = <double>[];
  double priceSum = 0.0;
  double weight = 0.0;
  int? day;
  double prevEma = double.nan;
  double prevRma = double.nan;
  double avgGain = double.nan;
  double avgLoss = double.nan;
  final List<double> prevLeft = <double>[];
  final List<double> prevRight = <double>[];

  /// Captures the current state and returns a function restoring it. Lists only
  /// ever grow, so their lengths are enough.
  void Function() save() {
    final inputCount = inputs.length;
    final leftCount = prevLeft.length;
    final rightCount = prevRight.length;
    final (prices, weights, lastDay, ema, rma, gain, loss) = (
      priceSum,
      weight,
      day,
      prevEma,
      prevRma,
      avgGain,
      avgLoss,
    );
    return () {
      inputs.length = inputCount;
      prevLeft.length = leftCount;
      prevRight.length = rightCount;
      priceSum = prices;
      weight = weights;
      day = lastDay;
      prevEma = ema;
      prevRma = rma;
      avgGain = gain;
      avgLoss = loss;
    };
  }
}

/// Drops entries added to the insertion-ordered [map] after it had [count].
void _truncateMap<K, V>(Map<K, V> map, int count) {
  if (map.length <= count) return;
  map.keys.skip(count).toList().forEach(map.remove);
}

class _ScriptVm {
  _ScriptVm({
    required this.program,
    required this.candles,
    required this.outputInstanceId,
  });

  final ScriptProgram program;
  List<Candle> candles;
  final String outputInstanceId;

  String _title = 'Custom Script';
  bool _overlay = true;
  bool _isStrategy = false;
  double _initialCapital = 100000.0;
  double _defaultQty = 1.0;
  double _commissionPct = 0.0;

  final Map<String, Object?> _vars = <String, Object?>{};
  final Set<ScriptAssignStmt> _initialized = <ScriptAssignStmt>{};
  final Map<String, List<Object?>> _varHistory = <String, List<Object?>>{};
  final Map<(ScriptCallExpr, int), _TaState> _taStates =
      <(ScriptCallExpr, int), _TaState>{};
  final Map<Object, CandleStudy<Object>> _studies =
      <Object, CandleStudy<Object>>{};

  final Map<String, _PlotTrack> _plots = <String, _PlotTrack>{};
  final List<String> _plotOrder = <String>[];
  final Map<String, IndicatorHorizontalLevel> _levels =
      <String, IndicatorHorizontalLevel>{};
  final Map<String, IndicatorCloudBand> _bands = <String, IndicatorCloudBand>{};
  List<Color?>? _barColors;
  bool _hasBarColors = false;

  // Backtest simulation state
  double _realizedCash = 0.0;
  _OpenPosition? _openPos;
  final List<BacktestTrade> _trades = <BacktestTrade>[];
  final List<ChartTradeExecution> _executions = <ChartTradeExecution>[];
  final List<double> _equityCurve = <double>[];
  int _execCounter = 0;

  // Resuming: restores the state before the latest bar, so it can be redone.
  void Function()? _undoLatestBar;
  int _latestBar = 0;
  int _latestTimeMs = 0;
  int _firstTimeMs = 0;
  int _executingBar = 0;

  /// Set when a script did something an incremental run cannot reproduce.
  bool _needsFullRuns = false;

  /// Failure on a bar that will not change, so retrying is pointless.
  (Object, StackTrace)? _permanentFailure;

  /// Whether [next] extends or updates the latest bar of the executed series.
  bool canContinueWith(List<Candle> next) =>
      !_needsFullRuns &&
      (_undoLatestBar != null || _permanentFailure != null) &&
      next.length > _latestBar &&
      next.first.timestampMs == _firstTimeMs &&
      next[_latestBar].timestampMs == _latestTimeMs;

  void _executeBars() {
    final failure = _permanentFailure;
    if (failure != null) Error.throwWithStackTrace(failure.$1, failure.$2);

    final n = candles.length;
    var bar = 0;
    final undo = _undoLatestBar;
    if (undo != null) {
      undo();
      _undoLatestBar = null;
      bar = _latestBar;
      for (final track in _plots.values) {
        _growTo(track.values, n);
      }
      for (final history in _varHistory.values) {
        _growTo(history, n);
      }
      if (_barColors != null) _growTo(_barColors!, n);
    }
    _firstTimeMs = candles.first.timestampMs;
    _latestBar = n - 1;
    _latestTimeMs = candles[n - 1].timestampMs;

    for (; bar < n; bar++) {
      if (bar == n - 1) _undoLatestBar = _saveBefore(bar);
      _executingBar = bar;
      try {
        _executeBar(bar);
      } catch (error, stack) {
        if (bar < n - 1) _permanentFailure = (error, stack);
        rethrow;
      }
    }
  }

  static void _growTo(List<Object?> list, int length) {
    while (list.length < length) {
      list.add(null);
    }
  }

  void Function() _saveBefore(int bar) {
    final (title, overlay, isStrategy) = (_title, _overlay, _isStrategy);
    final (capital, qty, commission) = (
      _initialCapital,
      _defaultQty,
      _commissionPct,
    );
    final vars = Map<String, Object?>.of(_vars);
    final restoreTa = <void Function()>[
      for (final state in _taStates.values) state.save(),
    ];
    final restoreStudies = <void Function()>[
      for (final study in _studies.values) study.save(),
    ];
    final initialized = _initialized.toSet();
    final historyCount = _varHistory.length;
    final plotCount = _plots.length;
    final levelCount = _levels.length;
    final bandCount = _bands.length;
    final hasBarColors = _hasBarColors;
    final cash = _realizedCash;
    final position = _openPos?.clone();
    final tradeCount = _trades.length;
    final executionCount = _executions.length;
    final equityCount = _equityCurve.length;
    final execCounter = _execCounter;

    return () {
      _title = title;
      _overlay = overlay;
      _isStrategy = isStrategy;
      _initialCapital = capital;
      _defaultQty = qty;
      _commissionPct = commission;
      _vars
        ..clear()
        ..addAll(vars);
      _initialized.retainAll(initialized);
      _truncateMap(_taStates, restoreTa.length);
      for (final restore in restoreTa) {
        restore();
      }
      _truncateMap(_studies, restoreStudies.length);
      for (final restore in restoreStudies) {
        restore();
      }
      _truncateMap(_varHistory, historyCount);
      for (final history in _varHistory.values) {
        history[bar] = null;
      }
      _truncateMap(_plots, plotCount);
      _plotOrder.length = plotCount;
      for (final track in _plots.values) {
        track.values[bar] = null;
      }
      _truncateMap(_levels, levelCount);
      _truncateMap(_bands, bandCount);
      _hasBarColors = hasBarColors;
      _barColors?[bar] = null;
      _realizedCash = cash;
      _openPos = position;
      _trades.length = tradeCount;
      _executions.length = executionCount;
      _equityCurve.length = equityCount;
      _execCounter = execCounter;
    };
  }

  void _executeBar(int bar) {
    // Check intrabar stop/limit exits on existing position before evaluating bar signals.
    if (_isStrategy && _openPos != null) {
      _checkPendingExits(bar);
    }

    for (final stmt in program.statements) {
      _execStmt(stmt, bar);
    }

    if (_isStrategy) {
      final c = candles[bar];
      var unrealized = 0.0;
      final pos = _openPos;
      if (pos != null) {
        final delta = c.close - pos.entryPrice;
        unrealized = pos.side == TradeSide.buy
            ? delta * pos.quantity
            : -delta * pos.quantity;
      }
      _equityCurve.add(_initialCapital + _realizedCash + unrealized);
    }
  }

  ScriptExecutionResult run() {
    final n = candles.length;
    if (n == 0) {
      return ScriptExecutionResult(
        title: _title,
        overlay: _overlay,
        output: IndicatorOutput(
          instanceId: outputInstanceId,
          type: IndicatorType.sma,
          title: _title,
          placement: _overlay
              ? IndicatorPlacement.overlay
              : IndicatorPlacement.subchart,
          series: const <IndicatorPlotSeries>[],
        ),
      );
    }

    _executeBars();

    final series = <IndicatorPlotSeries>[
      for (final id in _plotOrder)
        IndicatorPlotSeries(
          id: _plots[id]!.id,
          label: _plots[id]!.title,
          values: List<double?>.unmodifiable(_plots[id]!.values),
          color: _plots[id]!.color,
          style: _plots[id]!.style,
          strokeWidth: _plots[id]!.strokeWidth,
        ),
    ];

    final output = IndicatorOutput(
      instanceId: outputInstanceId,
      type: _overlay ? IndicatorType.sma : IndicatorType.rsi,
      title: _title,
      placement: _overlay
          ? IndicatorPlacement.overlay
          : IndicatorPlacement.subchart,
      series: series,
      bands: _bands.values.toList(growable: false),
      levels: _levels.values.toList(growable: false),
    );

    BacktestReport? report;
    if (_isStrategy) {
      report = _buildReport();
    }

    return ScriptExecutionResult(
      title: _title,
      overlay: _overlay,
      output: output,
      executions: List<ChartTradeExecution>.unmodifiable(_executions),
      barColors: _hasBarColors && _barColors != null
          ? List<Color?>.unmodifiable(_barColors!)
          : null,
      backtestReport: report,
    );
  }

  void _execStmt(ScriptStmt stmt, int bar) {
    switch (stmt) {
      case ScriptAssignStmt():
        // A `var` declaration keeps its value after the first time it runs.
        final val = stmt.isPersistent && _initialized.contains(stmt)
            ? _vars[stmt.name]
            : _evalExpr(stmt.value, bar);
        if (stmt.isPersistent) _initialized.add(stmt);
        _assign(stmt.name, val, bar);

      case ScriptTupleAssignStmt(:final names, :final value):
        final values = _evalCall(value, bar);
        if (values is! List<double> || values.length != names.length) {
          final count = values is List<double> ? values.length : 1;
          _failCall(
            value,
            'returns ${count == 1 ? 'one value' : '$count values'}, but '
            '[${names.join(', ')}] has ${names.length}.',
          );
        }
        for (final (i, name) in names.indexed) {
          if (name != '_') _assign(name, values[i], bar);
        }

      case ScriptIfStmt():
        final cond = _toBool(_evalExpr(stmt.condition, bar));
        final branch = cond ? stmt.thenBranch : stmt.elseBranch;
        for (final s in branch) {
          _execStmt(s, bar);
        }

      case ScriptExprStmt():
        _evalExpr(stmt.expr, bar);
    }
  }

  void _assign(String name, Object? value, int bar) {
    _vars[name] = value;
    final history = _varHistory.putIfAbsent(
      name,
      () => List<Object?>.filled(candles.length, null, growable: true),
    );
    history[bar] = value;
  }

  Never _failCall(ScriptCallExpr call, String problem) =>
      throw ScriptCompileException(
        '"${call.callee}" $problem',
        line: call.line,
        column: call.column,
      );

  Object? _evalExpr(ScriptExpr expr, int bar) {
    switch (expr) {
      case ScriptLiteralExpr():
        return expr.value;

      case ScriptVarExpr():
        return _resolveVar(expr.name, bar);

      case ScriptUnaryExpr():
        final v = _evalExpr(expr.operand, bar);
        return switch (expr.op) {
          '-' => _toDouble(v) * -1.0,
          '+' => _toDouble(v),
          '!' => !_toBool(v),
          _ => null,
        };

      case ScriptBinaryExpr():
        if (expr.op == '&&') {
          if (!_toBool(_evalExpr(expr.left, bar))) return false;
          return _toBool(_evalExpr(expr.right, bar));
        }
        if (expr.op == '||') {
          if (_toBool(_evalExpr(expr.left, bar))) return true;
          return _toBool(_evalExpr(expr.right, bar));
        }
        final l = _evalExpr(expr.left, bar);
        final r = _evalExpr(expr.right, bar);
        return _evalBinary(expr.op, l, r);

      case ScriptTernaryExpr():
        final cond = _toBool(_evalExpr(expr.condition, bar));
        return _evalExpr(cond ? expr.thenExpr : expr.elseExpr, bar);

      case ScriptIndexExpr():
        final offset = _toDouble(_evalExpr(expr.offset, bar)).round();
        final targetBar = bar - offset;
        // Reading ahead means later bars can change earlier results.
        if (targetBar > bar) _needsFullRuns = true;
        if (targetBar < 0 || targetBar >= candles.length) {
          return double.nan;
        }
        final target = expr.target;
        if (target is ScriptVarExpr) {
          final hist = _varHistory[target.name];
          if (hist != null) return hist[targetBar] ?? double.nan;
          return _resolveVar(target.name, targetBar);
        }
        return _evalExpr(target, targetBar);

      case ScriptCallExpr():
        final result = _evalCall(expr, bar);
        if (result is List<double>) {
          _failCall(
            expr,
            'returns ${result.length} values. Assign them to names first, '
            'like [a, b] = ${expr.callee}(...).',
          );
        }
        return result;
    }
  }

  Object? _resolveVar(String name, int bar) {
    if (bar < 0 || bar >= candles.length) return double.nan;
    final c = candles[bar];
    switch (name) {
      case 'open':
        return c.open;
      case 'high':
        return c.high;
      case 'low':
        return c.low;
      case 'close':
        return c.close;
      case 'volume':
        return c.volume;
      case 'hl2':
        return c.hl2;
      case 'hlc3':
        return c.hlc3;
      case 'ohlc4':
        return c.ohlc4;
      case 'bar_index':
        return bar.toDouble();
      case 'time':
        return c.timestampMs.toDouble();
      case 'ta.tr':
        return trueRangeAt(candles, bar);
      case 'ta.obv':
        return _study<double>('obv', bar, obvStep);
      case 'ta.cvd':
        return _study<double>('cvd', bar, cvdStep);
      case 'ta.vwap':
        return _dailyVwap(bar);
      case 'strategy.long':
        return 'long';
      case 'strategy.short':
        return 'short';
      case 'color.red':
        return const Color(0xFFEF4444);
      case 'color.green':
        return const Color(0xFF16A34A);
      case 'color.blue':
        return const Color(0xFF38BDF8);
      case 'color.orange':
        return const Color(0xFFF59E0B);
      case 'color.purple':
        return const Color(0xFFA855F7);
      case 'color.cyan':
        return const Color(0xFF06B6D4);
      case 'color.yellow':
        return const Color(0xFFEAB308);
      case 'color.white':
        return const Color(0xFFF8FAFC);
      case 'color.gray':
        return const Color(0xFF94A3B8);
      case 'plot.style_line':
        return IndicatorPlotStyle.line;
      case 'plot.style_stepline':
        return IndicatorPlotStyle.stepLine;
      case 'plot.style_histogram':
        return IndicatorPlotStyle.histogram;
      case 'plot.style_circles':
      case 'plot.style_dots':
        return IndicatorPlotStyle.dots;
      default:
        return _vars.containsKey(name) ? _vars[name] : double.nan;
    }
  }

  Object? _evalBinary(String op, Object? l, Object? r) {
    if (op == '+' && (l is String || r is String)) {
      return '${l ?? ''}${r ?? ''}';
    }
    if (op == '==' || op == '!=') {
      final equal = (l is num && r is num)
          ? (l.isNaN && r.isNaN ? true : l == r)
          : l == r;
      return op == '==' ? equal : !equal;
    }

    final a = _toDouble(l);
    final b = _toDouble(r);
    return switch (op) {
      '+' => a + b,
      '-' => a - b,
      '*' => a * b,
      '/' => b == 0.0 ? double.nan : a / b,
      '%' => b == 0.0 ? double.nan : a % b,
      '<' => a < b,
      '<=' => a <= b,
      '>' => a > b,
      '>=' => a >= b,
      _ => double.nan,
    };
  }

  Object? _arg(
    ScriptCallExpr call,
    int bar,
    int posIndex, [
    String? named,
    Object? defaultValue,
  ]) {
    if (named != null) {
      for (final a in call.args) {
        if (a.name == named) return _evalExpr(a.value, bar);
      }
    }
    var positionalCount = 0;
    for (final a in call.args) {
      if (a.name == null) {
        if (positionalCount == posIndex) return _evalExpr(a.value, bar);
        positionalCount++;
      }
    }
    return defaultValue;
  }

  Object? _evalCall(ScriptCallExpr call, int bar) {
    switch (call.callee) {
      case 'indicator':
        if (bar == 0) {
          final title = _arg(call, bar, 0, 'title')?.toString();
          if (title != null && title.isNotEmpty) _title = title;
          final ov = _arg(call, bar, 1, 'overlay');
          if (ov is bool) _overlay = ov;
        }
        return null;

      case 'strategy':
        _isStrategy = true;
        if (bar == 0) {
          final title = _arg(call, bar, 0, 'title')?.toString();
          if (title != null && title.isNotEmpty) _title = title;
          final ov = _arg(call, bar, 1, 'overlay');
          if (ov is bool) _overlay = ov;
          final cap = _arg(call, bar, -1, 'initial_capital');
          if (cap is num && cap > 0) _initialCapital = cap.toDouble();
          final qty = _arg(call, bar, -1, 'qty');
          if (qty is num && qty > 0) _defaultQty = qty.toDouble();
          final comm = _arg(call, bar, -1, 'commission_pct');
          if (comm is num && comm >= 0) _commissionPct = comm.toDouble();
        }
        return null;

      case 'plot':
        final plotId = 'plot_${call.line}_${call.column}';
        final track = _plots.putIfAbsent(plotId, () {
          _plotOrder.add(plotId);
          final title =
              _arg(call, bar, 1, 'title')?.toString() ??
              'Plot ${_plotOrder.length}';
          final colorArg = _arg(call, bar, 2, 'color');
          final color = colorArg is Color
              ? colorArg
              : const <Color>[
                  Color(0xFF38BDF8),
                  Color(0xFFF59E0B),
                  Color(0xFFA855F7),
                  Color(0xFF10B981),
                ][(_plotOrder.length - 1) % 4];
          final widthArg = _arg(call, bar, 3, 'linewidth');
          final width = widthArg is num && widthArg > 0
              ? widthArg.toDouble()
              : 1.5;
          final styleArg = _arg(call, bar, 4, 'style');
          final style = styleArg is IndicatorPlotStyle
              ? styleArg
              : IndicatorPlotStyle.line;
          return _PlotTrack(
            id: plotId,
            title: title,
            color: color,
            style: style,
            strokeWidth: width,
            length: candles.length,
          );
        });
        final v = _toDouble(_arg(call, bar, 0, 'series'));
        // `plot(...)[1]` writes to an earlier bar, which undo does not cover.
        if (bar != _executingBar) _needsFullRuns = true;
        track.values[bar] = v.isFinite ? v : null;
        return plotId;

      case 'hline':
        final levelId = 'hline_${call.line}_${call.column}';
        if (!_levels.containsKey(levelId)) {
          final price = _toDouble(_arg(call, bar, 0, 'price', 0.0));
          final title = _arg(call, bar, 1, 'title')?.toString();
          final colorArg = _arg(call, bar, 2, 'color');
          final color = colorArg is Color ? colorArg : const Color(0xFF64748B);
          _levels[levelId] = IndicatorHorizontalLevel(
            value: price.isFinite ? price : 0.0,
            color: color,
            label: title,
          );
        }
        return levelId;

      case 'fill':
        final bandId = 'fill_${call.line}_${call.column}';
        if (!_bands.containsKey(bandId)) {
          final p1 = _arg(call, bar, 0, 'plot1')?.toString();
          final p2 = _arg(call, bar, 1, 'plot2')?.toString();
          final idx1 = p1 == null ? -1 : _plotOrder.indexOf(p1);
          final idx2 = p2 == null ? -1 : _plotOrder.indexOf(p2);
          if (idx1 >= 0 && idx2 >= 0) {
            final colorArg = _arg(call, bar, 2, 'color');
            final color = colorArg is Color
                ? colorArg.withValues(alpha: 0.16)
                : const Color(0x2838BDF8);
            _bands[bandId] = IndicatorCloudBand(
              upperSeriesIndex: idx1,
              lowerSeriesIndex: idx2,
              fillColor: color,
            );
          }
        }
        return null;

      case 'strategy.entry':
        _isStrategy = true;
        final id = _arg(call, bar, 0, 'id', 'Order')?.toString() ?? 'Order';
        final dirArg = _arg(call, bar, 1, 'direction', 'long');
        final isLong = switch (dirArg) {
          bool b => b,
          String s => s.toLowerCase() != 'short' && s.toLowerCase() != 'sell',
          _ => true,
        };
        final when = _toBool(_arg(call, bar, 3, 'when', true));
        if (!when) return null;
        final qtyArg = _arg(call, bar, 2, 'qty');
        final qty = qtyArg is num && qtyArg > 0
            ? qtyArg.toDouble()
            : _defaultQty;
        _enterPosition(
          entryId: id,
          side: isLong ? TradeSide.buy : TradeSide.sell,
          qty: qty,
          bar: bar,
        );
        return null;

      case 'strategy.close':
        _isStrategy = true;
        final id = _arg(call, bar, 0, 'id')?.toString();
        final when = _toBool(_arg(call, bar, 1, 'when', true));
        if (!when || _openPos == null) return null;
        if (id == null || id.isEmpty || _openPos!.entryId == id) {
          _closePosition(bar: bar, price: candles[bar].close, reason: 'close');
        }
        return null;

      case 'strategy.close_all':
        _isStrategy = true;
        final when = _toBool(_arg(call, bar, 0, 'when', true));
        if (when && _openPos != null) {
          _closePosition(
            bar: bar,
            price: candles[bar].close,
            reason: 'close_all',
          );
        }
        return null;

      case 'strategy.exit':
        _isStrategy = true;
        final exitId = _arg(call, bar, 0, 'id', 'Exit')?.toString() ?? 'Exit';
        final fromEntry = _arg(call, bar, 1, 'from_entry')?.toString();
        final pos = _openPos;
        if (pos == null) return null;
        if (fromEntry != null &&
            fromEntry.isNotEmpty &&
            pos.entryId != fromEntry) {
          return null;
        }
        final stopArg = _arg(call, bar, -1, 'stop');
        final limitArg = _arg(call, bar, -1, 'limit');
        final profitPts = _arg(call, bar, -1, 'profit');
        final lossPts = _arg(call, bar, -1, 'loss');
        pos.exitId = exitId;
        if (stopArg is num && stopArg.isFinite) {
          pos.stopPrice = stopArg.toDouble();
        } else if (lossPts is num && lossPts.isFinite) {
          pos.stopPrice = pos.side == TradeSide.buy
              ? pos.entryPrice - lossPts.toDouble()
              : pos.entryPrice + lossPts.toDouble();
        }
        if (limitArg is num && limitArg.isFinite) {
          pos.limitPrice = limitArg.toDouble();
        } else if (profitPts is num && profitPts.isFinite) {
          pos.limitPrice = pos.side == TradeSide.buy
              ? pos.entryPrice + profitPts.toDouble()
              : pos.entryPrice - profitPts.toDouble();
        }
        return null;

      case 'sma' || 'ta.sma':
        return _taSma(call, bar);
      case 'ema' || 'ta.ema':
        return _taEma(call, bar);
      case 'wma' || 'ta.wma':
        return _taWma(call, bar);
      case 'rma' || 'ta.rma':
        return _taRma(call, bar);
      case 'rsi' || 'ta.rsi':
        return _taRsi(call, bar);
      case 'atr' || 'ta.atr':
        return _taAtr(call, bar);
      case 'stdev' || 'ta.stdev':
        return _taStdev(call, bar);
      case 'highest' || 'ta.highest':
        return _taHighest(call, bar);
      case 'lowest' || 'ta.lowest':
        return _taLowest(call, bar);
      case 'crossover' || 'ta.crossover':
        return _taCross(call, bar, over: true);
      case 'crossunder' || 'ta.crossunder':
        return _taCross(call, bar, over: false);
      case 'change' || 'ta.change':
        return _taChange(call, bar);
      case 'mom' || 'ta.mom':
        return _taChange(call, bar, fallbackLen: 10);
      case 'roc' || 'ta.roc':
        return _taRoc(call, bar);
      case 'tr' || 'ta.tr':
        return trueRangeAt(candles, bar);
      case 'dema' || 'ta.dema':
        return _taDema(call, bar);
      case 'tema' || 'ta.tema':
        return _taTema(call, bar);
      case 'hma' || 'ta.hma':
        return _taHma(call, bar);
      case 'macd' || 'ta.macd':
        return _taMacd(call, bar);
      case 'bb' || 'ta.bb':
        return _taBollinger(call, bar);
      case 'kc' || 'ta.kc':
        return _taKeltner(call, bar);
      case 'stoch' || 'ta.stoch':
        return _taStoch(call, bar);
      case 'cci' || 'ta.cci':
        return _taCci(call, bar);
      case 'mfi' || 'ta.mfi':
        return _taMfi(call, bar);
      case 'vwap' || 'ta.vwap':
        return _taVwap(call, bar);
      case 'obv' || 'ta.obv':
        _bind(call, bar, const <(String, double?)>[]);
        return _study<double>('obv', bar, obvStep);
      case 'cvd' || 'ta.cvd':
        _bind(call, bar, const <(String, double?)>[]);
        return _study<double>('cvd', bar, cvdStep);
      case 'supertrend' || 'ta.supertrend':
        return _taSupertrend(call, bar);
      case 'sar' || 'ta.sar':
        return _taSar(call, bar);
      case 'dmi' || 'ta.dmi':
        final dmi = _taDmi(call, bar);
        return <double>[dmi.plusDi, dmi.minusDi, dmi.adx];
      case 'adx' || 'ta.adx':
        return _taAdx(call, bar);
      case 'donchian' || 'ta.donchian':
        return _taDonchian(call, bar);
      case 'ichimoku' || 'ta.ichimoku':
        return _taIchimoku(call, bar);
      case 'pivots' || 'ta.pivots':
        return _taPivots(call, bar);
      case 'autofib' || 'ta.autofib':
        return _taAutoFib(call, bar);
      case 'vwma' || 'ta.vwma':
        return _taVwma(call, bar);
      case 'wpr' || 'ta.wpr':
        final length = _windowLength(call, bar, 14);
        return williamsRAt(candles, bar, length) ?? double.nan;
      case 'aroon' || 'ta.aroon':
        final aroon = aroonAt(candles, bar, _windowLength(call, bar, 14));
        return <double>[aroon?.up ?? double.nan, aroon?.down ?? double.nan];
      case 'cmf' || 'ta.cmf':
        final length = _windowLength(call, bar, 20);
        return chaikinMoneyFlowAt(candles, bar, length) ?? double.nan;
      case 'chop' || 'ta.chop':
        final length = math.max(2, _windowLength(call, bar, 14));
        return choppinessAt(candles, bar, length) ?? double.nan;
      case 'ao' || 'ta.ao':
        final [fast, slow] = _bind(call, bar, const <(String, double?)>[
          ('fastlen', 5.0),
          ('slowlen', 34.0),
        ]);
        return awesomeOscillatorAt(
              candles,
              bar,
              _length(fast),
              _length(slow),
            ) ??
            double.nan;
      case 'trix' || 'ta.trix':
        return _taTrix(call, bar);
      case 'stochrsi' || 'ta.stochrsi':
        return _taStochRsi(call, bar);

      case 'barcolor':
        final colorArg = _arg(call, bar, 0, 'color');
        if (colorArg is Color) {
          if (bar != _executingBar) _needsFullRuns = true;
          _barColors ??= List<Color?>.filled(
            candles.length,
            null,
            growable: true,
          );
          _barColors![bar] = colorArg;
          _hasBarColors = true;
        }
        return null;

      case 'input' ||
          'input.int' ||
          'input.float' ||
          'input.source' ||
          'input.bool' ||
          'input.string':
        return _arg(call, bar, 0, 'defval');

      case 'abs' || 'math.abs':
        return _toDouble(_arg(call, bar, 0)).abs();
      case 'sqrt' || 'math.sqrt':
        final x = _toDouble(_arg(call, bar, 0));
        return x >= 0 && x.isFinite ? math.sqrt(x) : double.nan;
      case 'pow' || 'math.pow':
        return math
            .pow(_toDouble(_arg(call, bar, 0)), _toDouble(_arg(call, bar, 1)))
            .toDouble();
      case 'floor' || 'math.floor':
        final x = _toDouble(_arg(call, bar, 0));
        return x.isFinite ? x.floorToDouble() : double.nan;
      case 'ceil' || 'math.ceil':
        final x = _toDouble(_arg(call, bar, 0));
        return x.isFinite ? x.ceilToDouble() : double.nan;
      case 'min' || 'math.min':
        return math.min(
          _toDouble(_arg(call, bar, 0)),
          _toDouble(_arg(call, bar, 1)),
        );
      case 'max' || 'math.max':
        return math.max(
          _toDouble(_arg(call, bar, 0)),
          _toDouble(_arg(call, bar, 1)),
        );
      case 'round' || 'math.round':
        final v = _toDouble(_arg(call, bar, 0));
        return v.isFinite ? v.roundToDouble() : double.nan;
      case 'nz':
        final x = _toDouble(_arg(call, bar, 0));
        final fb = _toDouble(_arg(call, bar, 1, null, 0.0));
        return x.isFinite ? x : fb;
      case 'na':
        final x = _evalExpr(call.args.first.value, bar);
        return x == null || (x is num && x.isNaN);
      case 'iff':
        final c = _toBool(_arg(call, bar, 0));
        return c ? _arg(call, bar, 1) : _arg(call, bar, 2);

      default:
        throw ScriptCompileException(
          'Unknown function "${call.callee}".',
          line: call.line,
          column: call.column,
        );
    }
  }

  // -------------------------------------------------------------------------
  // Technical Analysis Built-ins (Incremental per call-site)
  // -------------------------------------------------------------------------

  /// State of [call]. Indicators made of several averages use one [slot] each.
  _TaState _stateFor(ScriptCallExpr call, [int slot = 0]) =>
      _taStates.putIfAbsent((call, slot), _TaState.new);

  int _lenArg(ScriptCallExpr call, int bar, [int pos = 1, int fallback = 14]) {
    final v = _toDouble(_arg(call, bar, pos, 'length', fallback.toDouble()));
    if (!v.isFinite || v < 1) return 1;
    return v.round();
  }

  double _taSma(ScriptCallExpr call, int bar) => _smaStep(
    _stateFor(call),
    _toDouble(_arg(call, bar, 0, 'source')),
    _lenArg(call, bar),
  );

  double _smaStep(_TaState st, double val, int len) {
    st.inputs.add(val);
    if (st.inputs.length < len) return double.nan;
    var sum = 0.0;
    for (var k = st.inputs.length - len; k < st.inputs.length; k++) {
      final x = st.inputs[k];
      if (!x.isFinite) return double.nan;
      sum += x;
    }
    return sum / len;
  }

  double _taEma(ScriptCallExpr call, int bar) => _emaStep(
    _stateFor(call),
    _toDouble(_arg(call, bar, 0, 'source')),
    _lenArg(call, bar),
  );

  double _emaStep(_TaState st, double val, int len) {
    st.inputs.add(val);
    if (!val.isFinite) return double.nan;
    if (st.prevEma.isNaN) {
      if (st.inputs.length < len) return double.nan;
      var sum = 0.0;
      for (var k = st.inputs.length - len; k < st.inputs.length; k++) {
        if (!st.inputs[k].isFinite) return double.nan;
        sum += st.inputs[k];
      }
      st.prevEma = sum / len;
      return st.prevEma;
    }
    final alpha = 2.0 / (len + 1.0);
    st.prevEma = alpha * val + (1.0 - alpha) * st.prevEma;
    return st.prevEma;
  }

  double _taRma(ScriptCallExpr call, int bar) {
    final st = _stateFor(call);
    final val = _toDouble(_arg(call, bar, 0, 'source'));
    final len = _lenArg(call, bar);
    st.inputs.add(val);
    if (!val.isFinite) return double.nan;
    if (st.prevRma.isNaN) {
      if (st.inputs.length < len) return double.nan;
      var sum = 0.0;
      for (var k = st.inputs.length - len; k < st.inputs.length; k++) {
        if (!st.inputs[k].isFinite) return double.nan;
        sum += st.inputs[k];
      }
      st.prevRma = sum / len;
      return st.prevRma;
    }
    final alpha = 1.0 / len;
    st.prevRma = alpha * val + (1.0 - alpha) * st.prevRma;
    return st.prevRma;
  }

  double _taWma(ScriptCallExpr call, int bar) => _wmaStep(
    _stateFor(call),
    _toDouble(_arg(call, bar, 0, 'source')),
    _lenArg(call, bar),
  );

  double _wmaStep(_TaState st, double val, int len) {
    st.inputs.add(val);
    if (st.inputs.length < len) return double.nan;
    final denom = len * (len + 1) * 0.5;
    var weighted = 0.0;
    for (var k = 0; k < len; k++) {
      final x = st.inputs[st.inputs.length - len + k];
      if (!x.isFinite) return double.nan;
      weighted += x * (k + 1);
    }
    return weighted / denom;
  }

  double _taRsi(ScriptCallExpr call, int bar) => _rsiStep(
    _stateFor(call),
    _toDouble(_arg(call, bar, 0, 'source')),
    _lenArg(call, bar),
  );

  double _rsiStep(_TaState st, double val, int len) {
    st.inputs.add(val);
    final count = st.inputs.length;
    if (count <= 1 || !val.isFinite) return double.nan;
    final prev = st.inputs[count - 2];
    if (!prev.isFinite) return double.nan;
    final change = val - prev;
    final gain = math.max(0.0, change);
    final loss = math.max(0.0, -change);

    if (st.avgGain.isNaN) {
      if (count <= len) return double.nan;
      var sumG = 0.0;
      var sumL = 0.0;
      for (var k = count - len; k < count; k++) {
        final d = st.inputs[k] - st.inputs[k - 1];
        if (!d.isFinite) return double.nan;
        sumG += math.max(0.0, d);
        sumL += math.max(0.0, -d);
      }
      st.avgGain = sumG / len;
      st.avgLoss = sumL / len;
    } else {
      st.avgGain = (st.avgGain * (len - 1) + gain) / len;
      st.avgLoss = (st.avgLoss * (len - 1) + loss) / len;
    }

    if (st.avgLoss == 0.0) return 100.0;
    final rs = st.avgGain / st.avgLoss;
    return 100.0 - (100.0 / (1.0 + rs));
  }

  double _taAtr(ScriptCallExpr call, int bar) =>
      _atrStep(_stateFor(call), bar, _lenArg(call, bar, 0));

  double _atrStep(_TaState st, int bar, int len) {
    final tr = trueRangeAt(candles, bar);
    st.inputs.add(tr);
    if (st.prevRma.isNaN) {
      if (st.inputs.length < len) return double.nan;
      var sum = 0.0;
      for (var k = st.inputs.length - len; k < st.inputs.length; k++) {
        sum += st.inputs[k];
      }
      st.prevRma = sum / len;
      return st.prevRma;
    }
    st.prevRma = (st.prevRma * (len - 1) + tr) / len;
    return st.prevRma;
  }

  double _taStdev(ScriptCallExpr call, int bar) => _stdevStep(
    _stateFor(call),
    _toDouble(_arg(call, bar, 0, 'source')),
    _lenArg(call, bar),
  );

  double _stdevStep(_TaState st, double val, int len) {
    st.inputs.add(val);
    if (st.inputs.length < len) return double.nan;
    var sum = 0.0;
    for (var k = st.inputs.length - len; k < st.inputs.length; k++) {
      final x = st.inputs[k];
      if (!x.isFinite) return double.nan;
      sum += x;
    }
    final mean = sum / len;
    var sq = 0.0;
    for (var k = st.inputs.length - len; k < st.inputs.length; k++) {
      final d = st.inputs[k] - mean;
      sq += d * d;
    }
    return math.sqrt(sq / len);
  }

  double _taHighest(ScriptCallExpr call, int bar) => _highestStep(
    _stateFor(call),
    _toDouble(_arg(call, bar, 0, 'source')),
    _lenArg(call, bar),
  );

  double _highestStep(_TaState st, double val, int len) {
    st.inputs.add(val);
    if (st.inputs.length < len) return double.nan;
    var best = -double.infinity;
    for (var k = st.inputs.length - len; k < st.inputs.length; k++) {
      final x = st.inputs[k];
      if (!x.isFinite) return double.nan;
      if (x > best) best = x;
    }
    return best;
  }

  double _taLowest(ScriptCallExpr call, int bar) => _lowestStep(
    _stateFor(call),
    _toDouble(_arg(call, bar, 0, 'source')),
    _lenArg(call, bar),
  );

  double _lowestStep(_TaState st, double val, int len) {
    st.inputs.add(val);
    if (st.inputs.length < len) return double.nan;
    var best = double.infinity;
    for (var k = st.inputs.length - len; k < st.inputs.length; k++) {
      final x = st.inputs[k];
      if (!x.isFinite) return double.nan;
      if (x < best) best = x;
    }
    return best;
  }

  bool _taCross(ScriptCallExpr call, int bar, {required bool over}) {
    final st = _stateFor(call);
    final a = _toDouble(_arg(call, bar, 0));
    final b = _toDouble(_arg(call, bar, 1));
    st.prevLeft.add(a);
    st.prevRight.add(b);
    if (st.prevLeft.length < 2) return false;
    final prevA = st.prevLeft[st.prevLeft.length - 2];
    final prevB = st.prevRight[st.prevRight.length - 2];
    if (!a.isFinite || !b.isFinite || !prevA.isFinite || !prevB.isFinite) {
      return false;
    }
    return over ? (prevA <= prevB && a > b) : (prevA >= prevB && a < b);
  }

  double _taChange(ScriptCallExpr call, int bar, {int fallbackLen = 1}) {
    final st = _stateFor(call);
    final val = _toDouble(_arg(call, bar, 0, 'source'));
    final len = _lenArg(call, bar, 1, fallbackLen);
    st.inputs.add(val);
    final prevIdx = st.inputs.length - 1 - len;
    if (prevIdx < 0) return double.nan;
    final prev = st.inputs[prevIdx];
    return val.isFinite && prev.isFinite ? val - prev : double.nan;
  }

  double _taRoc(ScriptCallExpr call, int bar) {
    final st = _stateFor(call);
    final val = _toDouble(_arg(call, bar, 0, 'source'));
    final len = _lenArg(call, bar, 1, 9);
    st.inputs.add(val);
    final prevIdx = st.inputs.length - 1 - len;
    if (prevIdx < 0) return double.nan;
    final prev = st.inputs[prevIdx];
    if (!val.isFinite || !prev.isFinite || prev.abs() < 1e-12) {
      return double.nan;
    }
    return ((val - prev) / prev) * 100.0;
  }

  // -------------------------------------------------------------------------
  // The chart's own indicators
  // -------------------------------------------------------------------------

  /// Evaluates the arguments of [call] in the order of [params], given as
  /// `(name, default)` with a `null` default for required ones. Checks them
  /// strictly: `ta.cci(20)` would otherwise be the CCI of the constant 20.
  List<double> _bind(
    ScriptCallExpr call,
    int bar,
    List<(String, double?)> params,
  ) {
    final values = List<double?>.filled(params.length, null);
    var position = 0;
    for (final arg in call.args) {
      final index = arg.name == null
          ? position++
          : params.indexWhere((p) => p.$1 == arg.name);
      if (index < 0 || index >= params.length) _failArguments(call, params);
      values[index] = _toDouble(_evalExpr(arg.value, bar));
    }
    return <double>[
      for (final (i, (_, fallback)) in params.indexed)
        values[i] ?? fallback ?? _failArguments(call, params),
    ];
  }

  Never _failArguments(ScriptCallExpr call, List<(String, double?)> params) {
    final expected = <String>[
      for (final (name, fallback) in params)
        fallback == null ? name : '$name=$fallback'.replaceAll('.0', ''),
    ].join(', ');
    _failCall(call, 'expects ($expected).');
  }

  static int _length(double value) =>
      value.isFinite && value >= 1 ? value.round() : 1;

  /// Value of a candle-based indicator at [bar]. [key] is the call, or a name
  /// for indicators without arguments. [params] may not change between bars,
  /// because every change would mean recomputing the whole history.
  S _study<S extends Object>(
    Object key,
    int bar,
    CandleStudyStep<S> step, [
    List<double> params = const <double>[],
  ]) {
    final study = _studies.putIfAbsent(
      key,
      () => CandleStudy<S>(params, step),
    ) as CandleStudy<S>;
    for (var i = 0; i < params.length; i++) {
      if (params[i] != study.params[i]) {
        _failCall(
          key as ScriptCallExpr,
          'needs arguments that are the same number on every bar.',
        );
      }
    }
    return study.at(candles, bar);
  }

  double _taDema(ScriptCallExpr call, int bar) {
    final [source, length] = _bind(call, bar, _sourceAndLength);
    final len = _length(length);
    final e1 = _emaStep(_stateFor(call), source, len);
    final e2 = _emaStep(_stateFor(call, 1), e1, len);
    return 2.0 * e1 - e2;
  }

  double _taTema(ScriptCallExpr call, int bar) {
    final [source, length] = _bind(call, bar, _sourceAndLength);
    final len = _length(length);
    final e1 = _emaStep(_stateFor(call), source, len);
    final e2 = _emaStep(_stateFor(call, 1), e1, len);
    final e3 = _emaStep(_stateFor(call, 2), e2, len);
    return 3.0 * e1 - 3.0 * e2 + e3;
  }

  double _taHma(ScriptCallExpr call, int bar) {
    final [source, length] = _bind(call, bar, _sourceAndLength);
    final len = _length(length);
    final half = _wmaStep(_stateFor(call), source, math.max(1, len ~/ 2));
    final full = _wmaStep(_stateFor(call, 1), source, len);
    return _wmaStep(
      _stateFor(call, 2),
      2.0 * half - full,
      math.sqrt(len).round(),
    );
  }

  List<double> _taMacd(ScriptCallExpr call, int bar) {
    final [source, fast, slow, signal] = _bind(
      call,
      bar,
      const <(String, double?)>[
        ('source', null),
        ('fastlen', null),
        ('slowlen', null),
        ('siglen', null),
      ],
    );
    final macd =
        _emaStep(_stateFor(call), source, _length(fast)) -
        _emaStep(_stateFor(call, 1), source, _length(slow));
    final line = _emaStep(_stateFor(call, 2), macd, _length(signal));
    return <double>[macd, line, macd - line];
  }

  List<double> _taBollinger(ScriptCallExpr call, int bar) {
    final [source, length, mult] = _bind(call, bar, const <(String, double?)>[
      ('source', null),
      ('length', null),
      ('mult', 2.0),
    ]);
    final len = _length(length);
    final middle = _smaStep(_stateFor(call), source, len);
    final width = mult * _stdevStep(_stateFor(call, 1), source, len);
    return <double>[middle, middle + width, middle - width];
  }

  List<double> _taKeltner(ScriptCallExpr call, int bar) {
    final [source, length, mult] = _bind(call, bar, const <(String, double?)>[
      ('source', null),
      ('length', null),
      ('mult', 1.5),
    ]);
    final len = _length(length);
    final middle = _emaStep(_stateFor(call), source, len);
    final width = mult * _atrStep(_stateFor(call, 1), bar, len);
    return <double>[middle, middle + width, middle - width];
  }

  double _taStoch(ScriptCallExpr call, int bar) {
    final [source, high, low, length] = _bind(
      call,
      bar,
      const <(String, double?)>[
        ('source', null),
        ('high', null),
        ('low', null),
        ('length', null),
      ],
    );
    final len = _length(length);
    final top = _highestStep(_stateFor(call), high, len);
    final bottom = _lowestStep(_stateFor(call, 1), low, len);
    final range = top - bottom;
    return range <= 1e-12 ? 50.0 : (source - bottom) / range * 100.0;
  }

  double _taCci(ScriptCallExpr call, int bar) {
    final [source, length] = _bind(call, bar, _sourceAndLength);
    final len = _length(length);
    final st = _stateFor(call);
    final mean = _smaStep(st, source, len);
    if (mean.isNaN) return double.nan;
    var deviation = 0.0;
    for (var k = st.inputs.length - len; k < st.inputs.length; k++) {
      deviation += (st.inputs[k] - mean).abs();
    }
    deviation /= len;
    return deviation <= 1e-12 ? 0.0 : (source - mean) / (0.015 * deviation);
  }

  double _taMfi(ScriptCallExpr call, int bar) {
    final [source, length] = _bind(call, bar, _sourceAndLength);
    final len = _length(length);
    // Money flow of each bar, signed by the direction of the source.
    final st = _stateFor(call);
    final last = st.inputs.isEmpty ? double.nan : st.inputs.last;
    st.inputs.add(source);
    final flows = st.prevLeft
      ..add(
        last.isNaN
            ? double.nan
            : source.compareTo(last).sign * source * weightOf(candles[bar]),
      );
    if (flows.length <= len) return double.nan;
    var positive = 0.0;
    var negative = 0.0;
    for (var k = flows.length - len; k < flows.length; k++) {
      final flow = flows[k];
      if (!flow.isFinite) return double.nan;
      flow > 0 ? positive += flow : negative -= flow;
    }
    return negative <= 1e-12
        ? 100.0
        : 100.0 - 100.0 / (1.0 + positive / negative);
  }

  double _dailyVwap(int bar) {
    final state = _study('vwap', bar, vwapStep);
    return state.priceSum / state.weight;
  }

  double _taVwap(ScriptCallExpr call, int bar) {
    if (call.args.isEmpty) return _dailyVwap(bar);
    final [source] = _bind(call, bar, const <(String, double?)>[
      ('source', null),
    ]);
    final st = _stateFor(call);
    final day = dayOf(candles[bar]);
    if (st.day != day) {
      st
        ..day = day
        ..priceSum = 0.0
        ..weight = 0.0;
    }
    if (source.isFinite) {
      final weight = weightOf(candles[bar]);
      st
        ..priceSum += source * weight
        ..weight += weight;
    }
    return st.weight > 0 ? st.priceSum / st.weight : double.nan;
  }

  List<double> _taSupertrend(ScriptCallExpr call, int bar) {
    final params = _bind(call, bar, const <(String, double?)>[
      ('factor', 3.0),
      ('atrPeriod', 10.0),
    ]);
    final step = supertrendStep(params[0], _length(params[1]));
    final state = _study(call, bar, step, params);
    if (state.atr.isNaN) return const <double>[double.nan, double.nan];
    return state.isUp
        ? <double>[state.lower, -1.0]
        : <double>[state.upper, 1.0];
  }

  double _taSar(ScriptCallExpr call, int bar) {
    final params = _bind(call, bar, const <(String, double?)>[
      ('start', 0.02),
      ('inc', 0.02),
      ('max', 0.2),
    ]);
    final step = sarStep(params[0], params[1], params[2]);
    return _study(call, bar, step, params).sar;
  }

  DmiState _taDmi(ScriptCallExpr call, int bar) {
    final params = _bind(call, bar, const <(String, double?)>[
      ('diLength', 14.0),
      ('adxSmoothing', 14.0),
    ]);
    final step = dmiStep(_length(params[0]), _length(params[1]));
    return _study(call, bar, step, params);
  }

  double _taAdx(ScriptCallExpr call, int bar) {
    final params = _bind(call, bar, const <(String, double?)>[
      ('length', 14.0),
    ]);
    final len = _length(params[0]);
    return _study(call, bar, dmiStep(len, len), params).adx;
  }

  /// Middle, high and low of the last [length] candles.
  List<double> _candleChannel(int bar, double length) {
    final range = candleRange(candles, bar, _length(length));
    return range == null
        ? const <double>[double.nan, double.nan, double.nan]
        : <double>[(range.high + range.low) * 0.5, range.high, range.low];
  }

  List<double> _taDonchian(ScriptCallExpr call, int bar) {
    final [length] = _bind(call, bar, const <(String, double?)>[
      ('length', 20.0),
    ]);
    return _candleChannel(bar, length);
  }

  List<double> _taIchimoku(ScriptCallExpr call, int bar) {
    final [conversion, base, spanB] = _bind(
      call,
      bar,
      const <(String, double?)>[
        ('conversion', 9.0),
        ('base', 26.0),
        ('spanB', 52.0),
      ],
    );
    final tenkan = _candleChannel(bar, conversion).first;
    final kijun = _candleChannel(bar, base).first;
    return <double>[
      tenkan,
      kijun,
      (tenkan + kijun) * 0.5,
      _candleChannel(bar, spanB).first,
    ];
  }

  /// Pivot, R1, S1, R2 and S2 from the day before.
  List<double> _taPivots(ScriptCallExpr call, int bar) {
    _bind(call, bar, const <(String, double?)>[]);
    final day = _study('pivots', bar, pivotStep).last;
    if (day == null) return List<double>.filled(5, double.nan);
    final pivot = (day.high + day.low + day.close) / 3.0;
    final range = day.high - day.low;
    return <double>[
      pivot,
      2.0 * pivot - day.low,
      2.0 * pivot - day.high,
      pivot + range,
      pivot - range,
    ];
  }

  /// Retracement levels 0, 0.382, 0.5, 0.618 and 1 of the last bars' range.
  List<double> _taAutoFib(ScriptCallExpr call, int bar) {
    final [lookback] = _bind(call, bar, const <(String, double?)>[
      ('lookback', 50.0),
    ]);
    final range = candleRange(
      candles,
      bar,
      _length(lookback),
      allowPartial: true,
    )!;
    final (from, to) = range.highIsLater
        ? (range.low, range.high)
        : (range.high, range.low);
    return <double>[
      for (final ratio in const <double>[0.0, 0.382, 0.5, 0.618, 1.0])
        to + (from - to) * ratio,
    ];
  }

  /// The only argument of an indicator that reads the last few candles.
  int _windowLength(ScriptCallExpr call, int bar, double fallback) => _length(
    _bind(call, bar, <(String, double?)>[('length', fallback)]).single,
  );

  double _taVwma(ScriptCallExpr call, int bar) {
    final [source, length] = _bind(call, bar, _sourceAndLength);
    final len = _length(length);
    final st = _stateFor(call);
    final volumes = st.prevLeft..add(candles[bar].volume);
    final mean = _smaStep(st, source, len);
    if (mean.isNaN) return double.nan;
    var weighted = 0.0;
    var volume = 0.0;
    for (var k = volumes.length - len; k < volumes.length; k++) {
      weighted += st.inputs[k] * volumes[k];
      volume += volumes[k];
    }
    return volume > 0 ? weighted / volume : mean;
  }

  double _taTrix(ScriptCallExpr call, int bar) {
    final [source, length] = _bind(call, bar, _sourceAndLength);
    final len = _length(length);
    final e1 = _emaStep(_stateFor(call), source, len);
    final e2 = _emaStep(_stateFor(call, 1), e1, len);
    final last = _stateFor(call, 2).prevEma;
    final e3 = _emaStep(_stateFor(call, 2), e2, len);
    return last.abs() < 1e-12 ? 0.0 : (e3 - last) / last.abs() * 10000.0;
  }

  /// %K and %D of the RSI's place in its own recent range.
  List<double> _taStochRsi(ScriptCallExpr call, int bar) {
    final [source, rsiLength, stochLength, smoothK, smoothD] = _bind(
      call,
      bar,
      const <(String, double?)>[
        ('source', null),
        ('rsiLength', 14.0),
        ('stochLength', 14.0),
        ('smoothK', 3.0),
        ('smoothD', 3.0),
      ],
    );
    final rsi = _rsiStep(_stateFor(call), source, _length(rsiLength));
    final len = _length(stochLength);
    final top = _highestStep(_stateFor(call, 1), rsi, len);
    final bottom = _lowestStep(_stateFor(call, 2), rsi, len);
    final range = top - bottom;
    final raw = range <= 1e-12 ? 50.0 : (rsi - bottom) / range * 100.0;
    final k = _smaStep(_stateFor(call, 3), raw, _length(smoothK));
    return <double>[k, _smaStep(_stateFor(call, 4), k, _length(smoothD))];
  }

  static const List<(String, double?)> _sourceAndLength = <(String, double?)>[
    ('source', null),
    ('length', null),
  ];

  // -------------------------------------------------------------------------
  // Strategy Simulator & Report Builder
  // -------------------------------------------------------------------------

  void _checkPendingExits(int bar) {
    final pos = _openPos;
    if (pos == null) return;
    final c = candles[bar];
    if (pos.stopPrice != null) {
      final hitStop = pos.side == TradeSide.buy
          ? c.low <= pos.stopPrice!
          : c.high >= pos.stopPrice!;
      if (hitStop) {
        _closePosition(bar: bar, price: pos.stopPrice!, reason: 'stop');
        return;
      }
    }
    if (pos.limitPrice != null) {
      final hitLimit = pos.side == TradeSide.buy
          ? c.high >= pos.limitPrice!
          : c.low <= pos.limitPrice!;
      if (hitLimit) {
        _closePosition(bar: bar, price: pos.limitPrice!, reason: 'limit');
      }
    }
  }

  void _enterPosition({
    required String entryId,
    required TradeSide side,
    required double qty,
    required int bar,
  }) {
    final c = candles[bar];
    final existing = _openPos;
    if (existing != null) {
      if (existing.side == side) return; // Already positioned in same direction
      _closePosition(bar: bar, price: c.close, reason: 'reversal');
    }
    _openPos = _OpenPosition(
      entryId: entryId,
      side: side,
      quantity: qty,
      entryBarIndex: bar,
      entryTimestampMs: c.timestampMs,
      entryPrice: c.close,
    );
    _executions.add(
      ChartTradeExecution(
        id: 'dsl_exec_${++_execCounter}',
        timestampMs: c.timestampMs,
        price: c.close,
        quantity: qty,
        side: side,
        note: 'Entry: $entryId',
      ),
    );
  }

  void _closePosition({
    required int bar,
    required double price,
    required String reason,
  }) {
    final pos = _openPos;
    if (pos == null) return;
    final c = candles[bar];
    final delta = price - pos.entryPrice;
    final rawPnl = pos.side == TradeSide.buy
        ? delta * pos.quantity
        : -delta * pos.quantity;
    final notional = (pos.entryPrice + price) * pos.quantity;
    final commission = notional * (_commissionPct / 100.0);
    final netPnl = rawPnl - commission;
    final entryNotional = pos.entryPrice * pos.quantity;
    final retPct = entryNotional > 0 ? (netPnl / entryNotional) * 100.0 : 0.0;

    _realizedCash += netPnl;
    _trades.add(
      BacktestTrade(
        entryId: pos.entryId,
        side: pos.side,
        quantity: pos.quantity,
        entryBarIndex: pos.entryBarIndex,
        exitBarIndex: bar,
        entryTimestampMs: pos.entryTimestampMs,
        exitTimestampMs: c.timestampMs,
        entryPrice: pos.entryPrice,
        exitPrice: price,
        pnl: netPnl,
        returnPercent: retPct,
        commissionPaid: commission,
        exitReason: reason,
      ),
    );
    _executions.add(
      ChartTradeExecution(
        id: 'dsl_exec_${++_execCounter}',
        timestampMs: c.timestampMs,
        price: price,
        quantity: pos.quantity,
        side: pos.side == TradeSide.buy ? TradeSide.sell : TradeSide.buy,
        note: 'Exit ($reason): ${pos.entryId}',
      ),
    );
    _openPos = null;
  }

  BacktestReport _buildReport() {
    final finalEq = _equityCurve.isEmpty ? _initialCapital : _equityCurve.last;
    final netProfit = finalEq - _initialCapital;
    final netProfitPct = _initialCapital > 0
        ? (netProfit / _initialCapital) * 100.0
        : 0.0;

    var grossProfit = 0.0;
    var grossLoss = 0.0;
    var wins = 0;
    var losses = 0;
    for (final t in _trades) {
      if (t.pnl > 0) {
        wins++;
        grossProfit += t.pnl;
      } else {
        losses++;
        grossLoss += t.pnl.abs();
      }
    }

    final winRate = _trades.isEmpty ? 0.0 : wins / _trades.length;
    final profitFactor = grossLoss > 0
        ? grossProfit / grossLoss
        : (grossProfit > 0 ? double.infinity : 0.0);

    var peak = _initialCapital;
    var maxDd = 0.0;
    var maxDdPct = 0.0;
    for (final eq in _equityCurve) {
      if (eq > peak) peak = eq;
      final dd = peak - eq;
      if (dd > maxDd) maxDd = dd;
      final ddPct = peak > 0 ? (dd / peak) * 100.0 : 0.0;
      if (ddPct > maxDdPct) maxDdPct = ddPct;
    }

    return BacktestReport(
      strategyTitle: _title,
      initialCapital: _initialCapital,
      finalEquity: finalEq,
      netProfit: netProfit,
      netProfitPercent: netProfitPct,
      grossProfit: grossProfit,
      grossLoss: grossLoss,
      totalTrades: _trades.length,
      winningTrades: wins,
      losingTrades: losses,
      winRate: winRate,
      profitFactor: profitFactor,
      maxDrawdown: maxDd,
      maxDrawdownPercent: maxDdPct,
      trades: List<BacktestTrade>.unmodifiable(_trades),
      equityCurve: List<double>.unmodifiable(_equityCurve),
      executions: List<ChartTradeExecution>.unmodifiable(_executions),
    );
  }

  double _toDouble(Object? v) {
    if (v is num) return v.toDouble();
    if (v is bool) return v ? 1.0 : 0.0;
    return double.nan;
  }

  bool _toBool(Object? v) {
    if (v is bool) return v;
    if (v is num) return v.isFinite && v != 0.0;
    if (v is String) return v.isNotEmpty;
    return false;
  }
}
