import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bars from (open, high, low, close, volume), 5 minutes apart.
List<Candle> _bars(
  List<(double, double, double, double, double)> rows, {
  Duration every = const Duration(minutes: 5),
}) => <Candle>[
  for (final (i, (open, high, low, close, volume)) in rows.indexed)
    Candle(
      timestampMs:
          DateTime.utc(2026, 1, 5, 4).millisecondsSinceEpoch +
          i * every.inMilliseconds,
      open: open,
      high: high,
      low: low,
      close: close,
      volume: volume,
    ),
];

List<Candle> _closes(
  List<double> closes, {
  Duration every = const Duration(minutes: 5),
}) => _bars(<(double, double, double, double, double)>[
  for (final c in closes) (c, c, c, c, 1),
], every: every);

List<Candle> _random(int count, {int barsPerDay = 40}) {
  final random = math.Random(5);
  var price = 100.0;
  return <Candle>[
    for (var i = 0; i < count; i++)
      () {
        final open = price;
        final close = open + random.nextDouble() * 4 - 2;
        price = close;
        return Candle(
          timestampMs: DateTime.utc(
            2026,
            1,
            5 + i ~/ barsPerDay,
            4,
            (i % barsPerDay) * 5, //
          ).millisecondsSinceEpoch,
          open: open,
          high: math.max(open, close) + random.nextDouble(),
          low: math.min(open, close) - random.nextDouble(),
          close: close,
          volume: 100.0 + random.nextInt(900),
        );
      }(),
  ];
}

Map<String, List<double?>> _run(
  IndicatorType type,
  List<Candle> candles, [
  Map<String, num> params = const <String, num>{},
]) => <String, List<double?>>{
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
  const t = IndicatorType.values;
  final random = _random(300);
  final closes = <double>[for (final c in random) c.close];

  group('averages', () {
    test('a flat price gives that price in every average', () {
      final flat = _closes(List<double>.filled(260, 50));
      for (final type in <IndicatorType>[
        IndicatorType.alma,
        IndicatorType.dwma,
        IndicatorType.smma,
        IndicatorType.lsma,
        IndicatorType.zlema,
        IndicatorType.kama,
        IndicatorType.mcGinley,
        IndicatorType.maRibbon,
        IndicatorType.guppy,
        IndicatorType.alligator,
      ]) {
        for (final values in _run(type, flat).values) {
          expect(values.last, closeTo(50, 1e-9), reason: type.name);
        }
      }
    });

    test('LSMA and ZLEMA follow a straight line without lag', () {
      final line = _closes(<double>[for (var i = 0; i < 120; i++) 10.0 + i]);
      expect(_run(IndicatorType.lsma, line)['lsma']!.last, closeTo(129, 1e-9));
      expect(_run(IndicatorType.zlema, line)['zlema']!.last, closeTo(129, 0.1));
    });

    test('ALMA is the plain average when the bell curve is very wide', () {
      final alma = _run(
        IndicatorType.alma,
        _closes(<double>[1, 2, 6]),
        <String, num>{'period': 3, 'offset': 0.5, 'sigma': 0.1},
      );
      expect(alma['alma']!.last, closeTo(3, 0.01));
    });

    test('DWMA, SMMA and McGinley', () {
      const two = <String, num>{'period': 2};
      final bars = _closes(<double>[3, 6, 9]);
      // WMA(2): 5 and 8, then WMA(2) of those.
      _expect(_run(IndicatorType.dwma, bars, two)['dwma'], <double?>[
        null, null, 7, //
      ]);
      // Average of 3 and 6, then halfway to 9.
      _expect(_run(IndicatorType.smma, bars, two)['smma'], <double?>[
        null, 4.5, 6.75, //
      ]);
      // 4.5 + 4.5 / (2 * (9 / 4.5)^4)
      _expect(_run(IndicatorType.mcGinley, bars, two)['mcginley'], <double?>[
        null, 4.5, 4.5 + 4.5 / 32, //
      ]);
    });

    test('KAMA moves at full speed in a trend', () {
      final kama = _run(
        IndicatorType.kama,
        _closes(<double>[1, 2, 3]),
        <String, num>{'period': 2, 'fast': 2, 'slow': 30},
      );
      // Starts at 2; efficiency 1 gives a weight of (2/3)^2.
      _expect(kama['kama'], <double?>[null, 2, 2 + 4 / 9]);
    });

    test('MA cross marks only the bars where the averages cross', () {
      final out = _run(
        IndicatorType.maCross,
        _closes(<double>[5, 4, 3, 6, 9, 9, 2, 1]),
        <String, num>{'fast': 1, 'slow': 2},
      );
      _expect(out['cross'], <double?>[
        null, null, null, 4.5, null, null, 5.5, null, //
      ]);
    });

    test('Alligator lines are shifted right', () {
      final out = _run(IndicatorType.alligator, random);
      final middle = <Candle>[
        for (final c in random)
          c.copyWith(open: c.hl2, high: c.hl2, low: c.hl2, close: c.hl2),
      ];
      final lips = _run(IndicatorType.smma, middle, <String, num>{'period': 5});
      expect(out['lips']!.sublist(3), lips['smma']!.sublist(0, 297));
    });
  });

  group('levels', () {
    // Day 1: high 12, low 8, close 11, open 9. Day 2 follows, then day 3.
    final days = _bars(const <(double, double, double, double, double)>[
      (9, 12, 9, 10, 1),
      (10, 11, 8, 11, 1),
      (11, 15, 10, 14, 1),
      (14, 16, 13, 13, 1),
      (13, 14, 12, 12, 1),
    ], every: const Duration(hours: 12));
    // 04:00 and 16:00 each day.
    List<double?> perBar(double day1, double day2) => <double?>[
      null, null, day1, day1, day2, //
    ];

    test('previous day', () {
      final out = _run(IndicatorType.previousDay, days);
      _expect(out['open'], perBar(9, 11));
      _expect(out['high'], perBar(12, 16));
      _expect(out['low'], perBar(8, 10));
      _expect(out['close'], perBar(11, 13));
    });

    test('pivots', () {
      const p1 = 31 / 3;
      const p2 = 13.0;
      final cpr = _run(IndicatorType.centralPivotRange, days);
      _expect(cpr['pivot'], perBar(p1, p2));
      _expect(cpr['tc'], perBar(2 * p1 - 10, 13));
      _expect(cpr['bc'], perBar(10, 13));
      _expect(cpr['r1'], perBar(2 * p1 - 8, 2 * p2 - 10));
      final cam = _run(IndicatorType.camarillaPivots, days);
      _expect(cam['r4'], perBar(11 + 4 * 1.1 / 2, 13 + 6 * 1.1 / 2));
      _expect(cam['s1'], perBar(11 - 4 * 1.1 / 12, 13 - 6 * 1.1 / 12));
      final fib = _run(IndicatorType.fibonacciPivots, days);
      _expect(fib['r2'], perBar(p1 + 4 * 0.618, p2 + 6 * 0.618));
      _expect(fib['s3'], perBar(p1 - 4, p2 - 6));
    });

    test('previous week starts on Monday', () {
      // 5 January 2026 is a Monday.
      final out = _run(
        IndicatorType.previousWeek,
        _closes(<double>[
          for (var i = 0; i < 9; i++) i + 1.0,
        ], every: const Duration(days: 1)),
      );
      _expect(out['close'], <double?>[
        null, null, null, null, null, null, null, 7, 7, //
      ]);
      expect(out['high']!.last, 7);
      expect(out['low']!.last, 1);
    });

    test('opening range freezes after its minutes', () {
      final out = _run(IndicatorType.openingRange, random);
      final first = random.take(3);
      final high = first.map((c) => c.high).reduce(math.max);
      expect(out['high']!.sublist(2, 40), everyElement(high));
      expect(out['high']![40], random[40].high);
    });

    test('52 week high forgets bars older than a year', () {
      final out = _run(
        IndicatorType.week52,
        _closes(<double>[
          9, 5, 6, 7, 4, 8, //
        ], every: const Duration(days: 150)),
      );
      _expect(out['high'], <double?>[9, 9, 9, 7, 7, 8]);
      _expect(out['low'], <double?>[9, 5, 5, 5, 4, 4]);
    });
  });

  group('stops and swings', () {
    test('stops trail on one side of the price at a time', () {
      for (final (type, a, b) in <(IndicatorType, String, String)>[
        (IndicatorType.chandelierExit, 'long', 'short'),
        (IndicatorType.volatilityStop, 'up', 'down'),
      ]) {
        final out = _run(type, random, <String, num>{'period': 6});
        var switches = 0;
        for (var i = 10; i < 300; i++) {
          final up = out[a]![i];
          final down = out[b]![i];
          expect((up == null) != (down == null), isTrue, reason: '$type $i');
          final last = out[a]![i - 1];
          if (up != null && last != null) {
            expect(up, greaterThanOrEqualTo(last - 1e-9), reason: '$type $i');
          }
          if ((up == null) != (last == null)) switches++;
        }
        expect(switches, greaterThan(3), reason: type.name);
      }
    });

    test('Chande Kroll Stop with single bar windows', () {
      final out = _run(
        IndicatorType.chandeKrollStop,
        _bars(const <(double, double, double, double, double)>[
          (9, 12, 8, 10, 1),
        ]),
        <String, num>{'period': 1, 'multiplier': 1, 'smoothing': 1},
      );
      expect(out['long'], <double?>[12]);
      expect(out['short'], <double?>[8]);
    });

    test('fractals need two lower highs on each side', () {
      final out = _run(
        IndicatorType.fractals,
        _closes(<double>[1, 2, 5, 3, 2, 4, 6, 6, 1, 0]),
      );
      _expect(out['up'], <double?>[
        null, null, 5, null, null, null, null, null, null, null, //
      ]);
      expect(out['down']![4], 2);
    });

    test('Zig Zag joins the swing points', () {
      final out = _run(
        IndicatorType.zigZag,
        _closes(<double>[100, 104, 108, 106, 90, 99, 98]),
        <String, num>{'percent': 5},
      );
      _expect(out['zigzag'], <double?>[100, 104, 108, 99, 90, 99, null]);
    });
  });

  group('oscillators', () {
    final bars = _bars(const <(double, double, double, double, double)>[
      (10, 12, 8, 11, 100),
      (11, 13, 9, 9, 300),
      (9, 14, 9, 14, 200),
      (14, 15, 11, 12, 100),
    ]);
    const two = <String, num>{'period': 2};

    test('volume totals', () {
      // Money flow multipliers: 0.5, -1, 1 and -0.5.
      _expect(
        _run(IndicatorType.accumulationDistribution, bars)['ad'],
        <double?>[50, -250, -50, -100],
      );
      _expect(_run(IndicatorType.netVolume, bars)['net'], <double?>[
        null, -300, 200, -100, //
      ]);
      _expect(_run(IndicatorType.priceVolumeTrend, bars)['pvt'], <double?>[
        0,
        -300 * 2 / 11,
        -300 * 2 / 11 + 200 * 5 / 9,
        -300 * 2 / 11 + 200 * 5 / 9 - 100 * 2 / 14,
      ]);
      // Changes only on bars with less volume than the one before.
      _expect(_run(IndicatorType.negativeVolume, bars)['nvi'], <double?>[
        1000,
        1000,
        1000 * 14 / 9,
        1000 * 12 / 9,
      ]);
      expect(
        _run(IndicatorType.elderForce, bars, <String, num>{'period': 1})['efi'],
        <double?>[null, -600, 1000, -200],
      );
    });

    test('bar ratios', () {
      _expect(_run(IndicatorType.balanceOfPower, bars)['bop'], <double?>[
        0.25, -0.5, 1, -0.5, //
      ]);
      _expect(_run(IndicatorType.advanceDecline, bars, two)['ratio'], <double?>[
        null, 1, 1, 1, //
      ]);
      final rising = _bars(const <(double, double, double, double, double)>[
        (1, 2, 1, 2, 1),
        (2, 3, 2, 3, 1),
        (3, 3, 1, 1, 1),
      ]);
      _expect(
        _run(IndicatorType.advanceDecline, rising, <String, num>{
          'period': 3,
        })['ratio'],
        <double?>[null, null, 2],
      );
    });

    test('momentum family', () {
      _expect(_run(IndicatorType.momentum, bars, two)['momentum'], <double?>[
        null, null, 3, 3, //
      ]);
      // Changes: -2, 5, -2.
      _expect(_run(IndicatorType.chandeMomentum, bars, two)['cmo'], <double?>[
        null, null, 300 / 7, 300 / 7, //
      ]);
      // Close minus the 2-bar average from two bars earlier.
      _expect(_run(IndicatorType.detrendedPrice, bars, two)['dpo'], <double?>[
        null, null, null, 12 - 10, //
      ]);
      // Averages 10, 11.5, 13; deviations 1, 2.5, 1.
      _expect(_run(IndicatorType.zScore, bars, two)['z'], <double?>[
        null, -1, 1, -1, //
      ]);
    });

    test('Vortex and Ultimate Oscillator', () {
      final vortex = _run(IndicatorType.vortex, bars, two);
      // True ranges: 4, 4, 5, 4.
      _expect(vortex['plus'], <double?>[
        null, null, (13 - 8 + 14 - 9) / 9, (14 - 9 + 15 - 9) / 9, //
      ]);
      _expect(vortex['minus'], <double?>[
        null, null, (3 + 4) / 9, (4 + 3) / 9, //
      ]);
      // Buying pressure: 3, 0, 5, 1.
      final ultimate = _run(
        IndicatorType.ultimateOscillator,
        bars,
        <String, num>{'short': 1, 'middle': 2, 'long': 4},
      );
      expect(
        ultimate['uo']!.last,
        closeTo(100 * (4 * 1 / 4 + 2 * 6 / 9 + 9 / 17) / 7, 1e-9),
      );
    });

    test('limits: a straight rise and a flat price', () {
      final rise = _closes(<double>[for (var i = 0; i < 200; i++) 100.0 + i]);
      final flat = _closes(List<double>.filled(200, 100));
      double? last(IndicatorType type, List<Candle> candles) =>
          _run(type, candles).values.first.last;
      expect(last(IndicatorType.trendStrength, rise), closeTo(1, 1e-9));
      expect(last(IndicatorType.rankCorrelation, rise), closeTo(100, 1e-9));
      expect(last(IndicatorType.trueStrength, rise), closeTo(100, 1e-9));
      expect(last(IndicatorType.chandeMomentum, rise), closeTo(100, 1e-9));
      expect(last(IndicatorType.relativeVolatility, rise), closeTo(100, 1e-9));
      expect(last(IndicatorType.massIndex, flat), closeTo(10, 1e-9));
      expect(last(IndicatorType.historicalVolatility, flat), closeTo(0, 1e-9));
      expect(last(IndicatorType.trendStrength, flat), 0);
      expect(last(IndicatorType.rankCorrelation, flat), closeTo(50, 1e-6));
    });

    test('Connors RSI is the average of its three parts', () {
      final out = _run(IndicatorType.connorsRsi, random, <String, num>{
        'period': 3,
        'streak': 2,
        'rank': 20,
      });
      final streaks = <double>[0];
      for (var i = 1; i < closes.length; i++) {
        final up = closes[i] > closes[i - 1];
        final last = streaks.last;
        streaks.add(up ? math.max(last, 0) + 1 : math.min(last, 0) - 1);
      }
      double change(int i) => closes[i] / closes[i - 1] - 1;
      const i = 250;
      final rank = <int>[
        for (var j = i - 20; j < i; j++)
          if (change(j) <= change(i)) j,
      ].length;
      final want =
          (IndicatorCalculator.rsi(closes, 3)[i]! +
              IndicatorCalculator.rsi(streaks, 2)[i]! +
              rank * 5) /
          3;
      expect(out['crsi']![i], closeTo(want, 1e-9));
    });

    test('indicators made of averages match separate calculations', () {
      List<double> tail(List<double?> v) => v.whereType<double>().toList();
      final volumes = <double>[for (final c in random) c.volume];
      final pvo = _run(IndicatorType.volumeOscillator, random);
      final fast = IndicatorCalculator.ema(volumes, 12).last!;
      final slow = IndicatorCalculator.ema(volumes, 26).last!;
      expect(pvo['pvo']!.last, closeTo((fast - slow) / slow * 100, 1e-9));

      final ad = tail(
        _run(IndicatorType.accumulationDistribution, random)['ad']!,
      );
      expect(
        _run(IndicatorType.chaikinOscillator, random)['chaikin']!.last,
        closeTo(
          IndicatorCalculator.ema(ad, 3).last! -
              IndicatorCalculator.ema(ad, 10).last!,
          1e-6,
        ),
      );

      final change = <double>[
        for (var i = 1; i < 300; i++) closes[i] - closes[i - 1],
      ];
      double twice(List<double> v) => IndicatorCalculator.ema(
        tail(IndicatorCalculator.ema(v, 25)),
        13,
      ).last!;
      expect(
        _run(IndicatorType.trueStrength, random)['tsi']!.last,
        closeTo(
          100 *
              twice(change) /
              twice(<double>[for (final c in change) c.abs()]),
          1e-6,
        ),
      );

      double roc(int i, int n) => (closes[i] / closes[i - n] - 1) * 100;
      expect(
        _run(IndicatorType.coppockCurve, random)['coppock']!.last,
        closeTo(
          IndicatorCalculator.wma(<double>[
            for (var i = 14; i < 300; i++) roc(i, 14) + roc(i, 11),
          ], 10).last!,
          1e-6,
        ),
      );
    });

    test('squeeze is on when Bollinger is inside Keltner', () {
      final out = _run(IndicatorType.squeezeMomentum, random);
      final on = out['squeeze']!;
      expect(on.whereType<double>(), isNotEmpty);
      expect(on.skip(20).where((v) => v == null), isNotEmpty);
      const i = 200;
      final window = closes.sublist(i - 19, i + 1);
      final mean = window.reduce((a, b) => a + b) / 20;
      final variance =
          window.map((c) => (c - mean) * (c - mean)).reduce((a, b) => a + b) /
          20;
      var range = 0.0;
      for (var j = i - 19; j <= i; j++) {
        final last = closes[j - 1];
        range += math.max(random[j].high, last) - math.min(random[j].low, last);
      }
      expect(on[i] != null, 2 * math.sqrt(variance) < 1.5 * range / 20);
    });
  });

  test('VWAP bands surround the VWAP by the weighted deviation', () {
    final out = _run(IndicatorType.vwapBands, random);
    final vwap = _run(IndicatorType.vwap, random)['vwap']!;
    _expect(out['vwap'], vwap);
    var weight = 0.0;
    var squares = 0.0;
    for (var i = 280; i < 300; i++) {
      final c = random[i];
      weight += c.volume;
      squares += c.volume * math.pow(c.hlc3 - vwap.last!, 2);
    }
    expect(
      out['upper']!.last! - vwap.last!,
      closeTo(math.sqrt(squares / weight), 1e-6),
    );
  });

  test('extreme settings never throw or give non-finite values', () {
    final empty = _closes(<double>[0, 0, 0, 5, -5, 0]);
    for (final type in t) {
      final defaults = IndicatorInstanceConfig.defaults(type, id: 'x');
      for (final value in <num>[0, 1, -3, 1000]) {
        final params = <String, num>{
          for (final key in defaults.params.keys) key: value,
        };
        for (final candles in <List<Candle>>[empty, random.sublist(0, 60)]) {
          for (final values in _run(type, candles, params).values) {
            expect(values, hasLength(candles.length));
            expect(
              values.whereType<double>().every((v) => v.isFinite),
              isTrue,
              reason: '$type with $value',
            );
          }
        }
      }
    }
  });
}
