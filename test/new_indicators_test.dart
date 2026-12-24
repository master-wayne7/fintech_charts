import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bars from (high, low, close, volume), opening at the previous close.
List<Candle> _bars(List<(double, double, double, double)> rows) => <Candle>[
  for (final (i, (high, low, close, volume)) in rows.indexed)
    Candle(
      timestampMs: 1700000100000 + i * Timeframe.m5.durationMs,
      open: i == 0 ? close : rows[i - 1].$3,
      high: high,
      low: low,
      close: close,
      volume: volume,
    ),
];

List<Candle> _closes(List<double> closes) => _bars(
  <(double, double, double, double)>[for (final c in closes) (c, c, c, 1)],
);

/// Series of [type] over [candles], by id.
Map<String, List<double?>> _run(
  IndicatorType type,
  List<Candle> candles,
  Map<String, num> params,
) => <String, List<double?>>{
  for (final s in IndicatorCalculator.compute(
    config: IndicatorInstanceConfig(id: 'x', type: type, params: params),
    candles: candles,
  ).series)
    s.id: s.values,
};

void _expect(List<double?>? got, List<double?> want) {
  expect(got, hasLength(want.length));
  for (final (i, w) in want.indexed) {
    expect(got![i], w == null ? isNull : closeTo(w, 1e-6), reason: 'bar $i');
  }
}

// Expected values are worked out by hand from each indicator's definition.
void main() {
  final bars = _bars(const <(double, double, double, double)>[
    (12, 8, 10, 100),
    (14, 10, 13, 300),
    (13, 9, 9, 0),
    (15, 11, 14, 100),
  ]);
  const three = <String, num>{'period': 3};

  test('VWMA weighs closes by volume', () {
    _expect(_run(IndicatorType.vwma, bars, three)['vwma'], <double?>[
      null,
      null,
      (10 * 100 + 13 * 300) / 400,
      (13 * 300 + 14 * 100) / 400,
    ]);
  });

  test('VWMA without any volume is the plain average', () {
    final noVolume = <Candle>[for (final c in bars) c.copyWith(volume: 0)];
    _expect(_run(IndicatorType.vwma, noVolume, three)['vwma'], <double?>[
      null,
      null,
      32 / 3,
      12,
    ]);
  });

  test('Williams %R', () {
    _expect(_run(IndicatorType.williamsR, bars, three)['percentR'], <double?>[
      null,
      null,
      (9 - 14) / (14 - 8) * 100,
      (14 - 15) / (15 - 9) * 100,
    ]);
  });

  test('Aroon counts bars since the high and the low', () {
    final aroon = _run(IndicatorType.aroon, bars, three);
    _expect(aroon['up'], <double?>[null, null, null, 100]);
    _expect(aroon['down'], <double?>[null, null, null, 0]);
    final tie = _run(IndicatorType.aroon, _closes(<double>[1, 5, 5, 3]), three);
    _expect(tie['up'], <double?>[null, null, null, 200 / 3]);
  });

  test('Chaikin Money Flow', () {
    // Close positions in the bars: 0, 0.5, -1 and 0.5.
    _expect(_run(IndicatorType.chaikinMoneyFlow, bars, three)['cmf'], <double?>[
      null,
      null,
      150 / 400,
      200 / 400,
    ]);
    final noVolume = <Candle>[for (final c in bars) c.copyWith(volume: 0)];
    expect(
      _run(IndicatorType.chaikinMoneyFlow, noVolume, three)['cmf'],
      everyElement(isNull),
    );
  });

  test('Awesome Oscillator', () {
    // Midpoints: 10, 12, 11, 13.
    final ao = _run(IndicatorType.awesomeOscillator, bars, const <String, num>{
      'fast': 2,
      'slow': 3,
    });
    _expect(ao['ao'], <double?>[null, null, 11.5 - 11, 12 - 12]);
  });

  test('Rate of Change', () {
    _expect(_run(IndicatorType.rateOfChange, bars, three)['roc'], <double?>[
      null,
      null,
      null,
      40,
    ]);
  });

  test('Standard Deviation', () {
    final closes = _closes(<double>[2, 4, 4, 4, 5, 5, 7, 9]);
    final values = _run(
      IndicatorType.standardDeviation,
      closes,
      const <String, num>{'period': 8},
    )['stdev'];
    expect(values!.last, closeTo(2, 1e-9));
    expect(values[6], isNull);
  });

  test('Choppiness Index', () {
    // Each bar covers the same range, so the path is `period` ranges long.
    final sideways = _bars(<(double, double, double, double)>[
      for (var i = 0; i < 6; i++) (12, 8, 10, 1),
    ]);
    // Each bar starts where the last one ended, so the path is the range.
    final trend = _closes(<double>[1, 2, 3, 4, 5, 6]);
    double? last(List<Candle> candles) =>
        _run(IndicatorType.choppiness, candles, three)['chop']!.last;
    expect(last(sideways), closeTo(100, 1e-9));
    // Three steps of 1 over a range of 2.
    expect(last(trend), closeTo(36.907025, 1e-6));
    expect(last(_closes(<double>[5, 5, 5, 5])), isNull);
  });

  test('TRIX is the change of a triple average in hundredths of a percent', () {
    // With a length of 1 the averages are the close itself.
    final trix = _run(
      IndicatorType.trix,
      _closes(<double>[100, 101, 101, 202]),
      const <String, num>{'period': 1, 'signal': 1},
    );
    _expect(trix['trix'], <double?>[null, 100, 0, 10000]);
    _expect(trix['signal'], <double?>[null, 100, 0, 10000]);
  });

  test('Stochastic RSI', () {
    // RSI(2): 50, 75, 37.5, 68.75 from bar 2 on.
    final closes = _closes(<double>[10, 11, 10, 11, 10, 11]);
    final rsi = IndicatorCalculator.rsi(<double>[
      10, 11, 10, 11, 10, 11, //
    ], 2);
    _expect(rsi, <double?>[null, null, 50, 75, 37.5, 68.75]);
    final out = _run(IndicatorType.stochasticRsi, closes, const <String, num>{
      'period': 2,
      'stochPeriod': 3,
      'smoothK': 1,
      'smoothD': 2,
    });
    const last = (68.75 - 37.5) / (75 - 37.5) * 100;
    _expect(out['k'], <double?>[null, null, null, null, 0, last]);
    _expect(out['d'], <double?>[null, null, null, null, null, last / 2]);
  });
}
