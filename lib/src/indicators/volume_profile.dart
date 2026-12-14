import 'dart:math' as math;

import '../models/candle.dart';

/// Single horizontal price bucket in a Volume Profile histogram.
class VolumeProfileBin {
  /// Creates a [VolumeProfileBin].
  const VolumeProfileBin({
    required this.minPrice,
    required this.maxPrice,
    required this.buyVolume,
    required this.sellVolume,
  });

  /// Lower bound price of this bucket.
  final double minPrice;

  /// Upper bound price of this bucket.
  final double maxPrice;

  /// Bullish candle volume accumulated inside this price bucket.
  final double buyVolume;

  /// Bearish candle volume accumulated inside this price bucket.
  final double sellVolume;

  /// Combined volume (`buyVolume + sellVolume`).
  double get totalVolume => buyVolume + sellVolume;

  /// Center price of this bucket.
  double get midPrice => (minPrice + maxPrice) * 0.5;
}

/// Output of a Visible Range or Anchored Volume Profile (`VPVR`) calculation.
class VolumeProfileResult {
  /// Creates a [VolumeProfileResult].
  const VolumeProfileResult({
    required this.bins,
    required this.pocBinIndex,
    required this.pocPrice,
    required this.vahPrice,
    required this.valPrice,
    required this.maxBinVolume,
    required this.totalVolume,
  });

  /// Price-sorted volume buckets (`bins.first` lowest price, `bins.last` highest).
  final List<VolumeProfileBin> bins;

  /// Index of the Point of Control (highest volume) bin.
  final int pocBinIndex;

  /// Price midpoint of the Point of Control bin.
  final double pocPrice;

  /// Value Area High price boundary covering `valueAreaFraction` around POC.
  final double vahPrice;

  /// Value Area Low price boundary covering `valueAreaFraction` around POC.
  final double valPrice;

  /// Highest bucket total volume across [bins].
  final double maxBinVolume;

  /// Total volume aggregated across all [bins].
  final double totalVolume;
}

/// Pure $O(N + B)$ Visible Range & Anchored Volume Profile calculator.
abstract final class VolumeProfileCalculator {
  /// Computes horizontal volume-by-price buckets, Point of Control (`POC`), and
  /// Value Area High/Low (`VAH` / `VAL`) over `candles[firstIndex..lastIndex]`.
  static VolumeProfileResult? compute({
    required List<Candle> candles,
    int firstIndex = 0,
    int? lastIndex,
    int binCount = 24,
    double valueAreaFraction = 0.70,
  }) {
    if (candles.isEmpty || binCount < 2) return null;
    final start = firstIndex.clamp(0, candles.length - 1);
    final end = (lastIndex ?? (candles.length - 1)).clamp(
      start,
      candles.length - 1,
    );

    var minLow = double.infinity;
    var maxHigh = double.negativeInfinity;
    var totalVol = 0.0;
    for (var i = start; i <= end; i++) {
      final c = candles[i];
      if (!c.isValid) continue;
      if (c.low < minLow) minLow = c.low;
      if (c.high > maxHigh) maxHigh = c.high;
      if (c.volume.isFinite && c.volume > 0) totalVol += c.volume;
    }

    if (!minLow.isFinite || !maxHigh.isFinite || totalVol <= 0.0) {
      return null;
    }
    final priceSpan = maxHigh - minLow;
    if (priceSpan <= 1e-12) {
      final buy = List<double>.filled(1, 0.0);
      final sell = List<double>.filled(1, 0.0);
      for (var i = start; i <= end; i++) {
        final c = candles[i];
        if (c.volume <= 0 || !c.volume.isFinite) continue;
        if (c.isBullish) {
          buy[0] += c.volume;
        } else {
          sell[0] += c.volume;
        }
      }
      final bin = VolumeProfileBin(
        minPrice: minLow,
        maxPrice: maxHigh,
        buyVolume: buy[0],
        sellVolume: sell[0],
      );
      return VolumeProfileResult(
        bins: <VolumeProfileBin>[bin],
        pocBinIndex: 0,
        pocPrice: bin.midPrice,
        vahPrice: maxHigh,
        valPrice: minLow,
        maxBinVolume: bin.totalVolume,
        totalVolume: bin.totalVolume,
      );
    }

    final step = priceSpan / binCount;
    final buyVols = List<double>.filled(binCount, 0.0);
    final sellVols = List<double>.filled(binCount, 0.0);

    for (var i = start; i <= end; i++) {
      final c = candles[i];
      if (!c.isValid || !c.volume.isFinite || c.volume <= 0) continue;
      final isBull = c.isBullish;
      final candleSpan = c.high - c.low;

      if (candleSpan <= 1e-12) {
        final idx = ((c.close - minLow) / step).floor().clamp(0, binCount - 1);
        if (isBull) {
          buyVols[idx] += c.volume;
        } else {
          sellVols[idx] += c.volume;
        }
        continue;
      }

      final firstBin = ((c.low - minLow) / step).floor().clamp(0, binCount - 1);
      final lastBin = ((c.high - minLow) / step).floor().clamp(0, binCount - 1);
      for (var b = firstBin; b <= lastBin; b++) {
        final binLo = minLow + b * step;
        final binHi = binLo + step;
        final overlap = math.max(
          0.0,
          math.min(c.high, binHi) - math.max(c.low, binLo),
        );
        final share = (overlap / candleSpan).clamp(0.0, 1.0) * c.volume;
        if (isBull) {
          buyVols[b] += share;
        } else {
          sellVols[b] += share;
        }
      }
    }

    final bins = List<VolumeProfileBin>.generate(binCount, (int b) {
      final lo = minLow + b * step;
      return VolumeProfileBin(
        minPrice: lo,
        maxPrice: lo + step,
        buyVolume: buyVols[b],
        sellVolume: sellVols[b],
      );
    }, growable: false);

    var pocIdx = 0;
    var maxBinVol = bins.first.totalVolume;
    var sumAll = 0.0;
    for (var b = 0; b < bins.length; b++) {
      final v = bins[b].totalVolume;
      sumAll += v;
      if (v > maxBinVol) {
        maxBinVol = v;
        pocIdx = b;
      }
    }
    if (sumAll <= 0.0) return null;

    // Expand outwards symmetrically (TradingView Value Area algorithm) until
    // cumulative volume reaches `valueAreaFraction` of `sumAll`.
    final targetVol = sumAll * valueAreaFraction.clamp(0.1, 1.0);
    var loIdx = pocIdx;
    var hiIdx = pocIdx;
    var accum = bins[pocIdx].totalVolume;

    while (accum < targetVol && (loIdx > 0 || hiIdx < bins.length - 1)) {
      final upperVol = hiIdx < bins.length - 1
          ? bins[hiIdx + 1].totalVolume
          : -1.0;
      final lowerVol = loIdx > 0 ? bins[loIdx - 1].totalVolume : -1.0;
      if (upperVol >= lowerVol && hiIdx < bins.length - 1) {
        hiIdx++;
        accum += bins[hiIdx].totalVolume;
      } else if (loIdx > 0) {
        loIdx--;
        accum += bins[loIdx].totalVolume;
      } else {
        break;
      }
    }

    return VolumeProfileResult(
      bins: bins,
      pocBinIndex: pocIdx,
      pocPrice: bins[pocIdx].midPrice,
      vahPrice: bins[hiIdx].maxPrice,
      valPrice: bins[loIdx].minPrice,
      maxBinVolume: maxBinVol,
      totalVolume: sumAll,
    );
  }
}
