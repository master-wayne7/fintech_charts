import 'dart:math' as math;

import '../models/candle.dart';

/// One value per bar, NaN where there is none.
///
/// A node computes the value of a bar from candles, from nodes added before
/// it and from its own earlier values, never from its current one. Computing
/// a bar again therefore gives the right result without undoing anything.
class StudyNode {
  /// Creates a [StudyNode].
  StudyNode();

  /// Value of every computed bar.
  final List<double> values = <double>[];

  /// Value at [bar], or NaN outside the computed bars.
  double operator [](int bar) =>
      bar < 0 || bar >= values.length ? double.nan : values[bar];

  void _put(int bar, double value) =>
      bar < values.length ? values[bar] = value : values.add(value);
}

/// Builds the nodes of a study and computes them bar by bar.
class StudyBuilder {
  /// Candles the study runs over.
  List<Candle> candles = const <Candle>[];

  final List<void Function(int bar)> _steps = <void Function(int bar)>[];

  /// Computes [bar] in every node.
  void compute(int bar) {
    for (final step in _steps) {
      step(bar);
    }
  }

  /// Adds a node computed by [value], which may read earlier bars of `self`.
  StudyNode add(double Function(int bar, StudyNode self) value) {
    final node = StudyNode();
    _steps.add((int bar) => node._put(bar, value(bar, node)));
    return node;
  }

  /// Adds [count] nodes that are computed together.
  List<StudyNode> addGroup(
    int count,
    List<double> Function(int bar, List<StudyNode> self) values,
  ) {
    final nodes = <StudyNode>[for (var i = 0; i < count; i++) StudyNode()];
    _steps.add((int bar) {
      final result = values(bar, nodes);
      for (var i = 0; i < count; i++) {
        nodes[i]._put(bar, result[i]);
      }
    });
    return nodes;
  }

  /// A value read from each candle.
  StudyNode source(double Function(Candle candle) value) =>
      add((bar, _) => value(candles[bar]));

  /// Closing prices.
  StudyNode close() => source((c) => c.close);

  /// [node] as it was [length] bars earlier.
  StudyNode shift(StudyNode node, int length) =>
      add((bar, _) => node[bar - length]);

  /// Change of [node] over [length] bars.
  StudyNode change(StudyNode node, [int length = 1]) =>
      add((bar, _) => node[bar] - node[bar - length]);

  /// Running total, starting over never; missing values count as zero.
  StudyNode cumulative(StudyNode node) => add((bar, self) {
    final value = node[bar].isFinite ? node[bar] : 0.0;
    return bar == 0 ? value : self[bar - 1] + value;
  });

  /// Sum of the last [length] values.
  StudyNode sum(StudyNode node, int length) =>
      add((bar, _) => _sum(node, bar, length));

  static double _sum(StudyNode node, int bar, int length) {
    var total = 0.0;
    for (var i = bar + 1 - length; i <= bar; i++) {
      total += node[i];
    }
    return total;
  }

  /// Simple moving average.
  StudyNode sma(StudyNode node, int length) =>
      add((bar, _) => _sum(node, bar, length) / length);

  /// Exponential average with a weight of [alpha], starting with the plain
  /// average of [length] values.
  StudyNode _smoothed(StudyNode node, int length, double alpha) =>
      add((bar, self) {
        final last = self[bar - 1];
        return last.isNaN
            ? _sum(node, bar, length) / length
            : node[bar] * alpha + last * (1.0 - alpha);
      });

  /// Exponential moving average.
  StudyNode ema(StudyNode node, int length) =>
      _smoothed(node, length, 2.0 / (length + 1.0));

  /// Wilder's smoothed moving average.
  StudyNode rma(StudyNode node, int length) =>
      _smoothed(node, length, 1.0 / length);

  /// Linearly weighted moving average.
  StudyNode wma(StudyNode node, int length) => add((bar, _) {
    var total = 0.0;
    for (var k = 1; k <= length; k++) {
      total += node[bar - length + k] * k;
    }
    return total / (length * (length + 1) / 2);
  });

  /// Population standard deviation.
  StudyNode stdev(StudyNode node, int length) => add((bar, _) {
    final mean = _sum(node, bar, length) / length;
    var squares = 0.0;
    for (var i = bar + 1 - length; i <= bar; i++) {
      final d = node[i] - mean;
      squares += d * d;
    }
    return math.sqrt(squares / length);
  });

  /// Highest of the last [length] values.
  StudyNode highest(StudyNode node, int length) =>
      add((bar, _) => _extreme(node, bar, length, math.max));

  /// Lowest of the last [length] values.
  StudyNode lowest(StudyNode node, int length) =>
      add((bar, _) => _extreme(node, bar, length, math.min));

  static double _extreme(
    StudyNode node,
    int bar,
    int length,
    double Function(double, double) pick,
  ) {
    var best = node[bar];
    for (var i = bar + 1 - length; i < bar; i++) {
      best = pick(best, node[i]);
    }
    return best;
  }

  /// End of the least squares line through the last [length] values.
  StudyNode linearRegression(StudyNode node, int length) => add((bar, _) {
    if (length < 2) return node[bar];
    final middle = (length - 1) / 2.0;
    final mean = _sum(node, bar, length) / length;
    var products = 0.0;
    var squares = 0.0;
    for (var k = 0; k < length; k++) {
      products += (k - middle) * (node[bar + 1 - length + k] - mean);
      squares += (k - middle) * (k - middle);
    }
    return mean + products / squares * middle;
  });

  /// True range; the high-low range on the first bar.
  StudyNode trueRange() => add((bar, _) {
    final c = candles[bar];
    if (bar == 0) return c.high - c.low;
    final last = candles[bar - 1].close;
    return math.max(c.high, last) - math.min(c.low, last);
  });

  /// Wilder's average true range.
  StudyNode atr(int length) => rma(trueRange(), length);

  /// Relative strength index.
  StudyNode rsi(StudyNode node, int length) {
    final delta = change(node);
    final gain = rma(add((bar, _) => _positive(delta[bar])), length);
    final loss = rma(add((bar, _) => _positive(-delta[bar])), length);
    return add(
      (bar, _) => loss[bar] <= 1e-12
          ? 100.0
          : 100.0 - 100.0 / (1.0 + gain[bar] / loss[bar]),
    );
  }

  static double _positive(double value) => value < 0 ? 0.0 : value;

  /// [part] divided by [whole], or [otherwise] where [whole] is zero.
  StudyNode ratio(
    StudyNode part,
    StudyNode whole, {
    double scale = 1.0,
    double otherwise = 0.0,
  }) => add(
    (bar, _) =>
        whole[bar].abs() < 1e-12 ? otherwise : part[bar] / whole[bar] * scale,
  );

  /// Open, high, low and close of the period before the current one, where
  /// [periodOf] numbers the periods. NaN during the first period.
  List<StudyNode> previousPeriod(int Function(Candle candle) periodOf) {
    bool isNew(int bar) =>
        bar == 0 || periodOf(candles[bar]) != periodOf(candles[bar - 1]);
    final current = addGroup(4, (bar, self) {
      final c = candles[bar];
      return isNew(bar)
          ? <double>[c.open, c.high, c.low, c.close]
          : <double>[
              self[0][bar - 1],
              math.max(self[1][bar - 1], c.high),
              math.min(self[2][bar - 1], c.low),
              c.close,
            ];
    });
    return addGroup(
      4,
      (bar, self) => <double>[
        for (var i = 0; i < 4; i++) (isNew(bar) ? current : self)[i][bar - 1],
      ],
    );
  }
}

/// UTC calendar day of [candle], which is also what VWAP restarts on.
int studyDay(Candle candle) =>
    (candle.timestampMs / Duration.millisecondsPerDay).floor();

/// Week of [candle], from Monday to Sunday UTC.
int studyWeek(Candle candle) => ((studyDay(candle) + 3) / 7).floor();
