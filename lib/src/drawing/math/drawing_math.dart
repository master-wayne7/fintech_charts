import 'dart:math' as math;
import 'dart:ui';

import '../../models/candle.dart';

/// Statistics computed for a two-point trendline.
class TrendlineStats {
  /// Creates [TrendlineStats].
  const TrendlineStats({
    required this.priceDelta,
    required this.percentChange,
    required this.barCount,
    required this.durationMs,
    required this.angleDegrees,
  });

  /// `p2.price - p1.price`.
  final double priceDelta;

  /// Percentage change relative to `p1.price`.
  final double percentChange;

  /// Signed bar delta between the two anchors.
  final int barCount;

  /// Elapsed milliseconds between the two anchors.
  final int durationMs;

  /// Screen-space inclination angle in degrees (`-90..90` or `0..360`).
  final double angleDegrees;

  /// Computes [TrendlineStats] from domain anchors and screen positions.
  factory TrendlineStats.compute({
    required int t1Ms,
    required double p1,
    required int t2Ms,
    required double p2,
    required Offset s1,
    required Offset s2,
    required List<Candle> candles,
    required int timeframeMs,
  }) {
    final priceDelta = p2 - p1;
    final pct = p1.abs() > 1e-9 ? (priceDelta / p1) * 100.0 : 0.0;
    final durationMs = (t2Ms - t1Ms).abs();
    final barCount = _barsBetweenTimestamps(candles, t1Ms, t2Ms, timeframeMs);
    final dx = s2.dx - s1.dx;
    final dy = -(s2.dy - s1.dy); // Screen Y grows downward; price grows upward.
    final angle = dx.abs() < 1e-6 && dy.abs() < 1e-6
        ? 0.0
        : math.atan2(dy, dx) * 180.0 / math.pi;
    return TrendlineStats(
      priceDelta: priceDelta,
      percentChange: pct,
      barCount: barCount,
      durationMs: durationMs,
      angleDegrees: angle,
    );
  }
}

/// Single Fibonacci ratio level and its computed price.
class FibLevel {
  /// Creates a [FibLevel].
  const FibLevel({
    required this.ratio,
    required this.price,
    required this.color,
  });

  /// Fibonacci ratio (e.g., `0.382`, `0.618`, `1.618`).
  final double ratio;

  /// Price value corresponding to [ratio].
  final double price;

  /// Display color for this level line and fill.
  final Color color;
}

/// Fibonacci retracement and extension calculations.
abstract final class FibonacciMath {
  /// Standard retracement ratios.
  static const List<double> defaultRetracementRatios = <double>[
    0.0,
    0.236,
    0.382,
    0.5,
    0.618,
    0.786,
    1.0,
    1.618,
  ];

  /// Standard trend-based extension ratios.
  static const List<double> defaultExtensionRatios = <double>[
    0.0,
    0.382,
    0.5,
    0.618,
    1.0,
    1.272,
    1.618,
    2.618,
  ];

  static const List<Color> _palette = <Color>[
    Color(0xFF94A3B8),
    Color(0xFFEF4444),
    Color(0xFFF59E0B),
    Color(0xFF22C55E),
    Color(0xFF14B8A6),
    Color(0xFF38BDF8),
    Color(0xFF6366F1),
    Color(0xFFA855F7),
  ];

  /// Computes retracement levels between [startPrice] (`1.0`) and
  /// [endPrice] (`0.0`).
  static List<FibLevel> computeRetracement({
    required double startPrice,
    required double endPrice,
    List<double> ratios = defaultRetracementRatios,
  }) {
    final diff = startPrice - endPrice;
    return List<FibLevel>.generate(ratios.length, (i) {
      final r = ratios[i];
      return FibLevel(
        ratio: r,
        price: endPrice + diff * r,
        color: _palette[i % _palette.length],
      );
    }, growable: false);
  }

  /// Computes 3-point trend-based Fibonacci extension levels from impulse
  /// `(p0 -> p1)` projected from retracement point `p2`.
  static List<FibLevel> computeExtension({
    required double p0,
    required double p1,
    required double p2,
    List<double> ratios = defaultExtensionRatios,
  }) {
    final impulse = p1 - p0;
    return List<FibLevel>.generate(ratios.length, (i) {
      final r = ratios[i];
      return FibLevel(
        ratio: r,
        price: p2 + impulse * r,
        color: _palette[i % _palette.length],
      );
    }, growable: false);
  }
}

/// Gann Box, Gann Square, and Gann Fan ratio math.
abstract final class GannMath {
  /// Default Gann price and time subdivision ratios.
  static const List<double> defaultBoxRatios = <double>[
    0.0,
    0.25,
    0.382,
    0.5,
    0.618,
    0.75,
    1.0,
  ];

  /// Standard Gann fan slopes (`priceMultiplier / timeMultiplier`).
  static const List<(String label, double slopeRatio)> defaultFanAngles =
      <(String, double)>[
        ('1x8', 8.0),
        ('1x4', 4.0),
        ('1x3', 3.0),
        ('1x2', 2.0),
        ('1x1', 1.0),
        ('2x1', 0.5),
        ('3x1', 1.0 / 3.0),
        ('4x1', 0.25),
        ('8x1', 0.125),
      ];
}

/// Elliot Wave cycle degrees controlling vertex label formatting.
enum ElliotWaveDegree {
  subminuette,
  minuette,
  minute,
  minor,
  intermediate,
  primary,
  cycle,
  supercycle,
  grandSupercycle,
}

/// Vertex label sequences for the 5 Elliot Wave tools.
abstract final class ElliotWaveMath {
  static const List<String> _impulse = <String>['0', '1', '2', '3', '4', '5'];
  static const List<String> _correction = <String>['0', 'A', 'B', 'C'];
  static const List<String> _triangle = <String>['0', 'A', 'B', 'C', 'D', 'E'];
  static const List<String> _doubleCombo = <String>['0', 'W', 'X', 'Y', 'Z'];
  static const List<String> _tripleCombo = <String>[
    '0',
    'W',
    'X',
    'Y',
    'X',
    'Z',
  ];

  /// Returns formatted labels for Elliot Wave vertices according to [degree].
  static List<String> labelsFor({
    required String toolName,
    ElliotWaveDegree degree = ElliotWaveDegree.intermediate,
  }) {
    final base = switch (toolName) {
      'elliotImpulse' => _impulse,
      'elliotCorrection' => _correction,
      'elliotTriangle' => _triangle,
      'elliotDoubleCombo' => _doubleCombo,
      'elliotTripleCombo' => _tripleCombo,
      _ => _impulse,
    };

    return base
        .map((token) => _formatToken(token, degree))
        .toList(growable: false);
  }

  static String _formatToken(String token, ElliotWaveDegree degree) {
    if (token == '0') return '';
    return switch (degree) {
      ElliotWaveDegree.subminuette => token.toLowerCase(),
      ElliotWaveDegree.minuette => '(${token.toLowerCase()})',
      ElliotWaveDegree.minute => '[$token]',
      ElliotWaveDegree.minor => token,
      ElliotWaveDegree.intermediate => '($token)',
      ElliotWaveDegree.primary => '{$token}',
      ElliotWaveDegree.cycle => token.toUpperCase(),
      ElliotWaveDegree.supercycle => '(${token.toUpperCase()})',
      ElliotWaveDegree.grandSupercycle => '[[${token.toUpperCase()}]]',
    };
  }
}

/// Computed metrics for Measure, Price Range, Date Range, and Date & Price
/// Range tools.
class RangeMetrics {
  /// Creates [RangeMetrics].
  const RangeMetrics({
    required this.priceDelta,
    required this.percentChange,
    required this.barCount,
    required this.durationMs,
    required this.volumeSum,
  });

  /// Price difference from anchor 0 to anchor 1.
  final double priceDelta;

  /// Percentage change relative to anchor 0 price.
  final double percentChange;

  /// Number of candles spanned.
  final int barCount;

  /// Elapsed time in milliseconds.
  final int durationMs;

  /// Total volume of candles inside `[minTs, maxTs]`.
  final double volumeSum;

  /// Computes [RangeMetrics] across [candles] between two domain points.
  factory RangeMetrics.compute({
    required int t1Ms,
    required double p1,
    required int t2Ms,
    required double p2,
    required List<Candle> candles,
    required int timeframeMs,
  }) {
    final priceDelta = p2 - p1;
    final pct = p1.abs() > 1e-9 ? (priceDelta / p1) * 100.0 : 0.0;
    final minTs = math.min(t1Ms, t2Ms);
    final maxTs = math.max(t1Ms, t2Ms);
    var vol = 0.0;
    for (final c in candles) {
      if (c.timestampMs >= minTs && c.timestampMs <= maxTs) {
        vol += c.volume;
      }
    }
    return RangeMetrics(
      priceDelta: priceDelta,
      percentChange: pct,
      barCount: _barsBetweenTimestamps(candles, t1Ms, t2Ms, timeframeMs),
      durationMs: maxTs - minTs,
      volumeSum: vol,
    );
  }

  /// Formats [durationMs] concisely (`45m`, `3h 15m`, `4d`).
  String formatDuration() {
    final totalMins = (durationMs / Duration.millisecondsPerMinute).round();
    if (totalMins < 60) return '${totalMins}m';
    final hours = totalMins ~/ 60;
    final mins = totalMins % 60;
    if (hours < 24) return mins == 0 ? '${hours}h' : '${hours}h ${mins}m';
    final days = hours ~/ 24;
    final remHours = hours % 24;
    return remHours == 0 ? '${days}d' : '${days}d ${remHours}h';
  }
}

/// Risk/Reward calculations for Long and Short Position drawing tools.
class LongShortMetrics {
  /// Creates [LongShortMetrics].
  const LongShortMetrics({
    required this.isLong,
    required this.entryPrice,
    required this.targetPrice,
    required this.stopPrice,
    required this.rewardAmount,
    required this.riskAmount,
    required this.riskRewardRatio,
    required this.targetPercent,
    required this.stopPercent,
  });

  /// True for Long Position, false for Short Position.
  final bool isLong;

  /// Entry price.
  final double entryPrice;

  /// Take-profit target price.
  final double targetPrice;

  /// Stop-loss price.
  final double stopPrice;

  /// Profit distance per unit.
  final double rewardAmount;

  /// Risk distance per unit.
  final double riskAmount;

  /// `rewardAmount / riskAmount` (or `0` when risk <= 0).
  final double riskRewardRatio;

  /// Target return percentage relative to [entryPrice].
  final double targetPercent;

  /// Stop loss percentage relative to [entryPrice]. Negative when the stop is
  /// on the profitable side of the entry.
  final double stopPercent;

  /// Computes [LongShortMetrics] from entry/target (and optional explicit
  /// [explicitStopPrice]; defaults to 50% of reward distance on the opposite side).
  factory LongShortMetrics.compute({
    required bool isLong,
    required double entryPrice,
    required double endPrice,
    double? explicitStopPrice,
  }) {
    final rawReward = (endPrice - entryPrice).abs();
    final safeReward = rawReward > 1e-6
        ? rawReward
        : math.max(1.0, entryPrice * 0.01);

    final target = isLong
        ? math.max(
            entryPrice + safeReward * 0.01,
            endPrice > entryPrice ? endPrice : entryPrice + safeReward,
          )
        : math.min(
            entryPrice - safeReward * 0.01,
            endPrice < entryPrice ? endPrice : entryPrice - safeReward,
          );

    final stop =
        explicitStopPrice ??
        (isLong
            ? entryPrice - (target - entryPrice) * 0.5
            : entryPrice + (entryPrice - target) * 0.5);

    final rewardAmt = isLong ? (target - entryPrice) : (entryPrice - target);
    final riskAmt = isLong ? (entryPrice - stop) : (stop - entryPrice);
    final rr = riskAmt > 1e-9 ? rewardAmt / riskAmt : 0.0;
    final denom = entryPrice.abs() > 1e-9 ? entryPrice.abs() : 1.0;

    return LongShortMetrics(
      isLong: isLong,
      entryPrice: entryPrice,
      targetPrice: target,
      stopPrice: stop,
      rewardAmount: math.max(0.0, rewardAmt),
      riskAmount: math.max(0.0, riskAmt),
      riskRewardRatio: math.max(0.0, rr),
      targetPercent: (rewardAmt / denom) * 100.0,
      stopPercent: (riskAmt / denom) * 100.0,
    );
  }
}

/// Single output point of an Anchored VWAP calculation.
class AnchoredVwapPoint {
  /// Creates an [AnchoredVwapPoint].
  const AnchoredVwapPoint({
    required this.timestampMs,
    required this.vwap,
    required this.stdDev,
  });

  /// Candle timestamp.
  final int timestampMs;

  /// Cumulative volume-weighted average price from anchor to this bar.
  final double vwap;

  /// Volume-weighted standard deviation from anchor to this bar.
  final double stdDev;

  /// Upper 1-sigma band.
  double get upper1 => vwap + stdDev;

  /// Lower 1-sigma band.
  double get lower1 => vwap - stdDev;

  /// Upper 2-sigma band.
  double get upper2 => vwap + 2.0 * stdDev;

  /// Lower 2-sigma band.
  double get lower2 => vwap - 2.0 * stdDev;
}

/// Source price field used for Anchored VWAP.
enum AnchoredVwapSource { hlc3, ohlc4, hl2, close }

/// Computes cumulative Anchored VWAP and standard-deviation bands starting from
/// an arbitrary anchor timestamp.
abstract final class AnchoredVwapMath {
  /// Computes [AnchoredVwapPoint]s for all candles at or after
  /// [anchorTimestampMs].
  static List<AnchoredVwapPoint> compute({
    required List<Candle> candles,
    required int anchorTimestampMs,
    AnchoredVwapSource source = AnchoredVwapSource.hlc3,
  }) {
    if (candles.isEmpty) return const <AnchoredVwapPoint>[];

    // Binary search for first candle >= anchorTimestampMs.
    var low = 0;
    var high = candles.length;
    while (low < high) {
      final mid = low + ((high - low) >> 1);
      if (candles[mid].timestampMs < anchorTimestampMs) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    if (low >= candles.length) return const <AnchoredVwapPoint>[];

    final out = <AnchoredVwapPoint>[];
    var cumPV = 0.0;
    var cumP2V = 0.0;
    var cumV = 0.0;

    for (var i = low; i < candles.length; i++) {
      final c = candles[i];
      final price = switch (source) {
        AnchoredVwapSource.hlc3 => c.hlc3,
        AnchoredVwapSource.ohlc4 => c.ohlc4,
        AnchoredVwapSource.hl2 => c.hl2,
        AnchoredVwapSource.close => c.close,
      };
      // Guard zero-volume instruments (e.g. index spot candles) with weight 1.
      final vol = c.volume > 0 ? c.volume : 1.0;

      cumPV += price * vol;
      cumP2V += price * price * vol;
      cumV += vol;

      final vwap = cumPV / cumV;
      final variance = math.max(0.0, (cumP2V / cumV) - (vwap * vwap));
      out.add(
        AnchoredVwapPoint(
          timestampMs: c.timestampMs,
          vwap: vwap,
          stdDev: math.sqrt(variance),
        ),
      );
    }
    return out;
  }
}

int _barsBetweenTimestamps(
  List<Candle> candles,
  int t1Ms,
  int t2Ms,
  int timeframeMs,
) {
  if (candles.isEmpty) {
    return ((t2Ms - t1Ms).abs() / math.max(1, timeframeMs)).round();
  }
  final minTs = math.min(t1Ms, t2Ms);
  final maxTs = math.max(t1Ms, t2Ms);
  var count = 0;
  for (final c in candles) {
    if (c.timestampMs >= minTs && c.timestampMs <= maxTs) {
      count++;
    }
  }
  if (count > 0) return math.max(0, count - 1);
  return ((maxTs - minTs) / math.max(1, timeframeMs)).round();
}
