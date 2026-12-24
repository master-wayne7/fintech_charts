import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bars covering [days] days of 40 bars each, with gaps, equal closes and
/// bars without volume.
List<Candle> _bars(int days) {
  final random = math.Random(3);
  var price = 100.0;
  return <Candle>[
    for (var day = 0; day < days; day++)
      for (var i = 0; i < 40; i++)
        () {
          final open = price + (i == 0 ? 3 : 0);
          final close = i % 11 == 0
              ? open
              : open + random.nextDouble() * 6 - 3 + math.sin(i / 6);
          price = close;
          return Candle(
            timestampMs: DateTime.utc(
              2026,
              1,
              5 + day,
              4,
              i * 5,
            ).millisecondsSinceEpoch,
            open: open,
            high: math.max(open, close) + random.nextDouble() * 2,
            low: math.min(open, close) - random.nextDouble() * 2,
            close: close,
            volume: i % 13 == 0 ? 0 : 100.0 + random.nextInt(900),
          );
        }(),
  ];
}

/// Plotted values of [source], one list per `plot`.
List<List<double?>> _run(String source, List<Candle> candles) =>
    <List<double?>>[
      for (final s in ScriptEngine.run(
        source: source,
        candles: candles,
      ).output.series)
        s.values,
    ];

IndicatorOutput _builtIn(
  IndicatorType type,
  List<Candle> candles, [
  Map<String, num> params = const <String, num>{},
]) => IndicatorCalculator.compute(
  config: IndicatorInstanceConfig(id: 'x', type: type, params: params),
  candles: candles,
);

void _expectClose(List<double?> got, List<double?> want, {int from = 0}) {
  expect(got.length, want.length);
  for (var i = from; i < want.length; i++) {
    final w = want[i];
    expect(
      got[i],
      w == null ? isNull : closeTo(w, 1e-6),
      reason: 'bar $i of ${want.length}',
    );
  }
}

Matcher _fails(String message) => throwsA(
  isA<ScriptCompileException>().having(
    (e) => e.message,
    'message',
    contains(message),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bars = _bars(4);

  group('scripts give the same values as the chart', () {
    // Script, indicator, its parameters, and which series each plot matches.
    final cases = <(String, IndicatorType, Map<String, num>, List<String>)>[
      (
        'plot(ta.dema(close, 7))',
        IndicatorType.dema,
        <String, num>{'period': 7},
        <String>['dema'],
      ),
      (
        'plot(ta.tema(close, 7))',
        IndicatorType.tema,
        <String, num>{'period': 7},
        <String>['tema'],
      ),
      (
        'plot(ta.hma(close, 9))',
        IndicatorType.hma,
        <String, num>{'period': 9},
        <String>['hma'],
      ),
      (
        '[m, s, h] = ta.macd(close, 5, 12, 4)\nplot(m)\nplot(s)\nplot(h)',
        IndicatorType.macd,
        <String, num>{'fast': 5, 'slow': 12, 'signal': 4},
        <String>['macd', 'signal', 'hist'],
      ),
      (
        '[m, u, l] = ta.bb(close, 10, 2.5)\nplot(m)\nplot(u)\nplot(l)',
        IndicatorType.bollingerBands,
        <String, num>{'period': 10, 'stdDev': 2.5},
        <String>['basis', 'upper', 'lower'],
      ),
      (
        '[m, u, l] = ta.kc(close, 10, 2)\nplot(m)\nplot(u)\nplot(l)',
        IndicatorType.keltnerChannel,
        <String, num>{'period': 10, 'multiplier': 2},
        <String>['mid', 'upper', 'lower'],
      ),
      (
        '[m, u, l] = ta.donchian(10)\nplot(m)\nplot(u)\nplot(l)',
        IndicatorType.donchianChannel,
        <String, num>{'period': 10},
        <String>['mid', 'upper', 'lower'],
      ),
      (
        'k = ta.stoch(close, high, low, 9)\nplot(k)\nplot(ta.sma(k, 3))',
        IndicatorType.stochastic,
        <String, num>{'kPeriod': 9, 'dPeriod': 3},
        <String>['k', 'd'],
      ),
      (
        '[p, m, a] = ta.dmi(6, 6)\nplot(p)\nplot(m)\nplot(a)',
        IndicatorType.adx,
        <String, num>{'period': 6},
        <String>['pdi', 'mdi', 'adx'],
      ),
      (
        'plot(ta.adx(6))',
        IndicatorType.adx,
        <String, num>{'period': 6},
        <String>['adx'],
      ),
      (
        '[t, k, a, b] = ta.ichimoku(4, 8, 16)\n'
            'plot(t)\nplot(k)\nplot(a)\nplot(b)',
        IndicatorType.ichimoku,
        <String, num>{'conversion': 4, 'base': 8, 'spanB': 16},
        <String>['tenkan', 'kijun', 'spanA', 'spanB'],
      ),
      (
        '[line, dir] = ta.supertrend(2, 7)\n'
            'plot(dir < 0 ? line : na)\nplot(dir > 0 ? line : na)',
        IndicatorType.supertrend,
        <String, num>{'period': 7, 'multiplier': 2},
        <String>['up', 'down'],
      ),
      (
        'plot(ta.cci(hlc3, 8))',
        IndicatorType.cci,
        <String, num>{'period': 8},
        <String>['cci'],
      ),
      (
        'plot(ta.mfi(hlc3, 8))',
        IndicatorType.mfi,
        <String, num>{'period': 8},
        <String>['mfi'],
      ),
      ('plot(ta.obv)', IndicatorType.obv, <String, num>{}, <String>['obv']),
      ('plot(ta.cvd)', IndicatorType.cvd, <String, num>{}, <String>['cvd']),
      (
        'plot(ta.vwap)\nplot(ta.vwap())\nplot(ta.vwap(hlc3))',
        IndicatorType.vwap,
        <String, num>{},
        <String>['vwap', 'vwap', 'vwap'],
      ),
      (
        'plot(ta.vwma(close, 8))',
        IndicatorType.vwma,
        <String, num>{'period': 8},
        <String>['vwma'],
      ),
      (
        'plot(ta.wpr(8))',
        IndicatorType.williamsR,
        <String, num>{'period': 8},
        <String>['percentR'],
      ),
      (
        '[u, d] = ta.aroon(8)\nplot(u)\nplot(d)',
        IndicatorType.aroon,
        <String, num>{'period': 8},
        <String>['up', 'down'],
      ),
      (
        'plot(ta.cmf(8))',
        IndicatorType.chaikinMoneyFlow,
        <String, num>{'period': 8},
        <String>['cmf'],
      ),
      (
        'plot(ta.ao(3, 9))',
        IndicatorType.awesomeOscillator,
        <String, num>{'fast': 3, 'slow': 9},
        <String>['ao'],
      ),
      (
        'plot(ta.roc(close, 8))',
        IndicatorType.rateOfChange,
        <String, num>{'period': 8},
        <String>['roc'],
      ),
      (
        'plot(ta.stdev(close, 8))',
        IndicatorType.standardDeviation,
        <String, num>{'period': 8},
        <String>['stdev'],
      ),
      (
        'plot(ta.chop(8))',
        IndicatorType.choppiness,
        <String, num>{'period': 8},
        <String>['chop'],
      ),
      (
        't = ta.trix(close, 5)\nplot(t)\nplot(ta.ema(t, 4))',
        IndicatorType.trix,
        <String, num>{'period': 5, 'signal': 4},
        <String>['trix', 'signal'],
      ),
      (
        '[k, d] = ta.stochrsi(close, 6, 7, 3, 4)\nplot(k)\nplot(d)',
        IndicatorType.stochasticRsi,
        <String, num>{
          'period': 6,
          'stochPeriod': 7,
          'smoothK': 3,
          'smoothD': 4,
        },
        <String>['k', 'd'],
      ),
    ];
    for (final (source, type, params, ids) in cases) {
      test(source.split('\n').first, () {
        final got = _run(source, bars);
        final want = <String, List<double?>>{
          for (final s in _builtIn(type, bars, params).series) s.id: s.values,
        };
        expect(got, hasLength(ids.length));
        for (final (i, id) in ids.indexed) {
          expect(want[id]!.whereType<double>().length, greaterThan(20));
          _expectClose(got[i], want[id]!);
        }
      });
    }

    test('ta.sar, except the first bar, which would need the second', () {
      final got = _run('plot(ta.sar(0.03, 0.03, 0.15))', bars).single;
      final want = _builtIn(IndicatorType.parabolicSar, bars, <String, num>{
        'step': 0.03,
        'maxStep': 0.15,
      }).series.single.values;
      expect(got.first, isNull);
      _expectClose(got, want, from: 1);
    });

    test('ta.autofib', () {
      const source =
          '[a, b, c, d, e] = ta.autofib(12)\n'
          'plot(a)\nplot(b)\nplot(c)\nplot(d)\nplot(e)';
      final got = _run(source, bars);
      for (var bar = 0; bar < bars.length; bar++) {
        final levels = _builtIn(
          IndicatorType.autoFib,
          bars.sublist(0, bar + 1),
          <String, num>{'lookback': 12},
        ).levels;
        for (final (i, level) in levels.indexed) {
          expect(got[i][bar], closeTo(level.value, 1e-6), reason: 'bar $bar');
        }
      }
    });
  });

  test('ta.pivots uses the previous day only', () {
    final got = _run(
      '[p, r1, s1, r2, s2] = ta.pivots()\n'
      'plot(p)\nplot(r1)\nplot(s1)\nplot(r2)\nplot(s2)',
      bars,
    );
    expect(got.first.take(40), everyElement(isNull));
    for (var day = 1; day < 4; day++) {
      final before = bars.sublist((day - 1) * 40, day * 40);
      final high = before.map((c) => c.high).reduce(math.max);
      final low = before.map((c) => c.low).reduce(math.min);
      final pivot = (high + low + before.last.close) / 3;
      for (final bar in <int>[day * 40, day * 40 + 39]) {
        expect(got[0][bar], closeTo(pivot, 1e-9));
        expect(got[1][bar], closeTo(2 * pivot - low, 1e-9));
        expect(got[2][bar], closeTo(2 * pivot - high, 1e-9));
        expect(got[3][bar], closeTo(pivot + high - low, 1e-9));
        expect(got[4][bar], closeTo(pivot - high + low, 1e-9));
      }
    }
  });

  test('the chart and ta.pivots agree on every bar', () {
    final got = _run(
      '[p, r1, s1, r2, s2] = ta.pivots()\n'
      'plot(r2)\nplot(r1)\nplot(p)\nplot(s1)\nplot(s2)',
      bars,
    );
    for (var bar = 40; bar < bars.length; bar++) {
      final levels = _builtIn(
        IndicatorType.pivotPoints,
        bars.sublist(0, bar + 1),
      ).levels;
      expect(
        <String?>[for (final l in levels) l.label],
        <String>['R2', 'R1', 'PP', 'S1', 'S2'],
      );
      for (final (i, level) in levels.indexed) {
        expect(level.value, closeTo(got[i][bar]!, 1e-9), reason: 'bar $bar');
      }
    }
  });

  test('live pivot points move to the new day once it starts', () {
    final chart = CandleChartController(
      initialCandles: bars.sublist(0, 110),
      timeframe: Timeframe.m5,
    );
    final indicators = IndicatorController(chartController: chart);
    addTearDown(chart.dispose);
    addTearDown(indicators.dispose);
    final id = indicators.addIndicator(IndicatorType.pivotPoints).id;
    List<double> live() => <double>[
      for (final l in indicators.outputFor(id)!.levels) l.value,
    ];
    final during = live();
    for (var bar = 110; bar < 130; bar++) {
      chart.appendOrUpdateLiveCandle(bars[bar]);
      expect(live(), <double>[
        for (final l in _builtIn(
          IndicatorType.pivotPoints,
          bars.sublist(0, bar + 1),
        ).levels)
          l.value,
      ]);
      expect(live(), bar < 120 ? during : isNot(during));
    }
  });

  test('pivot points of a single day use its first bar', () {
    final levels = _builtIn(
      IndicatorType.pivotPoints,
      bars.sublist(0, 30),
    ).levels;
    final first = bars.first;
    expect(
      levels[2].value,
      closeTo((first.high + first.low + first.close) / 3, 1e-9),
    );
  });

  test('candle indicators are right inside if and when looking back', () {
    final [always, sometimes, earlier] = _run('''
plot(ta.adx(5))
if bar_index % 7 == 0
    plot(ta.adx(5))
    plot(ta.adx(5)[4])
''', bars);
    for (var bar = 0; bar < bars.length; bar += 7) {
      expect(sometimes[bar], always[bar]);
      expect(earlier[bar], bar < 4 ? isNull : always[bar - 4]);
    }
  });

  test('indicators work on any series', () {
    final [stochRsi, manual] = _run('''
r = ta.rsi(close, 5)
plot(ta.stoch(r, r, r, 6))
plot((r - ta.lowest(r, 6)) / (ta.highest(r, 6) - ta.lowest(r, 6)) * 100)
''', bars);
    expect(stochRsi.whereType<double>().length, greaterThan(100));
    _expectClose(stochRsi, manual);
  });

  test('ta.sma starts as soon as it has enough values', () {
    final [rsi, average] = _run('''
r = ta.rsi(close, 5)
plot(r)
plot(ta.sma(r, 3))
''', bars);
    final first = rsi.indexWhere((v) => v != null);
    expect(average.indexWhere((v) => v != null), first + 2);
    expect(
      average[first + 2],
      closeTo((rsi[first]! + rsi[first + 1]! + rsi[first + 2]!) / 3, 1e-9),
    );
  });

  test('values can be skipped, looked back on and named by argument', () {
    final [skipped, named, back] = _run('''
[_, signal, _] = ta.macd(close, 3, 6, 2)
plot(signal)
[m, s, h] = ta.macd(siglen=2, slowlen=6, fastlen=3, source=close)
plot(s)
plot(signal[2])
''', bars);
    expect(named, skipped);
    expect(back.sublist(2), skipped.sublist(0, skipped.length - 2));
  });

  test('a script may still use the names for its own variables', () {
    final [own] = _run('vwap = 5\nmacd = vwap + 1\nplot(macd)', bars);
    expect(own, everyElement(6.0));
  });

  test('mistakes are reported instead of plotting nothing', () {
    void fails(String source, String message) =>
        expect(() => _run(source, bars), _fails(message), reason: source);
    fails('plot(ta.macd(close, 3, 6, 2))', 'returns 3 values');
    fails('x = ta.bb(close, 5, 2)', 'returns 3 values');
    fails('[a, b] = ta.macd(close, 3, 6, 2)', 'returns 3 values, but [a, b]');
    fails('[a, b] = ta.ema(close, 3)', 'returns one value, but [a, b]');
    fails('[a, b] = close', 'Only a function');
    fails('[a, 3] = ta.supertrend(3, 10)', 'Expected a variable name');
    fails('[a, b] := ta.supertrend(3, 10)', 'Expected "="');
    fails('plot(ta.cci(20))', 'expects (source, length)');
    fails('[a, b, c] = ta.bb(close)', 'expects (source, length, mult=2)');
    fails('x = ta.aroon(5)', 'returns 2 values');
    fails('plot(ta.stochrsi(close, 5))', 'returns 2 values');
    fails('plot(ta.vwma(close))', 'expects (source, length)');
    fails('plot(ta.adx(14, 3))', 'expects (length=14)');
    fails('plot(ta.adx(len=14))', 'expects (length=14)');
    fails('plot(ta.adx(bar_index))', 'same number on every bar');
  });
}
