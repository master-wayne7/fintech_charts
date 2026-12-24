import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter_test/flutter_test.dart';

Candle _bar(int i, {double? close}) {
  final open = 100 + 10 * math.sin(i / 9);
  final c = close ?? open + (i.isEven ? 1 : -1);
  return Candle(
    timestampMs: 1700000100000 + i * Timeframe.m5.durationMs,
    open: open,
    high: math.max(open, c) + 1,
    low: math.min(open, c) - 1,
    close: c,
    volume: 1000.0 + i % 50,
  );
}

List<Candle> _bars(int count) => List<Candle>.generate(count, _bar);

/// Scripts chosen to touch every kind of state kept between bars.
const Map<String, String> _incremental = <String, String>{
  'stops, targets and commission': '''
strategy("Exits", overlay=true, initial_capital=5000, qty=2, commission_pct=0.1)
f = ta.ema(close, 3)
s = ta.sma(close, 8)
strategy.entry("L", strategy.long, when=ta.crossover(f, s))
strategy.entry("S", strategy.short, when=ta.crossunder(f, s))
strategy.exit("X", stop=close - 3, profit=4)
plot(f)
''',
  'lookback and variables kept between bars': '''
indicator("Lookback", overlay=false)
up = close > close[1]
count = up ? nz(count[1]) + 1 : 0
if close > 105 {
    last = close
}
plot(count)
plot(last)
plot(ta.rsi(close, 5)[2])
hline(3)
''',
  'var counters and a trailing stop': '''
strategy("Var", overlay=true)
var int ticks = 0
ticks := ticks + 1
var float trail = na
if ta.crossover(close, ta.sma(close, 5))
    strategy.entry("L", strategy.long)
    trail := close - 4
trail := math.max(trail, close - 4)
strategy.close("L", when=close < trail)
if close > 108
    var seen = close
    seen := seen + 1
    plot(seen)
plot(ticks)
plot(trail)
plot(ticks[3])
''',
  'averages called only on some bars': '''
indicator("Conditional", overlay=true)
if close > 100 {
    a = ta.ema(close, 4)
    plot(a)
    barcolor(color.green)
}
plot(ta.atr(5))
plot(ta.stdev(close, 6))
plot(ta.wma(close, 6))
plot(ta.rma(close, 6))
plot(ta.highest(high, 6))
plot(ta.roc(close, 3))
''',
  'indicators that read candles': '''
indicator("Candles", overlay=true)
[st, dir] = ta.supertrend(2, 5)
[plus, minus, adx] = ta.dmi(5, 4)
[mid, top, bottom] = ta.donchian(6)
[tenkan, kijun, spanA, spanB] = ta.ichimoku(3, 5, 8)
[pp, r1, s1, r2, s2] = ta.pivots()
[f0, f1, f2, f3, f4] = ta.autofib(12)
plot(st)
plot(dir)
plot(plus - minus)
plot(adx)
plot(top - bottom)
plot(spanA - spanB)
plot(r1)
plot(f1)
plot(ta.obv)
plot(ta.cvd)
plot(ta.vwap)
if close > 105 {
    plot(ta.sar(0.02, 0.02, 0.2))
    plot(ta.adx(7)[3])
    plot(ta.obv[2])
}
''',
  'indicators made of several averages': '''
indicator("Averages", overlay=false)
[macd, signal, hist] = ta.macd(close, 4, 9, 3)
[mid, upper, lower] = ta.bb(close, 6, 2)
[kMid, kUpper, kLower] = ta.kc(close, 6, 1.5)
plot(hist)
plot(upper - lower)
plot(kUpper - kLower)
plot(ta.dema(close, 4))
plot(ta.tema(close, 4))
if close > 100 {
    plot(ta.hma(close, 6))
    plot(ta.stoch(close, high, low, 5))
    plot(ta.cci(hlc3, 6))
    plot(ta.mfi(hlc3, 6))
    plot(ta.vwap(close))
}
''',
  'oscillators and volume averages': '''
indicator("Oscillators", overlay=false)
[up, down] = ta.aroon(5)
[k, d] = ta.stochrsi(close, 5, 4, 2, 3)
plot(up - down)
plot(k)
plot(d)
plot(ta.trix(close, 4))
plot(ta.vwma(close, 6))
if close > 100 {
    plot(ta.vwma(close, 4))
    plot(ta.trix(close, 3))
    [k2, d2] = ta.stochrsi(close, 4, 3)
    plot(k2 - d2)
    plot(ta.wpr(6))
    plot(ta.cmf(6))
    plot(ta.chop(6))
    plot(ta.ao(3, 7)[2])
}
''',
  'plots and colors that first appear late': '''
indicator("Late", overlay=true)
if close > 125 {
    plot(close)
    hline(close)
    barcolor(color.red)
}
''',
};

/// Scripts that must fall back to running over the whole history.
const Map<String, String> _fullRuns = <String, String>{
  'reads the next bar': 'indicator("F", overlay=true)\nplot(close[-1])',
  'plots onto an earlier bar': 'indicator("F", overlay=true)\nplot(close)[1]',
};

void _expectSame(ScriptExecutionResult got, ScriptExecutionResult want) {
  expect(got.title, want.title);
  expect(got.overlay, want.overlay);
  expect(got.barColors, want.barColors);
  expect(got.output.placement, want.output.placement);
  expect(got.output.bands.length, want.output.bands.length);
  expect(
    <Object?>[for (final l in got.output.levels) l.value],
    <Object?>[for (final l in want.output.levels) l.value],
  );
  List<Object?> series(ScriptExecutionResult r) => <Object?>[
    for (final s in r.output.series)
      <Object?>[s.id, s.label, s.color, s.values],
  ];
  expect(series(got), series(want));

  List<Object?> fills(ScriptExecutionResult r) => <Object?>[
    for (final e in r.executions)
      <Object?>[e.id, e.timestampMs, e.price, e.quantity, e.side, e.note],
  ];
  expect(fills(got), fills(want));

  List<Object?>? report(BacktestReport? r) => r == null
      ? null
      : <Object?>[
          r.finalEquity,
          r.netProfit,
          r.grossProfit,
          r.grossLoss,
          r.winRate,
          r.maxDrawdown,
          r.maxDrawdownPercent,
          r.equityCurve,
          for (final t in r.trades)
            <Object?>[t.entryBarIndex, t.exitBarIndex, t.pnl, t.exitReason],
        ];
  expect(report(got.backtestReport), report(want.backtestReport));
}

void main() {
  late CandleChartController chart;
  late IndicatorController indicators;
  late TradeOverlayController trades;
  late ScriptController script;

  void create(String source, {int count = 120, CandleChartType? type}) {
    chart = CandleChartController(
      initialCandles: _bars(count),
      chartType: type ?? CandleChartType.candle,
      config: const CandleChartConfig(renkoBrickSize: 1),
    );
    indicators = IndicatorController(chartController: chart);
    trades = TradeOverlayController();
    script = ScriptController(
      chartController: chart,
      indicatorController: indicators,
      tradeOverlayController: trades,
    );
    addTearDown(chart.dispose);
    addTearDown(indicators.dispose);
    addTearDown(trades.dispose);
    addTearDown(script.dispose);
    expect(script.applyScript(source), isTrue, reason: script.lastError);
  }

  Future<void> flush(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  void expectExact() {
    final want = ScriptEngine.run(
      source: script.source,
      candles: List<Candle>.of(chart.displayCandles),
      outputInstanceId: script.scriptId,
    );
    expect(script.lastError, isNull);
    _expectSame(script.lastResult!, want);
    expect(chart.barColorOverrides, want.barColors);
    expect(trades.executions.length, want.executions.length);
  }

  final all = <String, String>{
    for (final p in ScriptController.presets) p.name: p.source,
    ..._incremental,
    ..._fullRuns,
  };

  group('live results match a fresh run', () {
    for (final MapEntry(key: name, value: source) in all.entries) {
      testWidgets(name, (WidgetTester tester) async {
        create(source);
        final random = math.Random(7);
        var last = 119;
        double price() => 85 + random.nextDouble() * 45;
        for (var step = 0; step < 80; step++) {
          switch (random.nextInt(8)) {
            case 0 || 1:
              chart.enqueueLiveCandle(_bar(++last, close: price()));
            case 2:
              // The bar closes and the next opens within one frame.
              chart
                ..enqueueLiveCandle(_bar(last, close: price()))
                ..enqueueLiveCandle(_bar(++last, close: price()));
            case 3 when step % 3 == 0:
              chart.enqueueLiveCandle(
                _bar(last - 1 - random.nextInt(30), close: price()),
              );
            default:
              chart.enqueueLiveCandle(_bar(last, close: price()));
          }
          await flush(tester);
          expectExact();
        }
      });
    }

    for (final type in <CandleChartType>[
      CandleChartType.heikinAshi,
      CandleChartType.renko,
    ]) {
      testWidgets('on ${type.name} bars', (WidgetTester tester) async {
        create(_incremental.values.first, type: type);
        for (var i = 119; i < 150; i++) {
          chart.enqueueLiveCandle(_bar(i, close: 90.0 + (i * 7) % 31));
          await flush(tester);
          expectExact();
        }
        chart.setChartType(CandleChartType.candle);
        await flush(tester);
        expectExact();
      });
    }
  });

  group('work per update', () {
    for (final MapEntry(key: name, value: source) in <String, String>{
      for (final p in ScriptController.presets) p.name: p.source,
      ..._incremental,
    }.entries) {
      testWidgets('$name runs the history once', (WidgetTester tester) async {
        create(source);
        for (var i = 119; i < 140; i++) {
          chart.enqueueLiveCandle(_bar(i, close: 95.0 + i % 12));
          await flush(tester);
          chart.enqueueLiveCandle(_bar(i));
          await flush(tester);
        }
        expect(script.fullRunCount, 1);
        chart.enqueueLiveCandle(_bar(60, close: 140));
        await flush(tester);
        expect(script.fullRunCount, 2, reason: 'an older bar changed');
      });
    }

    testWidgets('a tick notifies the chart once', (WidgetTester tester) async {
      create(ScriptController.presets.first.source);
      await flush(tester);
      var notifications = 0;
      chart.addListener(() => notifications++);
      chart.enqueueLiveCandle(_bar(119, close: 101));
      await flush(tester);
      expect(notifications, 1);
    });

    testWidgets('a tick without new fills does not republish them', (
      WidgetTester tester,
    ) async {
      create('''
strategy("One", overlay=true)
strategy.entry("L", strategy.long, when=bar_index == 5)
''');
      await flush(tester);
      final published = trades.executions;
      var notifications = 0;
      trades.addListener(() => notifications++);
      chart.enqueueLiveCandle(_bar(119, close: 101));
      await flush(tester);
      chart.enqueueLiveCandle(_bar(120));
      await flush(tester);
      expect(notifications, 0);
      expect(trades.executions, published);
      expectExact();
    });
  });

  test('what an earlier tick of the live bar added is undone', () {
    create('''
strategy("Undo", overlay=true)
strategy.entry("L", strategy.long, when=bar_index == 5)
if close > 120 {
    strategy.exit("X", stop=close - 3)
    hline(close)
    plot(close)
    barcolor(color.red)
}
''');
    // 130 and then 125 both take the branch; 105 does not.
    for (final close in <double>[130, 125, 105]) {
      chart.appendOrUpdateLiveCandle(_bar(119, close: close));
      expectExact();
    }
    chart.appendOrUpdateLiveCandle(_bar(120));
    expectExact();
    expect(script.lastResult!.backtestReport!.trades, isEmpty);
  });

  test('a var first set by a tick of the live bar is set again', () {
    create('''
indicator("First", overlay=true)
if close > 120
    var first = close
    plot(first)
''');
    for (final close in <double>[130, 125, 105, 122]) {
      chart.appendOrUpdateLiveCandle(_bar(119, close: close));
      expectExact();
    }
    chart.appendOrUpdateLiveCandle(_bar(120, close: 140));
    expectExact();
    expect(script.lastResult!.output.series.single.values.last, 122);
  });

  test('results stay exact once a full buffer drops its oldest bars', () {
    final small = CandleChartController(
      initialCandles: _bars(40),
      bufferCapacity: 50,
    );
    addTearDown(small.dispose);
    final live = ScriptController(chartController: small);
    addTearDown(live.dispose);
    live.applyScript(_incremental.values.first);
    for (var i = 40; i < 160; i++) {
      small.appendOrUpdateLiveCandle(_bar(i));
      small.appendOrUpdateLiveCandle(_bar(i, close: 90.0 + (i * 7) % 31));
      _expectSame(
        live.lastResult!,
        ScriptEngine.run(
          source: live.source,
          candles: List<Candle>.of(small.displayCandles),
        ),
      );
    }
    expect(small.displayCandles.first, isNot(_bar(0)));
  });

  test('results already returned do not change later', () {
    final session = ScriptSession(
      program: ScriptParser.parseSource(_incremental.values.first),
    );
    final bars = _bars(80);
    final first = session.update(bars);
    session
      ..update(<Candle>[...bars.take(79), _bar(79, close: 60)])
      ..update(<Candle>[...bars, _bar(80), _bar(81)]);
    _expectSame(
      first,
      ScriptEngine.run(source: _incremental.values.first, candles: bars),
    );
    expect(session.fullRunCount, 1);
  });

  testWidgets('a script failing on the live bar recovers with the price', (
    WidgetTester tester,
  ) async {
    create('''
indicator("Fails", overlay=true)
plot(ta.ema(close, 5))
if close > 200 {
    missing(close)
}
''');
    chart.enqueueLiveCandle(_bar(119, close: 210));
    await flush(tester);
    expect(script.lastError, contains('missing'));
    chart.enqueueLiveCandle(_bar(119, close: 100));
    await flush(tester);
    expectExact();

    // Once the failing bar has closed, only a correction can fix it.
    chart
      ..enqueueLiveCandle(_bar(119, close: 210))
      ..enqueueLiveCandle(_bar(120));
    await flush(tester);
    chart.enqueueLiveCandle(_bar(121));
    await flush(tester);
    expect(script.lastError, contains('missing'));
    expect(script.fullRunCount, 1);
    chart.enqueueLiveCandle(_bar(119));
    await flush(tester);
    expectExact();
  });

  test('a script that does not compile reports it and can be replaced', () {
    create(ScriptController.presets.first.source);
    expect(script.applyScript('plot('), isFalse);
    chart.appendOrUpdateLiveCandle(_bar(120));
    expect(script.lastError, isNotNull);
    expect(script.applyScript('plot(close)'), isTrue);
    expectExact();
  });
}
