import 'dart:math' as math;

import '../models/candle.dart';

/// Aggregates lower-timeframe [Candle] bars into any standard or custom
/// [Timeframe] while maintaining strict OHLCV invariants.
abstract final class CandleResampler {
  /// Resamples [source] candles (assumed ascending by timestamp) into [target].
  ///
  /// When [marketHours] is supplied for intraday intervals (`second`, `minute`,
  /// `hour`), buckets anchor cleanly to the exchange session open time so custom
  /// timeframes such as `7m` or `75m` align to market open (e.g. 09:15 IST).
  static List<Candle> resample(
    List<Candle> source,
    Timeframe target, {
    MarketHours? marketHours,
  }) {
    if (source.isEmpty) return const <Candle>[];
    final bucketMs = target.durationMs;
    if (bucketMs <= 0) return List<Candle>.of(source);

    final out = <Candle>[];
    int? currentBucketKey;
    int openTimeMs = 0;
    double open = 0.0;
    double high = 0.0;
    double low = 0.0;
    double close = 0.0;
    double volume = 0.0;

    void flushBucket() {
      if (currentBucketKey == null) return;
      out.add(
        Candle(
          timestampMs: openTimeMs,
          open: open,
          high: high,
          low: low,
          close: close,
          volume: volume,
        ),
      );
    }

    for (final c in source) {
      final bucketStart = _bucketStartMs(c.timestampMs, target, marketHours);
      if (currentBucketKey == null || bucketStart != currentBucketKey) {
        flushBucket();
        currentBucketKey = bucketStart;
        openTimeMs = bucketStart;
        open = c.open;
        high = c.high;
        low = c.low;
        close = c.close;
        volume = c.volume;
      } else {
        high = math.max(high, c.high);
        low = math.min(low, c.low);
        close = c.close;
        volume += c.volume;
      }
    }
    flushBucket();

    return out;
  }

  static int _bucketStartMs(
    int timestampMs,
    Timeframe target,
    MarketHours? marketHours,
  ) {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs, isUtc: true);
    if (target.unit == TimeframeUnit.month) {
      final totalMonths = dt.year * 12 + (dt.month - 1);
      final bucketMonth = (totalMonths ~/ target.value) * target.value;
      final year = bucketMonth ~/ 12;
      final month = (bucketMonth % 12) + 1;
      return DateTime.utc(year, month, 1).millisecondsSinceEpoch;
    }

    if (target.unit == TimeframeUnit.week) {
      final monday = dt.subtract(Duration(days: dt.weekday - 1));
      final mondayUtc = DateTime.utc(monday.year, monday.month, monday.day);
      if (target.value == 1) return mondayUtc.millisecondsSinceEpoch;
      final weekMs = target.durationMs;
      return (mondayUtc.millisecondsSinceEpoch ~/ weekMs) * weekMs;
    }

    if (target.unit == TimeframeUnit.day) {
      final offsetMs = (marketHours?.utcOffsetMinutes ?? 0) * 60000;
      final local = DateTime.fromMillisecondsSinceEpoch(
        timestampMs + offsetMs,
        isUtc: true,
      );
      final localMidnight = DateTime.utc(local.year, local.month, local.day);
      if (target.value == 1) {
        return localMidnight.millisecondsSinceEpoch - offsetMs;
      }
      final dayMs = target.durationMs;
      return (localMidnight.millisecondsSinceEpoch ~/ dayMs) * dayMs - offsetMs;
    }

    final durMs = target.durationMs;
    if (marketHours != null) {
      final offsetMs = marketHours.utcOffsetMinutes * 60000;
      final localMs = timestampMs + offsetMs;
      final localDt = DateTime.fromMillisecondsSinceEpoch(localMs, isUtc: true);
      final localMidnightMs = DateTime.utc(
        localDt.year,
        localDt.month,
        localDt.day,
      ).millisecondsSinceEpoch;
      final sessionOpenLocalMs =
          localMidnightMs + marketHours.openMinutesFromMidnight * 60000;
      final sinceOpen = localMs - sessionOpenLocalMs;
      final slot = sinceOpen >= 0
          ? sinceOpen ~/ durMs
          : -(((-sinceOpen) + durMs - 1) ~/ durMs);
      return sessionOpenLocalMs + slot * durMs - offsetMs;
    }

    return (timestampMs ~/ durMs) * durMs;
  }
}
