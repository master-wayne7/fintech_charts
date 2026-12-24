import 'dart:math' as math;

import '../indicators/window_indicators.dart';
import '../models/candle.dart';

/// Computes the state after bar `bar` from the state after the bar before it,
/// which is `null` for the first bar.
typedef CandleStudyStep<S> = S Function(
  S? previous,
  List<Candle> candles,
  int bar,
);

/// An indicator that reads candles directly instead of a script series.
///
/// It keeps the state after every bar, so a script may skip bars (inside an
/// `if`) or look back (`ta.obv[3]`) and still get the value the chart's own
/// indicator shows.
class CandleStudy<S extends Object> {
  /// Creates a [CandleStudy] for fixed [params].
  CandleStudy(this.params, this._step);

  /// Arguments the study was created with.
  final List<double> params;

  final CandleStudyStep<S> _step;
  final List<S> _states = <S>[];

  /// State after [bar], computing any bars not covered yet.
  S at(List<Candle> candles, int bar) {
    while (_states.length <= bar) {
      _states.add(
        _step(_states.isEmpty ? null : _states.last, candles, _states.length),
      );
    }
    return _states[bar];
  }

  /// Returns a function dropping every bar computed after this call.
  void Function() save() {
    final count = _states.length;
    return () => _states.length = math.min(count, _states.length);
  }
}

/// UTC calendar day of [candle], which is what the chart's VWAP resets on.
int dayOf(Candle candle) =>
    (candle.timestampMs / Duration.millisecondsPerDay).floor();

/// Volume used as a weight; bars without volume count once.
double weightOf(Candle candle) => candle.volume > 0 ? candle.volume : 1.0;

/// Supertrend state; `atr` is NaN until enough bars have closed.
typedef SupertrendState = ({
  double trSum,
  double atr,
  double upper,
  double lower,
  bool isUp,
});

/// Step of a Supertrend with [length]-bar ATR bands [factor] ATRs wide.
CandleStudyStep<SupertrendState> supertrendStep(double factor, int length) =>
    (SupertrendState? previous, List<Candle> candles, int bar) {
      final c = candles[bar];
      final tr = trueRangeAt(candles, bar);
      final trSum = (previous?.trSum ?? 0.0) + tr;
      if (bar < length - 1) {
        return (
          trSum: trSum,
          atr: double.nan,
          upper: double.nan,
          lower: double.nan,
          isUp: true,
        );
      }
      final isFirst = previous == null || previous.atr.isNaN;
      final atr = isFirst
          ? trSum / length
          : (previous.atr * (length - 1) + tr) / length;
      var upper = c.hl2 + factor * atr;
      var lower = c.hl2 - factor * atr;
      bool isUp;
      if (isFirst) {
        isUp = c.close >= lower;
      } else {
        final prevClose = candles[bar - 1].close;
        if (upper >= previous.upper && prevClose <= previous.upper) {
          upper = previous.upper;
        }
        if (lower <= previous.lower && prevClose >= previous.lower) {
          lower = previous.lower;
        }
        isUp = previous.isUp ? c.close >= lower : c.close > upper;
      }
      return (trSum: trSum, atr: atr, upper: upper, lower: lower, isUp: isUp);
    };

/// Parabolic SAR state; `sar` is NaN on the first bar.
typedef SarState = ({double sar, double extreme, double factor, bool isUp});

/// Step of a Parabolic SAR.
CandleStudyStep<SarState> sarStep(double start, double inc, double max) =>
    (SarState? previous, List<Candle> candles, int bar) {
      final c = candles[bar];
      if (previous == null) {
        // The direction is only known once the second bar exists.
        return (
          sar: double.nan,
          extreme: double.nan,
          factor: start,
          isUp: true,
        );
      }
      final last = candles[bar - 1];
      var (:sar, :extreme, :factor, :isUp) = previous;
      if (bar == 1) {
        isUp = c.close >= last.close;
        sar = isUp ? last.low : last.high;
        extreme = isUp ? last.high : last.low;
      }
      sar += factor * (extreme - sar);
      if (isUp) {
        sar = math.min(sar, last.low);
        if (bar >= 2) sar = math.min(sar, candles[bar - 2].low);
      } else {
        sar = math.max(sar, last.high);
        if (bar >= 2) sar = math.max(sar, candles[bar - 2].high);
      }
      if (isUp ? c.low < sar : c.high > sar) {
        return (
          sar: extreme,
          extreme: isUp ? c.low : c.high,
          factor: start,
          isUp: !isUp,
        );
      }
      if (isUp ? c.high > extreme : c.low < extreme) {
        extreme = isUp ? c.high : c.low;
        factor = math.min(max, factor + inc);
      }
      return (sar: sar, extreme: extreme, factor: factor, isUp: isUp);
    };

/// Directional movement state: smoothed sums, then the values shown.
typedef DmiState = ({
  double tr,
  double up,
  double down,
  double dxSum,
  double plusDi,
  double minusDi,
  double adx,
});

/// Step of +DI and -DI over [length] bars and ADX smoothed over [smoothing].
CandleStudyStep<DmiState> dmiStep(int length, int smoothing) =>
    (DmiState? previous, List<Candle> candles, int bar) {
      if (previous == null) {
        return (
          tr: 0.0,
          up: 0.0,
          down: 0.0,
          dxSum: 0.0,
          plusDi: double.nan,
          minusDi: double.nan,
          adx: double.nan,
        );
      }
      final up = candles[bar].high - candles[bar - 1].high;
      final down = candles[bar - 1].low - candles[bar].low;
      final keep = bar > length ? 1.0 - 1.0 / length : 1.0;
      final trSum = previous.tr * keep + trueRangeAt(candles, bar);
      final upSum = previous.up * keep + (up > down && up > 0 ? up : 0.0);
      final downSum =
          previous.down * keep + (down > up && down > 0 ? down : 0.0);
      if (bar < length) {
        return (
          tr: trSum,
          up: upSum,
          down: downSum,
          dxSum: 0.0,
          plusDi: double.nan,
          minusDi: double.nan,
          adx: double.nan,
        );
      }
      final plusDi = trSum > 1e-12 ? 100.0 * upSum / trSum : 0.0;
      final minusDi = trSum > 1e-12 ? 100.0 * downSum / trSum : 0.0;
      final total = plusDi + minusDi;
      final dx = total > 1e-12 ? 100.0 * (plusDi - minusDi).abs() / total : 0.0;
      final dxSum = previous.dxSum + dx;
      final dxCount = bar - length + 1;
      return (
        tr: trSum,
        up: upSum,
        down: downSum,
        dxSum: dxSum,
        plusDi: plusDi,
        minusDi: minusDi,
        adx: dxCount < smoothing
            ? double.nan
            : dxCount == smoothing
            ? dxSum / smoothing
            : (previous.adx * (smoothing - 1) + dx) / smoothing,
      );
    };

/// Step of On-Balance Volume.
double obvStep(double? previous, List<Candle> candles, int bar) {
  if (previous == null) return 0.0;
  final change = candles[bar].close.compareTo(candles[bar - 1].close);
  return previous + change.sign * candles[bar].volume;
}

/// Step of Cumulative Volume Delta, estimated from each bar's body.
double cvdStep(double? previous, List<Candle> candles, int bar) {
  final c = candles[bar];
  final span = c.high - c.low;
  final ratio = span > 1e-12
      ? ((c.close - c.open) / span).clamp(-1.0, 1.0)
      : 0.0;
  return (previous ?? 0.0) + c.volume * ratio;
}

/// Volume-weighted sums since the start of the day.
typedef VwapState = ({int day, double priceSum, double weight});

/// Step of the daily VWAP of the typical price.
VwapState vwapStep(VwapState? previous, List<Candle> candles, int bar) {
  final c = candles[bar];
  final day = dayOf(c);
  final start = previous == null || previous.day != day
      ? (day: day, priceSum: 0.0, weight: 0.0)
      : previous;
  final weight = weightOf(c);
  return (
    day: day,
    priceSum: start.priceSum + c.hlc3 * weight,
    weight: start.weight + weight,
  );
}

/// High, low and close of one day.
typedef DayRange = ({double high, double low, double close});

/// The current day so far and the day before it.
typedef PivotState = ({int day, DayRange current, DayRange? last});

/// Step collecting the ranges that daily pivot points are made from.
PivotState pivotStep(PivotState? previous, List<Candle> candles, int bar) {
  final c = candles[bar];
  final day = dayOf(c);
  if (previous == null || previous.day != day) {
    return (
      day: day,
      current: (high: c.high, low: c.low, close: c.close),
      last: previous?.current,
    );
  }
  final current = previous.current;
  return (
    day: day,
    current: (
      high: math.max(current.high, c.high),
      low: math.min(current.low, c.low),
      close: c.close,
    ),
    last: previous.last,
  );
}
