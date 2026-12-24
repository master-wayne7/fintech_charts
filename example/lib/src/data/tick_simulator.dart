import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';

/// Produces random-walk live ticks. Activity changes from bar to bar, so quiet
/// and active bars differ in range and volume.
class TickSimulator {
  TickSimulator(this._rng);

  final math.Random _rng;
  double _regime = 1.0;

  /// Returns the next tick after [latest], opening a new bar if [newBar].
  Candle next(Candle latest, Timeframe timeframe, {required bool newBar}) {
    if (newBar) _regime = 0.22 + math.pow(_rng.nextDouble(), 2.4) * 3.1;
    final stepScale = math.max(0.5, latest.close * 0.00018) * _regime;
    final delta = (_rng.nextDouble() - 0.49) * 2.4 * stepScale;
    final close = math.max(10.0, latest.close + delta);
    if (newBar) {
      return Candle(
        timestampMs: const MarketHours().timestampAfterTradingBars(
          anchorTimestampMs: latest.timestampMs,
          barDelta: 1.0,
          timeframe: timeframe,
        ),
        open: latest.close,
        high: math.max(latest.close, close),
        low: math.min(latest.close, close),
        close: close,
        volume: (120.0 + _rng.nextDouble() * 600.0) * _regime,
      );
    }
    final effort = delta.abs() / math.max(0.1, latest.close * 0.0001);
    return Candle(
      timestampMs: latest.timestampMs,
      open: latest.open,
      high: math.max(latest.high, close),
      low: math.min(latest.low, close),
      close: close,
      volume:
          latest.volume +
          (15.0 + effort * 140.0 + _rng.nextDouble() * 95.0) * _regime,
    );
  }

  /// Returns the next tick after [latest], or the first one of the minute that
  /// starts at [newMinuteMs]. [scale] is the tick size as a share of the price.
  Candle nextInMinute(
    Candle latest,
    int? newMinuteMs, {
    required double scale,
  }) {
    if (newMinuteMs != null) {
      _regime = 0.22 + math.pow(_rng.nextDouble(), 2.4) * 3.1;
    }
    final move = (_rng.nextDouble() - 0.495) * 2.4 * _regime;
    final close = math.max(0.5, latest.close * (1 + move * scale));
    final volume =
        (2.0 + move.abs() * 16.0 + _rng.nextDouble() * 9.0) * _regime;
    if (newMinuteMs != null) {
      return Candle(
        timestampMs: newMinuteMs,
        open: latest.close,
        high: math.max(latest.close, close),
        low: math.min(latest.close, close),
        close: close,
        volume: volume,
      );
    }
    return Candle(
      timestampMs: latest.timestampMs,
      open: latest.open,
      high: math.max(latest.high, close),
      low: math.min(latest.low, close),
      close: close,
      volume: latest.volume + volume,
    );
  }
}
