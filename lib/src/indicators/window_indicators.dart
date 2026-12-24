import 'dart:math' as math;

import '../models/candle.dart';

// Indicators whose value depends only on the last few bars. The chart and
// scripts share them, and a live tick recomputes just the latest bar. All
// return `null` until there are enough bars.

/// True range of [bar], or its high-low range on the first bar.
double trueRangeAt(List<Candle> candles, int bar) {
  final c = candles[bar];
  if (bar == 0) return c.high - c.low;
  final prevClose = candles[bar - 1].close;
  return math.max(
    c.high - c.low,
    math.max((c.high - prevClose).abs(), (c.low - prevClose).abs()),
  );
}

/// Highest high and lowest low of the last [length] bars, or of the bars
/// there are when [allowPartial] is set. `null` without enough bars.
({double high, double low, bool highIsLater})? candleRange(
  List<Candle> candles,
  int bar,
  int length, {
  bool allowPartial = false,
}) {
  if (bar + 1 < length && !allowPartial) return null;
  final start = math.max(0, bar + 1 - length);
  var highBar = start;
  var lowBar = start;
  for (var i = start + 1; i <= bar; i++) {
    if (candles[i].high > candles[highBar].high) highBar = i;
    if (candles[i].low < candles[lowBar].low) lowBar = i;
  }
  return (
    high: candles[highBar].high,
    low: candles[lowBar].low,
    highIsLater: lowBar <= highBar,
  );
}

/// Average close weighted by volume, or the plain average without volume.
double? vwmaAt(List<Candle> candles, int bar, int length) {
  if (bar + 1 < length) return null;
  var sum = 0.0;
  var weighted = 0.0;
  var volume = 0.0;
  for (var i = bar + 1 - length; i <= bar; i++) {
    final c = candles[i];
    sum += c.close;
    weighted += c.close * c.volume;
    volume += c.volume;
  }
  return volume > 0 ? weighted / volume : sum / length;
}

/// Williams %R: where the close is in the range, from -100 to 0.
double? williamsRAt(List<Candle> candles, int bar, int length) {
  final range = candleRange(candles, bar, length);
  if (range == null) return null;
  final span = range.high - range.low;
  return span <= 1e-12
      ? -50.0
      : (candles[bar].close - range.high) / span * 100.0;
}

/// Aroon: how recent the high and the low of the last [length] bars and the
/// current one are, from 100 (now) to 0. The latest of equal bars counts.
({double up, double down})? aroonAt(List<Candle> candles, int bar, int length) {
  if (bar < length) return null;
  var highBar = bar;
  var lowBar = bar;
  for (var i = bar - 1; i >= bar - length; i--) {
    if (candles[i].high > candles[highBar].high) highBar = i;
    if (candles[i].low < candles[lowBar].low) lowBar = i;
  }
  return (
    up: 100.0 * (length - (bar - highBar)) / length,
    down: 100.0 * (length - (bar - lowBar)) / length,
  );
}

/// Chaikin Money Flow, from -1 to 1. `null` when no bar has volume.
double? chaikinMoneyFlowAt(List<Candle> candles, int bar, int length) {
  if (bar + 1 < length) return null;
  var flow = 0.0;
  var volume = 0.0;
  for (var i = bar + 1 - length; i <= bar; i++) {
    final c = candles[i];
    final span = c.high - c.low;
    if (span > 1e-12) {
      flow += (2.0 * c.close - c.high - c.low) / span * c.volume;
    }
    volume += c.volume;
  }
  return volume > 0 ? flow / volume : null;
}

/// Awesome Oscillator: fast minus slow average of the bars' midpoints.
double? awesomeOscillatorAt(List<Candle> candles, int bar, int fast, int slow) {
  if (bar + 1 < math.max(fast, slow)) return null;
  double average(int length) {
    var sum = 0.0;
    for (var i = bar + 1 - length; i <= bar; i++) {
      sum += candles[i].hl2;
    }
    return sum / length;
  }

  return average(fast) - average(slow);
}

/// Change of the close over [length] bars in percent.
double? rateOfChangeAt(List<Candle> candles, int bar, int length) {
  if (bar < length) return null;
  final before = candles[bar - length].close;
  return before.abs() < 1e-12
      ? null
      : (candles[bar].close - before) / before * 100.0;
}

/// Standard deviation of the close.
double? standardDeviationAt(List<Candle> candles, int bar, int length) {
  if (bar + 1 < length) return null;
  var sum = 0.0;
  for (var i = bar + 1 - length; i <= bar; i++) {
    sum += candles[i].close;
  }
  final mean = sum / length;
  var squares = 0.0;
  for (var i = bar + 1 - length; i <= bar; i++) {
    final d = candles[i].close - mean;
    squares += d * d;
  }
  return math.sqrt(squares / length);
}

/// Choppiness Index: near 100 when price goes sideways, near 0 in a trend.
/// `null` when price did not move at all.
double? choppinessAt(List<Candle> candles, int bar, int length) {
  final range = candleRange(candles, bar, length);
  if (range == null) return null;
  final span = range.high - range.low;
  if (span <= 1e-12) return null;
  var travelled = 0.0;
  for (var i = bar + 1 - length; i <= bar; i++) {
    travelled += trueRangeAt(candles, i);
  }
  return 100.0 * math.log(travelled / span) / math.log(length);
}
