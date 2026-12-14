import 'dart:math' as math;
import 'dart:ui';

import '../indicators/indicator_models.dart';
import '../models/candle.dart';
import '../trading/trade_models.dart';
import 'backtest_models.dart';
import 'script_ast.dart';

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

class _PlotTrack {
  _PlotTrack({
    required this.id,
    required this.title,
    required this.color,
    required this.style,
    required this.strokeWidth,
    required int length,
  }) : values = List<double?>.filled(length, null);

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
}

class _TaState {
  final List<double> inputs = <double>[];
  double runningSum = 0.0;
  double prevEma = double.nan;
  double prevRma = double.nan;
  double avgGain = double.nan;
  double avgLoss = double.nan;
  final List<double> prevLeft = <double>[];
  final List<double> prevRight = <double>[];
}

class _ScriptVm {
  _ScriptVm({
    required this.program,
    required this.candles,
    required this.outputInstanceId,
  });

  final ScriptProgram program;
  final List<Candle> candles;
  final String outputInstanceId;

  String _title = 'Custom Script';
  bool _overlay = true;
  bool _isStrategy = false;
  double _initialCapital = 100000.0;
  double _defaultQty = 1.0;
  double _commissionPct = 0.0;

  final Map<String, Object?> _vars = <String, Object?>{};
  final Map<String, List<Object?>> _varHistory = <String, List<Object?>>{};
  final Map<ScriptCallExpr, _TaState> _taStates = <ScriptCallExpr, _TaState>{};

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

    for (var bar = 0; bar < n; bar++) {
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
        final val = _evalExpr(stmt.value, bar);
        _vars[stmt.name] = val;
        final hist = _varHistory.putIfAbsent(
          stmt.name,
          () => List<Object?>.filled(candles.length, null),
        );
        hist[bar] = val;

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
        return _evalCall(expr, bar);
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
        return _computeTrueRange(bar);

      case 'barcolor':
        final colorArg = _arg(call, bar, 0, 'color');
        if (colorArg is Color) {
          _barColors ??= List<Color?>.filled(candles.length, null);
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

  _TaState _stateFor(ScriptCallExpr call) =>
      _taStates.putIfAbsent(call, _TaState.new);

  int _lenArg(ScriptCallExpr call, int bar, [int pos = 1, int fallback = 14]) {
    final v = _toDouble(_arg(call, bar, pos, 'length', fallback.toDouble()));
    if (!v.isFinite || v < 1) return 1;
    return v.round();
  }

  double _taSma(ScriptCallExpr call, int bar) {
    final st = _stateFor(call);
    final val = _toDouble(_arg(call, bar, 0, 'source'));
    final len = _lenArg(call, bar);
    st.inputs.add(val);
    if (!val.isFinite) return double.nan;
    st.runningSum += val;
    final i = st.inputs.length - 1;
    if (i >= len) {
      final drop = st.inputs[i - len];
      if (!drop.isFinite) return double.nan;
      st.runningSum -= drop;
    }
    if (st.inputs.length < len) return double.nan;
    // Check window validity cleanly if prior NaNs existed before warmup.
    var sum = 0.0;
    for (var k = st.inputs.length - len; k < st.inputs.length; k++) {
      final x = st.inputs[k];
      if (!x.isFinite) return double.nan;
      sum += x;
    }
    return sum / len;
  }

  double _taEma(ScriptCallExpr call, int bar) {
    final st = _stateFor(call);
    final val = _toDouble(_arg(call, bar, 0, 'source'));
    final len = _lenArg(call, bar);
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

  double _taWma(ScriptCallExpr call, int bar) {
    final st = _stateFor(call);
    final val = _toDouble(_arg(call, bar, 0, 'source'));
    final len = _lenArg(call, bar);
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

  double _taRsi(ScriptCallExpr call, int bar) {
    final st = _stateFor(call);
    final val = _toDouble(_arg(call, bar, 0, 'source'));
    final len = _lenArg(call, bar);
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

  double _taAtr(ScriptCallExpr call, int bar) {
    final st = _stateFor(call);
    final len = _lenArg(call, bar, 0);
    final c = candles[bar];
    final prevClose = bar > 0 ? candles[bar - 1].close : c.close;
    final tr = bar == 0
        ? c.high - c.low
        : math.max(
            c.high - c.low,
            math.max((c.high - prevClose).abs(), (c.low - prevClose).abs()),
          );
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

  double _taStdev(ScriptCallExpr call, int bar) {
    final st = _stateFor(call);
    final val = _toDouble(_arg(call, bar, 0, 'source'));
    final len = _lenArg(call, bar);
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

  double _taHighest(ScriptCallExpr call, int bar) {
    final st = _stateFor(call);
    final val = _toDouble(_arg(call, bar, 0, 'source'));
    final len = _lenArg(call, bar);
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

  double _taLowest(ScriptCallExpr call, int bar) {
    final st = _stateFor(call);
    final val = _toDouble(_arg(call, bar, 0, 'source'));
    final len = _lenArg(call, bar);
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

  double _computeTrueRange(int bar) {
    final c = candles[bar];
    if (bar == 0) return c.high - c.low;
    final prevClose = candles[bar - 1].close;
    return math.max(
      c.high - c.low,
      math.max((c.high - prevClose).abs(), (c.low - prevClose).abs()),
    );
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
