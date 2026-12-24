import 'dart:math' as math;
import 'dart:ui';

import '../models/candle.dart';
import 'indicator_models.dart';
import 'study.dart';

/// How one series of a study is drawn.
class StudyPlot {
  /// Creates a [StudyPlot].
  const StudyPlot(
    this.id,
    this.label,
    this.color, {
    this.negativeColor,
    this.style = IndicatorPlotStyle.line,
  });

  /// Series id.
  final String id;

  /// Display label.
  final String label;

  /// Default color.
  final Color color;

  /// Color of values below zero in a histogram.
  final Color? negativeColor;

  /// Plot style.
  final IndicatorPlotStyle style;
}

/// Parameters of a study, falling back to its defaults.
extension type StudyParams(Map<String, num> values) {
  /// A bar count, at least 1.
  int length(String key) => math.max(1, values[key]!.round());

  /// Any number.
  double number(String key) => values[key]!.toDouble();
}

/// Definition of a built-in indicator made of [StudyNode]s.
class StudySpec {
  /// Creates a [StudySpec].
  const StudySpec({
    required this.plots,
    required this.build,
    this.params = const <String, num>{},
    this.levels = const <double>[],
    this.min,
    this.max,
    this.band,
    this.rewrites = 0,
  });

  /// Series, in the order [build] returns them.
  final List<StudyPlot> plots;

  /// Creates the nodes and returns one for each of [plots].
  final List<StudyNode> Function(StudyBuilder b, StudyParams p) build;

  /// Default parameters, in the order shown in the title.
  final Map<String, num> params;

  /// Horizontal reference lines.
  final List<double> levels;

  /// Fixed lower end of the scale.
  final double? min;

  /// Fixed upper end of the scale.
  final double? max;

  /// Series to shade between.
  final (int, int)? band;

  /// How many bars before the latest one can still change.
  final int rewrites;
}

/// A [StudySpec] running over a series of candles.
class StudyRun {
  /// Creates a [StudyRun] of [spec].
  StudyRun(this.spec, this.params) {
    outputs = spec.build(
      _builder,
      StudyParams(<String, num>{...spec.params, ...params}),
    );
  }

  /// Definition being run.
  final StudySpec spec;

  /// Parameters given by the indicator's configuration.
  final Map<String, num> params;

  final StudyBuilder _builder = StudyBuilder();

  /// One node per plot.
  late final List<StudyNode> outputs;

  /// Number of computed bars.
  int length = 0;

  /// Computes the bars from [start] to the end of [candles].
  void compute(List<Candle> candles, int start) {
    _builder.candles = candles;
    for (var bar = start; bar < candles.length; bar++) {
      _builder.compute(bar);
    }
    length = candles.length;
  }

  /// Value of series [plot] at [bar], or null.
  double? valueAt(int plot, int bar) {
    final value = outputs[plot][bar];
    return value.isFinite ? value : null;
  }
}

const Color _blue = Color(0xFF38BDF8);
const Color _amber = Color(0xFFF59E0B);
const Color _green = Color(0xFF16A34A);
const Color _red = Color(0xFFEF4444);
const Color _violet = Color(0xFFA855F7);
const Color _teal = Color(0xFF14B8A6);
const Color _pink = Color(0xFFEC4899);
const Color _grey = Color(0xFF94A3B8);

const IndicatorPlotStyle _step = IndicatorPlotStyle.stepLine;
const IndicatorPlotStyle _dots = IndicatorPlotStyle.dots;
const IndicatorPlotStyle _bars = IndicatorPlotStyle.histogram;

const List<StudyPlot> _ohlcPlots = <StudyPlot>[
  StudyPlot('open', 'Open', _grey, style: _step),
  StudyPlot('high', 'High', _green, style: _step),
  StudyPlot('low', 'Low', _red, style: _step),
  StudyPlot('close', 'Close', _amber, style: _step),
];

/// Levels at `close or pivot + range * factor` of the previous day.
List<StudyNode> _pivotLevels(
  StudyBuilder b,
  List<double Function(double high, double low, double close)> levels,
) {
  final day = b.previousPeriod(studyDay);
  return b.addGroup(
    levels.length,
    (bar, _) => <double>[
      for (final level in levels) level(day[1][bar], day[2][bar], day[3][bar]),
    ],
  );
}

double _pivot(double h, double l, double c) => (h + l + c) / 3.0;

/// Where the close is in the bar, from -1 (low) to 1 (high), times volume.
StudyNode _moneyFlow(StudyBuilder b) => b.source((c) {
  final span = c.high - c.low;
  return span <= 1e-12
      ? 0.0
      : (2.0 * c.close - c.high - c.low) / span * c.volume;
});

/// Change of the close as a fraction of the previous close.
StudyNode _returns(StudyBuilder b) {
  final close = b.close();
  return b.ratio(b.change(close), b.shift(close, 1));
}

/// Momentum smoothed twice, relative to its size: -1 to 1.
StudyNode _trueStrength(StudyBuilder b, int long, int short) {
  final change = b.change(b.close());
  final size = b.add((bar, _) => change[bar].abs());
  return b.ratio(
    b.ema(b.ema(change, long), short),
    b.ema(b.ema(size, long), short),
  );
}

/// Symmetrically weighted average of four values (1, 2, 2, 1).
StudyNode _symmetric(StudyBuilder b, StudyNode n) => b.add(
  (bar, _) => (n[bar] + 2 * n[bar - 1] + 2 * n[bar - 2] + n[bar - 3]) / 6,
);

/// Moves a stop only in the direction of the trend, for each side.
List<StudyNode> _trailingStops(
  StudyBuilder b,
  StudyNode longStop,
  StudyNode shortStop,
) {
  // Long stop, short stop, and 1 in an uptrend or -1 in a downtrend.
  final state = b.addGroup(3, (bar, self) {
    final lastLong = self[0][bar - 1];
    final lastShort = self[1][bar - 1];
    var long = longStop[bar];
    var short = shortStop[bar];
    if (long.isNaN || lastLong.isNaN) return <double>[long, short, 1];
    final before = b.candles[bar - 1].close;
    if (before > lastLong) long = math.max(long, lastLong);
    if (before < lastShort) short = math.min(short, lastShort);
    final close = b.candles[bar].close;
    final trend = close > lastShort
        ? 1.0
        : close < lastLong
        ? -1.0
        : self[2][bar - 1];
    return <double>[long, short, trend];
  });
  return <StudyNode>[
    b.add((bar, _) => state[2][bar] > 0 ? state[0][bar] : double.nan),
    b.add((bar, _) => state[2][bar] < 0 ? state[1][bar] : double.nan),
  ];
}

/// Built-in indicators defined as studies.
final Map<IndicatorType, StudySpec> studyCatalog = <IndicatorType, StudySpec>{
  // ---------------------------------------------------------------- Overlays
  IndicatorType.alma: StudySpec(
    params: const <String, num>{'period': 9, 'offset': 0.85, 'sigma': 6},
    plots: const <StudyPlot>[StudyPlot('alma', 'ALMA', _blue)],
    build: (b, p) {
      final length = p.length('period');
      final center = p.number('offset') * (length - 1);
      final width = length / math.max(0.1, p.number('sigma'));
      final weights = <double>[
        for (var k = 0; k < length; k++)
          math.exp(-(k - center) * (k - center) / (2 * width * width)),
      ];
      final total = weights.reduce((x, y) => x + y);
      final close = b.close();
      return <StudyNode>[
        b.add((bar, _) {
          var sum = 0.0;
          for (var k = 0; k < length; k++) {
            sum += close[bar + 1 - length + k] * weights[k];
          }
          return sum / total;
        }),
      ];
    },
  ),
  IndicatorType.dwma: StudySpec(
    params: const <String, num>{'period': 10},
    plots: const <StudyPlot>[StudyPlot('dwma', 'DWMA', _violet)],
    build: (b, p) {
      final length = p.length('period');
      return <StudyNode>[b.wma(b.wma(b.close(), length), length)];
    },
  ),
  IndicatorType.smma: StudySpec(
    params: const <String, num>{'period': 7},
    plots: const <StudyPlot>[StudyPlot('smma', 'SMMA', _violet)],
    build: (b, p) => <StudyNode>[b.rma(b.close(), p.length('period'))],
  ),
  IndicatorType.lsma: StudySpec(
    params: const <String, num>{'period': 25},
    plots: const <StudyPlot>[StudyPlot('lsma', 'LSMA', _teal)],
    build: (b, p) => <StudyNode>[
      b.linearRegression(b.close(), p.length('period')),
    ],
  ),
  IndicatorType.zlema: StudySpec(
    params: const <String, num>{'period': 21},
    plots: const <StudyPlot>[StudyPlot('zlema', 'ZLEMA', _pink)],
    build: (b, p) {
      final length = p.length('period');
      final close = b.close();
      final lag = (length - 1) ~/ 2;
      final adjusted = b.add((bar, _) => 2 * close[bar] - close[bar - lag]);
      return <StudyNode>[b.ema(adjusted, length)];
    },
  ),
  IndicatorType.kama: StudySpec(
    params: const <String, num>{'period': 10, 'fast': 2, 'slow': 30},
    plots: const <StudyPlot>[StudyPlot('kama', 'KAMA', _amber)],
    build: (b, p) {
      final length = p.length('period');
      final fast = 2.0 / (p.length('fast') + 1);
      final slow = 2.0 / (p.length('slow') + 1);
      final close = b.close();
      final change = b.change(close);
      final steps = b.sum(b.add((bar, _) => change[bar].abs()), length);
      return <StudyNode>[
        b.add((bar, self) {
          if (bar < length) return bar == length - 1 ? close[bar] : double.nan;
          final path = steps[bar];
          final efficiency = path <= 1e-12
              ? 0.0
              : (close[bar] - close[bar - length]).abs() / path;
          final weight = efficiency * (fast - slow) + slow;
          final last = self[bar - 1];
          return last + weight * weight * (close[bar] - last);
        }),
      ];
    },
  ),
  IndicatorType.mcGinley: StudySpec(
    params: const <String, num>{'period': 14},
    plots: const <StudyPlot>[StudyPlot('mcginley', 'McGinley', _green)],
    build: (b, p) {
      final length = p.length('period');
      final close = b.close();
      final start = b.sma(close, length);
      return <StudyNode>[
        b.add((bar, self) {
          final last = self[bar - 1];
          if (last.isNaN) return start[bar];
          if (last.abs() < 1e-12) return close[bar];
          final divisor = length * math.pow(close[bar] / last, 4);
          // Far below the line the formula divides by almost nothing.
          return last + (close[bar] - last) / math.max(1.0, divisor);
        }),
      ];
    },
  ),
  IndicatorType.maCross: StudySpec(
    params: const <String, num>{'fast': 9, 'slow': 21},
    plots: const <StudyPlot>[
      StudyPlot('fast', 'Fast', _amber),
      StudyPlot('slow', 'Slow', _blue),
      StudyPlot('cross', 'Cross', _pink, style: _dots),
    ],
    build: (b, p) {
      final close = b.close();
      final fast = b.sma(close, p.length('fast'));
      final slow = b.sma(close, p.length('slow'));
      return <StudyNode>[
        fast,
        slow,
        b.add((bar, _) {
          final now = fast[bar] - slow[bar];
          final before = fast[bar - 1] - slow[bar - 1];
          return (now > 0 && before <= 0) || (now < 0 && before >= 0)
              ? slow[bar]
              : double.nan;
        }),
      ];
    },
  ),
  IndicatorType.maRibbon: StudySpec(
    params: const <String, num>{
      'length1': 20,
      'length2': 50,
      'length3': 100,
      'length4': 200,
    },
    plots: const <StudyPlot>[
      StudyPlot('ma1', 'MA 1', Color(0xFFFACC15)),
      StudyPlot('ma2', 'MA 2', _amber),
      StudyPlot('ma3', 'MA 3', Color(0xFFF97316)),
      StudyPlot('ma4', 'MA 4', _red),
    ],
    build: (b, p) {
      final close = b.close();
      return <StudyNode>[
        for (var i = 1; i <= 4; i++) b.sma(close, p.length('length$i')),
      ];
    },
  ),
  IndicatorType.guppy: StudySpec(
    plots: <StudyPlot>[
      for (final n in _guppyLengths.take(6))
        StudyPlot('ema$n', 'EMA $n', _blue),
      for (final n in _guppyLengths.skip(6)) StudyPlot('ema$n', 'EMA $n', _red),
    ],
    build: (b, p) {
      final close = b.close();
      return <StudyNode>[for (final n in _guppyLengths) b.ema(close, n)];
    },
  ),
  IndicatorType.alligator: StudySpec(
    params: const <String, num>{'jaw': 13, 'teeth': 8, 'lips': 5},
    plots: const <StudyPlot>[
      StudyPlot('jaw', 'Jaw', _blue),
      StudyPlot('teeth', 'Teeth', _red),
      StudyPlot('lips', 'Lips', _green),
    ],
    build: (b, p) {
      final middle = b.source((c) => c.hl2);
      StudyNode line(String key, int offset) =>
          b.shift(b.rma(middle, p.length(key)), offset);
      return <StudyNode>[line('jaw', 8), line('teeth', 5), line('lips', 3)];
    },
  ),
  IndicatorType.envelope: StudySpec(
    params: const <String, num>{'period': 20, 'percent': 1},
    plots: const <StudyPlot>[
      StudyPlot('upper', 'Upper', _blue),
      StudyPlot('basis', 'Basis', _amber),
      StudyPlot('lower', 'Lower', _blue),
    ],
    band: (0, 2),
    build: (b, p) {
      final basis = b.sma(b.close(), p.length('period'));
      final width = p.number('percent') / 100;
      return <StudyNode>[
        b.add((bar, _) => basis[bar] * (1 + width)),
        basis,
        b.add((bar, _) => basis[bar] * (1 - width)),
      ];
    },
  ),
  IndicatorType.vwapBands: StudySpec(
    params: const <String, num>{'stdDev': 1},
    plots: const <StudyPlot>[
      StudyPlot('upper', 'Upper', _green),
      StudyPlot('vwap', 'VWAP', _pink),
      StudyPlot('lower', 'Lower', _green),
    ],
    band: (0, 2),
    build: (b, p) {
      final sums = b.addGroup(3, (bar, self) {
        final c = b.candles[bar];
        final weight = c.volume > 0 ? c.volume : 1.0;
        final isNew = bar == 0 || studyDay(c) != studyDay(b.candles[bar - 1]);
        double last(int i) => isNew ? 0.0 : self[i][bar - 1];
        return <double>[
          last(0) + weight,
          last(1) + weight * c.hlc3,
          last(2) + weight * c.hlc3 * c.hlc3,
        ];
      });
      final vwap = b.add((bar, _) => sums[1][bar] / sums[0][bar]);
      final factor = p.number('stdDev');
      StudyNode edge(double side) => b.add((bar, _) {
        final mean = vwap[bar];
        final variance = sums[2][bar] / sums[0][bar] - mean * mean;
        return mean + side * factor * math.sqrt(math.max(0.0, variance));
      });
      return <StudyNode>[edge(1), vwap, edge(-1)];
    },
  ),
  IndicatorType.chandelierExit: StudySpec(
    params: const <String, num>{'period': 22, 'multiplier': 3},
    plots: const <StudyPlot>[
      StudyPlot('long', 'Long', _green),
      StudyPlot('short', 'Short', _red),
    ],
    build: (b, p) {
      final length = p.length('period');
      final factor = p.number('multiplier');
      final atr = b.atr(length);
      final top = b.highest(b.source((c) => c.high), length);
      final bottom = b.lowest(b.source((c) => c.low), length);
      return _trailingStops(
        b,
        b.add((bar, _) => top[bar] - factor * atr[bar]),
        b.add((bar, _) => bottom[bar] + factor * atr[bar]),
      );
    },
  ),
  IndicatorType.chandeKrollStop: StudySpec(
    params: const <String, num>{'period': 10, 'multiplier': 1, 'smoothing': 9},
    plots: const <StudyPlot>[
      StudyPlot('long', 'Long', _blue),
      StudyPlot('short', 'Short', _red),
    ],
    build: (b, p) {
      final length = p.length('period');
      final smoothing = p.length('smoothing');
      final factor = p.number('multiplier');
      final atr = b.atr(length);
      final top = b.highest(b.source((c) => c.high), length);
      final bottom = b.lowest(b.source((c) => c.low), length);
      return <StudyNode>[
        b.lowest(b.add((bar, _) => bottom[bar] + factor * atr[bar]), smoothing),
        b.highest(b.add((bar, _) => top[bar] - factor * atr[bar]), smoothing),
      ];
    },
  ),
  IndicatorType.volatilityStop: StudySpec(
    params: const <String, num>{'period': 20, 'multiplier': 2},
    plots: const <StudyPlot>[
      StudyPlot('up', 'Up', _green, style: _dots),
      StudyPlot('down', 'Down', _red, style: _dots),
    ],
    build: (b, p) {
      final factor = p.number('multiplier');
      final atr = b.atr(p.length('period'));
      // Stop, best close of the trend, and 1 in an uptrend or -1.
      final state = b.addGroup(3, (bar, self) {
        final close = b.candles[bar].close;
        final width = atr[bar] * factor;
        if (width.isNaN) return const <double>[double.nan, double.nan, 1];
        final lastStop = self[0][bar - 1];
        if (lastStop.isNaN) return <double>[close - width, close, 1];
        final trend = self[2][bar - 1];
        final best = trend > 0
            ? math.max(self[1][bar - 1], close)
            : math.min(self[1][bar - 1], close);
        final stop = trend > 0
            ? math.max(lastStop, best - width)
            : math.min(lastStop, best + width);
        if (trend > 0 ? close >= stop : close < stop) {
          return <double>[stop, best, trend];
        }
        return <double>[close + trend * width, close, -trend];
      });
      return <StudyNode>[
        b.add((bar, _) => state[2][bar] > 0 ? state[0][bar] : double.nan),
        b.add((bar, _) => state[2][bar] < 0 ? state[0][bar] : double.nan),
      ];
    },
  ),
  IndicatorType.centralPivotRange: StudySpec(
    plots: const <StudyPlot>[
      StudyPlot('tc', 'Top central', _blue, style: _step),
      StudyPlot('pivot', 'Pivot', _amber, style: _step),
      StudyPlot('bc', 'Bottom central', _blue, style: _step),
      StudyPlot('r1', 'R1', _red, style: _step),
      StudyPlot('s1', 'S1', _green, style: _step),
    ],
    band: (0, 2),
    build: (b, p) => _pivotLevels(b, <double Function(double, double, double)>[
      (h, l, c) => math.max((h + l) / 2, 2 * _pivot(h, l, c) - (h + l) / 2),
      _pivot,
      (h, l, c) => math.min((h + l) / 2, 2 * _pivot(h, l, c) - (h + l) / 2),
      (h, l, c) => 2 * _pivot(h, l, c) - l,
      (h, l, c) => 2 * _pivot(h, l, c) - h,
    ]),
  ),
  IndicatorType.camarillaPivots: StudySpec(
    plots: const <StudyPlot>[
      StudyPlot('r4', 'R4', _red, style: _step),
      StudyPlot('r3', 'R3', _red, style: _step),
      StudyPlot('r2', 'R2', _grey, style: _step),
      StudyPlot('r1', 'R1', _grey, style: _step),
      StudyPlot('s1', 'S1', _grey, style: _step),
      StudyPlot('s2', 'S2', _grey, style: _step),
      StudyPlot('s3', 'S3', _green, style: _step),
      StudyPlot('s4', 'S4', _green, style: _step),
    ],
    build: (b, p) => _pivotLevels(b, <double Function(double, double, double)>[
      for (final divisor in const <int>[2, 4, 6, 12, -12, -6, -4, -2])
        (h, l, c) => c + (h - l) * 1.1 / divisor,
    ]),
  ),
  IndicatorType.fibonacciPivots: StudySpec(
    plots: const <StudyPlot>[
      StudyPlot('r3', 'R3', _red, style: _step),
      StudyPlot('r2', 'R2', _red, style: _step),
      StudyPlot('r1', 'R1', _red, style: _step),
      StudyPlot('pivot', 'Pivot', _amber, style: _step),
      StudyPlot('s1', 'S1', _green, style: _step),
      StudyPlot('s2', 'S2', _green, style: _step),
      StudyPlot('s3', 'S3', _green, style: _step),
    ],
    build: (b, p) => _pivotLevels(b, <double Function(double, double, double)>[
      for (final factor in const <double>[
        1, 0.618, 0.382, 0, -0.382, -0.618, -1, //
      ])
        (h, l, c) => _pivot(h, l, c) + (h - l) * factor,
    ]),
  ),
  IndicatorType.previousDay: StudySpec(
    plots: _ohlcPlots,
    build: (b, p) => b.previousPeriod(studyDay),
  ),
  IndicatorType.previousWeek: StudySpec(
    plots: _ohlcPlots,
    build: (b, p) => b.previousPeriod(studyWeek),
  ),
  IndicatorType.openingRange: StudySpec(
    params: const <String, num>{'minutes': 15},
    plots: const <StudyPlot>[
      StudyPlot('high', 'High', _green, style: _step),
      StudyPlot('low', 'Low', _red, style: _step),
    ],
    band: (0, 1),
    build: (b, p) {
      final duration = p.length('minutes') * Duration.millisecondsPerMinute;
      // High, low, and when the day started.
      final state = b.addGroup(3, (bar, self) {
        final c = b.candles[bar];
        final time = c.timestampMs.toDouble();
        if (bar == 0 || studyDay(c) != studyDay(b.candles[bar - 1])) {
          return <double>[c.high, c.low, time];
        }
        final high = self[0][bar - 1];
        final low = self[1][bar - 1];
        final start = self[2][bar - 1];
        return time - start < duration
            ? <double>[math.max(high, c.high), math.min(low, c.low), start]
            : <double>[high, low, start];
      });
      return state.sublist(0, 2);
    },
  ),
  IndicatorType.week52: StudySpec(
    plots: const <StudyPlot>[
      StudyPlot('high', '52W high', _green, style: _step),
      StudyPlot('low', '52W low', _red, style: _step),
    ],
    build: (b, p) {
      const year = 364 * Duration.millisecondsPerDay;
      // Remembers which bar holds the extreme and searches again only once
      // that bar is more than 52 weeks old.
      StudyNode extreme(double Function(Candle) value, double sign) {
        final holder = b.add((bar, self) {
          final from = b.candles[bar].timestampMs - year;
          var best = self[bar - 1];
          if (best.isNaN || b.candles[best.toInt()].timestampMs < from) {
            best = bar.toDouble();
            for (
              var i = bar - 1;
              i >= 0 && b.candles[i].timestampMs >= from;
              i--
            ) {
              if (sign * value(b.candles[i]) >
                  sign * value(b.candles[best.toInt()])) {
                best = i.toDouble();
              }
            }
            return best;
          }
          return sign * value(b.candles[bar]) >=
                  sign * value(b.candles[best.toInt()])
              ? bar.toDouble()
              : best;
        });
        return b.add((bar, _) => value(b.candles[holder[bar].toInt()]));
      }

      return <StudyNode>[extreme((c) => c.high, 1), extreme((c) => c.low, -1)];
    },
  ),
  IndicatorType.fractals: StudySpec(
    plots: const <StudyPlot>[
      StudyPlot('up', 'Top', _red, style: _dots),
      StudyPlot('down', 'Bottom', _green, style: _dots),
    ],
    rewrites: 2,
    build: (b, p) {
      // A top needs two lower bars after it, so it is known two bars later.
      StudyNode fractal(double Function(Candle) value, double sign) =>
          b.add((bar, self) {
            if (bar >= 4) {
              final middle = value(b.candles[bar - 2]);
              final isExtreme = <int>[
                bar - 4,
                bar - 3,
                bar - 1,
                bar,
              ].every((i) => sign * value(b.candles[i]) < sign * middle);
              self.values[bar - 2] = isExtreme ? middle : double.nan;
            }
            return double.nan;
          });
      return <StudyNode>[fractal((c) => c.high, 1), fractal((c) => c.low, -1)];
    },
  ),
  IndicatorType.zigZag: StudySpec(
    params: const <String, num>{'percent': 1},
    plots: const <StudyPlot>[StudyPlot('zigzag', 'Zig Zag', _blue)],
    // The last leg can move at any time.
    rewrites: 0x7fffffff,
    build: (b, p) {
      final threshold = math.max(0.01, p.number('percent')) / 100;
      return <StudyNode>[
        b.add((bar, self) {
          if (bar < b.candles.length - 1) return double.nan;
          if (bar == self.values.length) self.values.add(double.nan);
          _drawZigZag(b.candles, threshold, self.values);
          return self.values[bar];
        }),
      ];
    },
  ),

  // ------------------------------------------------------------- Oscillators
  IndicatorType.accumulationDistribution: StudySpec(
    plots: const <StudyPlot>[StudyPlot('ad', 'A/D', _teal)],
    build: (b, p) => <StudyNode>[b.cumulative(_moneyFlow(b))],
  ),
  IndicatorType.advanceDecline: StudySpec(
    params: const <String, num>{'period': 9},
    plots: const <StudyPlot>[StudyPlot('ratio', 'Ratio', _blue)],
    levels: const <double>[1],
    build: (b, p) {
      final length = p.length('period');
      final up = b.sum(b.source((c) => c.close > c.open ? 1 : 0), length);
      final down = b.sum(b.source((c) => c.close < c.open ? 1 : 0), length);
      return <StudyNode>[b.add((bar, _) => up[bar] / math.max(1.0, down[bar]))];
    },
  ),
  IndicatorType.balanceOfPower: StudySpec(
    plots: const <StudyPlot>[StudyPlot('bop', 'BOP', _red)],
    levels: const <double>[0],
    build: (b, p) => <StudyNode>[
      b.ratio(
        b.source((c) => c.close - c.open),
        b.source((c) => c.high - c.low),
      ),
    ],
  ),
  IndicatorType.chaikinOscillator: StudySpec(
    params: const <String, num>{'fast': 3, 'slow': 10},
    plots: const <StudyPlot>[StudyPlot('chaikin', 'Chaikin', _pink)],
    levels: const <double>[0],
    build: (b, p) {
      final total = b.cumulative(_moneyFlow(b));
      final fast = b.ema(total, p.length('fast'));
      final slow = b.ema(total, p.length('slow'));
      return <StudyNode>[b.add((bar, _) => fast[bar] - slow[bar])];
    },
  ),
  IndicatorType.chandeMomentum: StudySpec(
    params: const <String, num>{'period': 9},
    plots: const <StudyPlot>[StudyPlot('cmo', 'CMO', _blue)],
    levels: const <double>[0],
    min: -100,
    max: 100,
    build: (b, p) {
      final length = p.length('period');
      final change = b.change(b.close());
      return <StudyNode>[
        b.ratio(
          b.sum(change, length),
          b.sum(b.add((bar, _) => change[bar].abs()), length),
          scale: 100,
        ),
      ];
    },
  ),
  IndicatorType.connorsRsi: StudySpec(
    params: const <String, num>{'period': 3, 'streak': 2, 'rank': 100},
    plots: const <StudyPlot>[StudyPlot('crsi', 'CRSI', _blue)],
    levels: const <double>[70, 30],
    min: 0,
    max: 100,
    build: (b, p) {
      final close = b.close();
      final streak = b.add((bar, self) {
        if (bar == 0) return 0.0;
        final sign = close[bar].compareTo(close[bar - 1]).sign;
        final last = self[bar - 1];
        return last * sign > 0 ? last + sign : sign.toDouble();
      });
      final returns = _returns(b);
      final length = p.length('rank');
      final rank = b.add((bar, _) {
        if (returns[bar - length].isNaN) return double.nan;
        var count = 0;
        for (var i = bar - length; i < bar; i++) {
          if (returns[i] <= returns[bar]) count++;
        }
        return 100.0 * count / length;
      });
      final price = b.rsi(close, p.length('period'));
      final run = b.rsi(streak, p.length('streak'));
      return <StudyNode>[
        b.add((bar, _) => (price[bar] + run[bar] + rank[bar]) / 3),
      ];
    },
  ),
  IndicatorType.coppockCurve: StudySpec(
    params: const <String, num>{'period': 10, 'long': 14, 'short': 11},
    plots: const <StudyPlot>[StudyPlot('coppock', 'Coppock', _blue)],
    levels: const <double>[0],
    build: (b, p) {
      final close = b.close();
      StudyNode roc(int length) =>
          b.ratio(b.change(close, length), b.shift(close, length), scale: 100);
      final long = roc(p.length('long'));
      final short = roc(p.length('short'));
      return <StudyNode>[
        b.wma(b.add((bar, _) => long[bar] + short[bar]), p.length('period')),
      ];
    },
  ),
  IndicatorType.detrendedPrice: StudySpec(
    params: const <String, num>{'period': 21},
    plots: const <StudyPlot>[StudyPlot('dpo', 'DPO', _teal)],
    levels: const <double>[0],
    build: (b, p) {
      final length = p.length('period');
      final close = b.close();
      final average = b.sma(close, length);
      return <StudyNode>[
        b.add((bar, _) => close[bar] - average[bar - length ~/ 2 - 1]),
      ];
    },
  ),
  IndicatorType.elderForce: StudySpec(
    params: const <String, num>{'period': 13},
    plots: const <StudyPlot>[StudyPlot('efi', 'EFI', _red)],
    levels: const <double>[0],
    build: (b, p) {
      final change = b.change(b.close());
      return <StudyNode>[
        b.ema(
          b.add((bar, _) => change[bar] * b.candles[bar].volume),
          p.length('period'),
        ),
      ];
    },
  ),
  IndicatorType.fisherTransform: StudySpec(
    params: const <String, num>{'period': 9},
    plots: const <StudyPlot>[
      StudyPlot('fisher', 'Fisher', _blue),
      StudyPlot('trigger', 'Trigger', _amber),
    ],
    levels: const <double>[1.5, 0, -1.5],
    build: (b, p) {
      final length = p.length('period');
      final middle = b.source((c) => c.hl2);
      final top = b.highest(middle, length);
      final bottom = b.lowest(middle, length);
      double or0(double v) => v.isNaN ? 0.0 : v;
      final place = b.add((bar, self) {
        final span = top[bar] - bottom[bar];
        final position = span <= 1e-12
            ? 0.0
            : (middle[bar] - bottom[bar]) / span - 0.5;
        return (0.66 * position + 0.67 * or0(self[bar - 1])).clamp(
          -0.999,
          0.999,
        );
      });
      final fisher = b.add((bar, self) {
        final v = place[bar];
        return 0.5 * math.log((1 + v) / (1 - v)) + 0.5 * or0(self[bar - 1]);
      });
      return <StudyNode>[fisher, b.shift(fisher, 1)];
    },
  ),
  IndicatorType.historicalVolatility: StudySpec(
    params: const <String, num>{'period': 10},
    plots: const <StudyPlot>[StudyPlot('hv', 'HV', _blue)],
    build: (b, p) {
      final close = b.close();
      final returns = b.add((bar, _) {
        final ratio = close[bar] / close[bar - 1];
        return ratio > 0 ? math.log(ratio) : double.nan;
      });
      final deviation = b.stdev(returns, p.length('period'));
      return <StudyNode>[
        b.add((bar, _) => 100 * deviation[bar] * math.sqrt(365)),
      ];
    },
  ),
  IndicatorType.massIndex: StudySpec(
    params: const <String, num>{'period': 10},
    plots: const <StudyPlot>[StudyPlot('mass', 'Mass', _blue)],
    build: (b, p) {
      final once = b.ema(b.source((c) => c.high - c.low), 9);
      return <StudyNode>[
        b.sum(b.ratio(once, b.ema(once, 9), otherwise: 1), p.length('period')),
      ];
    },
  ),
  IndicatorType.momentum: StudySpec(
    params: const <String, num>{'period': 10},
    plots: const <StudyPlot>[StudyPlot('momentum', 'Momentum', _blue)],
    levels: const <double>[0],
    build: (b, p) => <StudyNode>[b.change(b.close(), p.length('period'))],
  ),
  IndicatorType.netVolume: StudySpec(
    plots: const <StudyPlot>[
      StudyPlot('net', 'Net', _green, negativeColor: _red, style: _bars),
    ],
    levels: const <double>[0],
    build: (b, p) {
      final change = b.change(b.close());
      return <StudyNode>[
        b.add((bar, _) => change[bar].sign * b.candles[bar].volume),
      ];
    },
  ),
  IndicatorType.negativeVolume: StudySpec(
    params: const <String, num>{'signal': 255},
    plots: const <StudyPlot>[
      StudyPlot('nvi', 'NVI', _blue),
      StudyPlot('signal', 'Signal', _amber),
    ],
    build: (b, p) {
      final returns = _returns(b);
      final nvi = b.add((bar, self) {
        if (bar == 0) return 1000.0;
        final quieter = b.candles[bar].volume < b.candles[bar - 1].volume;
        return self[bar - 1] * (quieter ? 1 + returns[bar] : 1);
      });
      return <StudyNode>[nvi, b.ema(nvi, p.length('signal'))];
    },
  ),
  IndicatorType.volumeOscillator: StudySpec(
    params: const <String, num>{'fast': 12, 'slow': 26, 'signal': 9},
    plots: const <StudyPlot>[
      StudyPlot('hist', 'Hist', _green, negativeColor: _red, style: _bars),
      StudyPlot('pvo', 'PVO', _blue),
      StudyPlot('signal', 'Signal', _amber),
    ],
    levels: const <double>[0],
    build: (b, p) {
      final volume = b.source((c) => c.volume);
      final fast = b.ema(volume, p.length('fast'));
      final slow = b.ema(volume, p.length('slow'));
      final pvo = b.ratio(
        b.add((bar, _) => fast[bar] - slow[bar]),
        slow,
        scale: 100,
      );
      final signal = b.ema(pvo, p.length('signal'));
      return <StudyNode>[
        b.add((bar, _) => pvo[bar] - signal[bar]),
        pvo,
        signal,
      ];
    },
  ),
  IndicatorType.priceVolumeTrend: StudySpec(
    plots: const <StudyPlot>[StudyPlot('pvt', 'PVT', _blue)],
    build: (b, p) {
      final returns = _returns(b);
      return <StudyNode>[
        b.cumulative(b.add((bar, _) => returns[bar] * b.candles[bar].volume)),
      ];
    },
  ),
  IndicatorType.rankCorrelation: StudySpec(
    params: const <String, num>{'period': 9},
    plots: const <StudyPlot>[StudyPlot('rci', 'RCI', _blue)],
    levels: const <double>[80, 0, -80],
    min: -100,
    max: 100,
    build: (b, p) {
      final length = math.max(2, p.length('period'));
      final close = b.close();
      return <StudyNode>[
        b.add((bar, _) {
          final first = bar + 1 - length;
          if (first < 0) return double.nan;
          var squares = 0.0;
          for (var i = 0; i < length; i++) {
            // Rank of the close, with equal closes sharing their average.
            var rank = 0.0;
            for (var j = 0; j < length; j++) {
              if (i == j) continue;
              final order = close[first + i].compareTo(close[first + j]);
              rank += order > 0
                  ? 1
                  : order == 0
                  ? 0.5
                  : 0;
            }
            squares += (rank - i) * (rank - i);
          }
          return 100 * (1 - 6 * squares / (length * (length * length - 1)));
        }),
      ];
    },
  ),
  IndicatorType.relativeVigor: StudySpec(
    params: const <String, num>{'period': 10},
    plots: const <StudyPlot>[
      StudyPlot('rvgi', 'RVGI', _green),
      StudyPlot('signal', 'Signal', _red),
    ],
    levels: const <double>[0],
    build: (b, p) {
      final length = p.length('period');
      final body = _symmetric(b, b.source((c) => c.close - c.open));
      final range = _symmetric(b, b.source((c) => c.high - c.low));
      final vigor = b.ratio(b.sum(body, length), b.sum(range, length));
      return <StudyNode>[vigor, _symmetric(b, vigor)];
    },
  ),
  IndicatorType.relativeVolatility: StudySpec(
    params: const <String, num>{'period': 10, 'smoothing': 14},
    plots: const <StudyPlot>[StudyPlot('rvi', 'RVI', _violet)],
    levels: const <double>[80, 20],
    min: 0,
    max: 100,
    build: (b, p) {
      final close = b.close();
      final change = b.change(close);
      final deviation = b.stdev(close, p.length('period'));
      final smoothing = p.length('smoothing');
      StudyNode side(bool Function(double change) counts) => b.ema(
        b.add(
          (bar, _) => deviation[bar].isNaN || counts(change[bar])
              ? deviation[bar]
              : 0.0,
        ),
        smoothing,
      );
      final up = side((c) => c > 0);
      final down = side((c) => c <= 0);
      return <StudyNode>[
        b.ratio(
          up,
          b.add((bar, _) => up[bar] + down[bar]),
          scale: 100,
          otherwise: 50,
        ),
      ];
    },
  ),
  IndicatorType.smiErgodic: StudySpec(
    params: const <String, num>{'short': 5, 'long': 20, 'signal': 5},
    plots: const <StudyPlot>[
      StudyPlot('osc', 'Oscillator', _green, negativeColor: _red, style: _bars),
      StudyPlot('smi', 'SMI', _blue),
      StudyPlot('signal', 'Signal', _amber),
    ],
    levels: const <double>[0],
    build: (b, p) {
      final smi = _trueStrength(b, p.length('long'), p.length('short'));
      final signal = b.ema(smi, p.length('signal'));
      return <StudyNode>[
        b.add((bar, _) => smi[bar] - signal[bar]),
        smi,
        signal,
      ];
    },
  ),
  IndicatorType.squeezeMomentum: StudySpec(
    params: const <String, num>{'period': 20, 'stdDev': 2, 'multiplier': 1.5},
    plots: const <StudyPlot>[
      StudyPlot(
        'momentum',
        'Momentum',
        _green,
        negativeColor: _red,
        style: _bars,
      ),
      StudyPlot('squeeze', 'Squeeze on', _amber, style: _dots),
    ],
    levels: const <double>[0],
    build: (b, p) {
      final length = p.length('period');
      final close = b.close();
      final average = b.sma(close, length);
      final deviation = b.stdev(close, length);
      final range = b.sma(b.trueRange(), length);
      final top = b.highest(b.source((c) => c.high), length);
      final bottom = b.lowest(b.source((c) => c.low), length);
      final distance = b.add(
        (bar, _) =>
            close[bar] - ((top[bar] + bottom[bar]) / 2 + average[bar]) / 2,
      );
      final inner = p.number('stdDev');
      final outer = p.number('multiplier');
      return <StudyNode>[
        b.linearRegression(distance, length),
        // Bollinger Bands inside the Keltner Channel.
        b.add(
          (bar, _) =>
              inner * deviation[bar] < outer * range[bar] ? 0.0 : double.nan,
        ),
      ];
    },
  ),
  IndicatorType.trendStrength: StudySpec(
    params: const <String, num>{'period': 14},
    plots: const <StudyPlot>[StudyPlot('strength', 'Strength', _blue)],
    levels: const <double>[0],
    min: -1,
    max: 1,
    build: (b, p) {
      final length = math.max(2, p.length('period'));
      final close = b.close();
      final average = b.sma(close, length);
      return <StudyNode>[
        b.add((bar, _) {
          final middle = (length - 1) / 2;
          var products = 0.0;
          var times = 0.0;
          var prices = 0.0;
          for (var k = 0; k < length; k++) {
            final t = k - middle;
            final d = close[bar + 1 - length + k] - average[bar];
            products += t * d;
            times += t * t;
            prices += d * d;
          }
          return prices <= 1e-12 ? 0.0 : products / math.sqrt(times * prices);
        }),
      ];
    },
  ),
  IndicatorType.trueStrength: StudySpec(
    params: const <String, num>{'long': 25, 'short': 13, 'signal': 13},
    plots: const <StudyPlot>[
      StudyPlot('tsi', 'TSI', _blue),
      StudyPlot('signal', 'Signal', _red),
    ],
    levels: const <double>[0],
    build: (b, p) {
      final raw = _trueStrength(b, p.length('long'), p.length('short'));
      final tsi = b.add((bar, _) => 100 * raw[bar]);
      return <StudyNode>[tsi, b.ema(tsi, p.length('signal'))];
    },
  ),
  IndicatorType.ultimateOscillator: StudySpec(
    params: const <String, num>{'short': 7, 'middle': 14, 'long': 28},
    plots: const <StudyPlot>[StudyPlot('uo', 'UO', _red)],
    levels: const <double>[70, 30],
    min: 0,
    max: 100,
    build: (b, p) {
      final range = b.trueRange();
      final pressure = b.add((bar, _) {
        final c = b.candles[bar];
        final last = bar == 0 ? c.low : b.candles[bar - 1].close;
        return c.close - math.min(c.low, last);
      });
      StudyNode average(String key) => b.ratio(
        b.sum(pressure, p.length(key)),
        b.sum(range, p.length(key)),
        otherwise: 0.5,
      );
      final short = average('short');
      final middle = average('middle');
      final long = average('long');
      return <StudyNode>[
        b.add(
          (bar, _) => 100 * (4 * short[bar] + 2 * middle[bar] + long[bar]) / 7,
        ),
      ];
    },
  ),
  IndicatorType.vortex: StudySpec(
    params: const <String, num>{'period': 14},
    plots: const <StudyPlot>[
      StudyPlot('plus', 'VI+', _blue),
      StudyPlot('minus', 'VI-', _red),
    ],
    levels: const <double>[1],
    build: (b, p) {
      final length = p.length('period');
      final range = b.sum(b.trueRange(), length);
      StudyNode line(double Function(Candle now, Candle last) movement) =>
          b.ratio(
            b.sum(
              b.add(
                (bar, _) => bar == 0
                    ? double.nan
                    : movement(b.candles[bar], b.candles[bar - 1]).abs(),
              ),
              length,
            ),
            range,
          );
      return <StudyNode>[
        line((now, last) => now.high - last.low),
        line((now, last) => now.low - last.high),
      ];
    },
  ),
  IndicatorType.waveTrend: StudySpec(
    params: const <String, num>{'channel': 10, 'average': 21, 'signal': 4},
    plots: const <StudyPlot>[
      StudyPlot('wave', 'Wave', _green),
      StudyPlot('signal', 'Signal', _red),
    ],
    levels: const <double>[60, 0, -60],
    build: (b, p) {
      final price = b.source((c) => c.hlc3);
      final channel = p.length('channel');
      final average = b.ema(price, channel);
      final distance = b.add((bar, _) => price[bar] - average[bar]);
      final size = b.ema(b.add((bar, _) => distance[bar].abs()), channel);
      final wave = b.ema(
        b.ratio(distance, size, scale: 1 / 0.015),
        p.length('average'),
      );
      return <StudyNode>[wave, b.sma(wave, p.length('signal'))];
    },
  ),
  IndicatorType.zScore: StudySpec(
    params: const <String, num>{'period': 20},
    plots: const <StudyPlot>[StudyPlot('z', 'Z', _blue)],
    levels: const <double>[2, 0, -2],
    build: (b, p) {
      final length = p.length('period');
      final close = b.close();
      final average = b.sma(close, length);
      return <StudyNode>[
        b.ratio(
          b.add((bar, _) => close[bar] - average[bar]),
          b.stdev(close, length),
        ),
      ];
    },
  ),
};

const List<int> _guppyLengths = <int>[
  3, 5, 8, 10, 12, 15, 30, 35, 40, 45, 50, 60, //
];

/// Writes a line through the swing highs and lows into [out].
void _drawZigZag(List<Candle> candles, double threshold, List<double> out) {
  out.fillRange(0, out.length, double.nan);
  if (candles.length < 2) return;
  final points = <(int, double)>[];
  var high = 0;
  var low = 0;
  var direction = 0;
  for (var i = 1; i < candles.length; i++) {
    final c = candles[i];
    if (direction >= 0 && c.high > candles[high].high) high = i;
    if (direction <= 0 && c.low < candles[low].low) low = i;
    final top = candles[high].high;
    final bottom = candles[low].low;
    if (direction >= 0 && high < i && c.low <= top - top.abs() * threshold) {
      points.add((high, top));
      direction = -1;
      low = i;
    } else if (direction <= 0 &&
        low < i &&
        c.high >= bottom + bottom.abs() * threshold) {
      points.add((low, bottom));
      direction = 1;
      high = i;
    }
  }
  if (direction > 0) points.add((high, candles[high].high));
  if (direction < 0) points.add((low, candles[low].low));
  for (var k = 1; k < points.length; k++) {
    final (from, start) = points[k - 1];
    final (to, end) = points[k];
    for (var i = from; i <= to; i++) {
      out[i] = start + (end - start) * (i - from) / (to - from);
    }
  }
}
