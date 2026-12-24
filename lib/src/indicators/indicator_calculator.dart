import 'dart:math' as math;
import 'dart:ui';

import '../drawing/math/drawing_math.dart';
import '../models/candle.dart';
import 'indicator_models.dart';
import 'study_catalog.dart';
import 'window_indicators.dart';

/// Pure $O(N)$ technical indicator computation engine.
abstract final class IndicatorCalculator {
  /// Computes [IndicatorOutput] for [config] over [candles].
  ///
  /// When [incrementalCache] is provided, tail scalar states are stored keyed by
  /// `config.id` so subsequent [updateLastTick] calls update every indicator
  /// in $O(1)$ / $O(P)$ time.
  static IndicatorOutput compute({
    required IndicatorInstanceConfig config,
    required List<Candle> candles,
    Map<String, Object?>? incrementalCache,
  }) {
    if (studyCatalog[config.type] case final spec?) {
      return _computeStudy(config, spec, candles, incrementalCache);
    }
    final closes = candles.map((c) => c.close).toList(growable: false);
    final placement = config.type.defaultPlacement;

    switch (config.type) {
      case IndicatorType.sma:
        final p = math.max(1, config.intParam('period', 20));
        return IndicatorOutput(
          instanceId: config.id,
          type: config.type,
          title: 'SMA ($p)',
          placement: placement,
          series: <IndicatorPlotSeries>[
            IndicatorPlotSeries(
              id: 'sma',
              label: 'SMA',
              values: sma(closes, p),
              color: config.colorAt(0, const Color(0xFF38BDF8)),
            ),
          ],
        );

      case IndicatorType.ema:
        final p = math.max(1, config.intParam('period', 20));
        return IndicatorOutput(
          instanceId: config.id,
          type: config.type,
          title: 'EMA ($p)',
          placement: placement,
          series: <IndicatorPlotSeries>[
            IndicatorPlotSeries(
              id: 'ema',
              label: 'EMA',
              values: ema(closes, p),
              color: config.colorAt(0, const Color(0xFFF59E0B)),
            ),
          ],
        );

      case IndicatorType.wma:
        final p = math.max(1, config.intParam('period', 20));
        return IndicatorOutput(
          instanceId: config.id,
          type: config.type,
          title: 'WMA ($p)',
          placement: placement,
          series: <IndicatorPlotSeries>[
            IndicatorPlotSeries(
              id: 'wma',
              label: 'WMA',
              values: wma(closes, p),
              color: config.colorAt(0, const Color(0xFFA855F7)),
            ),
          ],
        );

      case IndicatorType.dema:
        final p = math.max(1, config.intParam('period', 20));
        return _computeDemaOutput(
          config,
          closes,
          p,
          incrementalCache: incrementalCache,
        );

      case IndicatorType.tema:
        final p = math.max(1, config.intParam('period', 20));
        return _computeTemaOutput(
          config,
          closes,
          p,
          incrementalCache: incrementalCache,
        );

      case IndicatorType.hma:
        final p = math.max(1, config.intParam('period', 20));
        return IndicatorOutput(
          instanceId: config.id,
          type: config.type,
          title: 'HMA ($p)',
          placement: placement,
          series: <IndicatorPlotSeries>[
            IndicatorPlotSeries(
              id: 'hma',
              label: 'HMA',
              values: hma(closes, p),
              color: config.colorAt(0, const Color(0xFFA855F7)),
            ),
          ],
        );

      case IndicatorType.vwap:
        return _computeSessionVwap(config, candles);

      case IndicatorType.bollingerBands:
        final p = math.max(2, config.intParam('period', 20));
        final mult = config.doubleParam('stdDev', 2.0);
        return _computeBollinger(config, closes, p, mult);

      case IndicatorType.keltnerChannel:
        final p = math.max(2, config.intParam('period', 20));
        final mult = config.doubleParam('multiplier', 1.5);
        return _computeKeltner(
          config,
          candles,
          closes,
          p,
          mult,
          incrementalCache: incrementalCache,
        );

      case IndicatorType.donchianChannel:
        final p = math.max(2, config.intParam('period', 20));
        return _computeDonchian(config, candles, p);

      case IndicatorType.supertrend:
        final p = math.max(1, config.intParam('period', 10));
        final mult = config.doubleParam('multiplier', 3.0);
        return _computeSupertrend(
          config,
          candles,
          p,
          mult,
          incrementalCache: incrementalCache,
        );

      case IndicatorType.parabolicSar:
        final step = config.doubleParam('step', 0.02);
        final maxStep = config.doubleParam('maxStep', 0.2);
        return _computeParabolicSar(
          config,
          candles,
          step,
          maxStep,
          incrementalCache: incrementalCache,
        );

      case IndicatorType.ichimoku:
        return _computeIchimoku(config, candles);

      case IndicatorType.pivotPoints:
        return _computePivots(config, candles);

      case IndicatorType.autoFib:
        final lookback = math.max(5, config.intParam('lookback', 50));
        return _computeAutoFib(config, candles, lookback);

      case IndicatorType.volume:
        final maPeriod = math.max(1, config.intParam('maPeriod', 20));
        return _computeVolume(config, candles, maPeriod);

      case IndicatorType.rsi:
        final p = math.max(1, config.intParam('period', 14));
        return _computeRsiOutput(
          config,
          closes,
          p,
          incrementalCache: incrementalCache,
        );

      case IndicatorType.macd:
        final fast = math.max(1, config.intParam('fast', 12));
        final slow = math.max(fast + 1, config.intParam('slow', 26));
        final signal = math.max(1, config.intParam('signal', 9));
        return _computeMacd(
          config,
          closes,
          fast,
          slow,
          signal,
          incrementalCache: incrementalCache,
        );

      case IndicatorType.stochastic:
        final kPeriod = math.max(1, config.intParam('kPeriod', 14));
        final dPeriod = math.max(1, config.intParam('dPeriod', 3));
        return _computeStochastic(config, candles, kPeriod, dPeriod);

      case IndicatorType.adx:
        final p = math.max(2, config.intParam('period', 14));
        return _computeAdx(
          config,
          candles,
          p,
          incrementalCache: incrementalCache,
        );

      case IndicatorType.atr:
        final p = math.max(1, config.intParam('period', 14));
        return IndicatorOutput(
          instanceId: config.id,
          type: config.type,
          title: 'ATR ($p)',
          placement: placement,
          series: <IndicatorPlotSeries>[
            IndicatorPlotSeries(
              id: 'atr',
              label: 'ATR',
              values: atr(candles, p),
              color: config.colorAt(0, const Color(0xFF38BDF8)),
            ),
          ],
        );

      case IndicatorType.cci:
        final p = math.max(1, config.intParam('period', 14));
        return IndicatorOutput(
          instanceId: config.id,
          type: config.type,
          title: 'CCI ($p)',
          placement: placement,
          series: <IndicatorPlotSeries>[
            IndicatorPlotSeries(
              id: 'cci',
              label: 'CCI',
              values: _cci(candles, p),
              color: config.colorAt(0, const Color(0xFF38BDF8)),
            ),
          ],
          levels: const <IndicatorHorizontalLevel>[
            IndicatorHorizontalLevel(
              value: 100.0,
              color: Color(0x88EF4444),
              label: '100',
            ),
            IndicatorHorizontalLevel(
              value: -100.0,
              color: Color(0x8816A34A),
              label: '-100',
            ),
          ],
        );

      case IndicatorType.mfi:
        final p = math.max(1, config.intParam('period', 14));
        return IndicatorOutput(
          instanceId: config.id,
          type: config.type,
          title: 'MFI ($p)',
          placement: placement,
          series: <IndicatorPlotSeries>[
            IndicatorPlotSeries(
              id: 'mfi',
              label: 'MFI',
              values: _mfi(candles, p),
              color: config.colorAt(0, const Color(0xFF38BDF8)),
            ),
          ],
          levels: const <IndicatorHorizontalLevel>[
            IndicatorHorizontalLevel(value: 80.0, color: Color(0x88EF4444)),
            IndicatorHorizontalLevel(value: 20.0, color: Color(0x8816A34A)),
          ],
          yMinHint: 0.0,
          yMaxHint: 100.0,
        );

      case IndicatorType.obv:
        return IndicatorOutput(
          instanceId: config.id,
          type: config.type,
          title: 'OBV',
          placement: placement,
          series: <IndicatorPlotSeries>[
            IndicatorPlotSeries(
              id: 'obv',
              label: 'OBV',
              values: _obv(candles),
              color: config.colorAt(0, const Color(0xFF14B8A6)),
            ),
          ],
        );

      case IndicatorType.cvd:
        return IndicatorOutput(
          instanceId: config.id,
          type: config.type,
          title: 'CVD',
          placement: placement,
          series: <IndicatorPlotSeries>[
            IndicatorPlotSeries(
              id: 'cvd',
              label: 'CVD',
              values: _cvd(candles),
              color: config.colorAt(0, const Color(0xFF14B8A6)),
              negativeColor: config.colorAt(1, const Color(0xFFEF4444)),
              style: IndicatorPlotStyle.histogram,
            ),
          ],
          levels: const <IndicatorHorizontalLevel>[
            IndicatorHorizontalLevel(value: 0.0, color: Color(0x6694A3B8)),
          ],
        );

      case IndicatorType.vwma:
      case IndicatorType.williamsR:
      case IndicatorType.aroon:
      case IndicatorType.chaikinMoneyFlow:
      case IndicatorType.awesomeOscillator:
      case IndicatorType.rateOfChange:
      case IndicatorType.standardDeviation:
      case IndicatorType.choppiness:
        return _computeWindowed(config, candles);

      case IndicatorType.trix:
        return _computeTrix(config, closes, incrementalCache: incrementalCache);

      case IndicatorType.stochasticRsi:
        return _computeStochasticRsi(
          config,
          closes,
          incrementalCache: incrementalCache,
        );

      default:
        throw UnimplementedError('${config.type} has no definition');
    }
  }

  static IndicatorOutput _computeStudy(
    IndicatorInstanceConfig config,
    StudySpec spec,
    List<Candle> candles,
    Map<String, Object?>? incrementalCache,
  ) {
    final run = StudyRun(spec, config.params)..compute(candles, 0);
    incrementalCache?[config.id] = run;
    String shown(num value) => value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
    final params = <String>[
      for (final MapEntry(:key, :value) in spec.params.entries)
        shown(config.params[key] ?? value),
    ];
    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: params.isEmpty
          ? config.type.shortName
          : '${config.type.shortName} (${params.join(', ')})',
      placement: config.type.defaultPlacement,
      series: <IndicatorPlotSeries>[
        for (final (i, plot) in spec.plots.indexed)
          IndicatorPlotSeries(
            id: plot.id,
            label: plot.label,
            values: <double?>[
              for (var bar = 0; bar < candles.length; bar++)
                run.valueAt(i, bar),
            ],
            color: config.colorAt(i, plot.color),
            negativeColor: plot.negativeColor,
            style: plot.style,
          ),
      ],
      bands: <IndicatorCloudBand>[
        if (spec.band case (final upper, final lower))
          IndicatorCloudBand(
            upperSeriesIndex: upper,
            lowerSeriesIndex: lower,
            fillColor: config
                .colorAt(upper, spec.plots[upper].color)
                .withValues(alpha: 0.08),
          ),
      ],
      levels: <IndicatorHorizontalLevel>[
        for (final level in spec.levels)
          IndicatorHorizontalLevel(
            value: level,
            color: const Color(0x6694A3B8),
          ),
      ],
      yMinHint: spec.min,
      yMaxHint: spec.max,
    );
  }

  /// Incrementally updates only the rightmost tail entry (`candles.last`) in
  /// $O(1)$ / $O(P)$ time from [previous] (mutating existing growable series
  /// lists in place when possible, falling back to full [compute] only during
  /// short initial warm-up windows).
  static IndicatorOutput updateLastTick({
    required IndicatorInstanceConfig config,
    required List<Candle> candles,
    required IndicatorOutput previous,
    required bool isAppend,
    Map<String, Object?>? incrementalCache,
  }) {
    final n = candles.length;
    if (n == 0) {
      return compute(
        config: config,
        candles: candles,
        incrementalCache: incrementalCache,
      );
    }

    final expectedPrevLen = isAppend ? n - 1 : n;
    for (final s in previous.series) {
      if (s.values.length != expectedPrevLen) {
        return compute(
          config: config,
          candles: candles,
          incrementalCache: incrementalCache,
        );
      }
    }

    final lastIdx = n - 1;
    final c = candles[lastIdx];

    List<double?> ensureLen(List<double?> src) {
      if (isAppend) {
        try {
          src.add(null);
          return src;
        } catch (_) {
          return List<double?>.of(src, growable: true)..add(null);
        }
      }
      return src;
    }

    IndicatorOutput wrapMutated(
      List<List<double?>> nextLists, {
      List<IndicatorHorizontalLevel>? levels,
    }) {
      var replacedSeries = levels != null;
      final outSeries = <IndicatorPlotSeries>[];
      for (var i = 0; i < previous.series.length; i++) {
        final orig = previous.series[i];
        final list = nextLists[i];
        if (!identical(orig.values, list)) {
          replacedSeries = true;
          outSeries.add(
            IndicatorPlotSeries(
              id: orig.id,
              label: orig.label,
              values: list,
              color: orig.color,
              negativeColor: orig.negativeColor,
              style: orig.style,
              strokeWidth: orig.strokeWidth,
            ),
          );
        } else {
          outSeries.add(orig);
        }
      }
      if (!replacedSeries) return previous;
      return IndicatorOutput(
        instanceId: previous.instanceId,
        type: previous.type,
        title: previous.title,
        placement: previous.placement,
        series: outSeries,
        bands: previous.bands,
        levels: levels ?? previous.levels,
        yMinHint: previous.yMinHint,
        yMaxHint: previous.yMaxHint,
      );
    }

    IndicatorOutput fallbackFull() => compute(
      config: config,
      candles: candles,
      incrementalCache: incrementalCache,
    );

    if (studyCatalog[config.type] case final spec?) {
      final run = incrementalCache?[config.id];
      if (run is! StudyRun ||
          !identical(run.spec, spec) ||
          !identical(run.params, config.params) ||
          run.length != expectedPrevLen) {
        return fallbackFull();
      }
      run.compute(candles, lastIdx);
      return wrapMutated(<List<double?>>[
        for (final (i, s) in previous.series.indexed)
          () {
            final list = ensureLen(s.values);
            final from = math.max(0, lastIdx - spec.rewrites);
            for (var bar = from; bar <= lastIdx; bar++) {
              list[bar] = run.valueAt(i, bar);
            }
            return list;
          }(),
      ]);
    }

    switch (config.type) {
      case IndicatorType.sma:
        final p = math.max(1, config.intParam('period', 20));
        final list = ensureLen(previous.series[0].values);
        if (n < p) {
          list[lastIdx] = null;
        } else {
          var sum = 0.0;
          for (var i = n - p; i < n; i++) {
            sum += candles[i].close;
          }
          list[lastIdx] = sum / p;
        }
        return wrapMutated(<List<double?>>[list]);

      case IndicatorType.ema:
        final p = math.max(1, config.intParam('period', 20));
        if (n <= p) return fallbackFull();
        final list = ensureLen(previous.series[0].values);
        final prevEma = list[lastIdx - 1];
        if (prevEma == null) return fallbackFull();
        final k = 2.0 / (p + 1.0);
        list[lastIdx] = c.close * k + prevEma * (1.0 - k);
        return wrapMutated(<List<double?>>[list]);

      case IndicatorType.wma:
        final p = math.max(1, config.intParam('period', 20));
        final list = ensureLen(previous.series[0].values);
        if (n < p) {
          list[lastIdx] = null;
        } else {
          final denom = p * (p + 1) * 0.5;
          var weighted = 0.0;
          for (var j = 0; j < p; j++) {
            weighted += candles[n - p + j].close * (j + 1);
          }
          list[lastIdx] = weighted / denom;
        }
        return wrapMutated(<List<double?>>[list]);

      case IndicatorType.dema:
        final p = math.max(1, config.intParam('period', 20));
        final rawState = incrementalCache?[config.id];
        if (rawState is! _DemaTailState ||
            rawState.period != p ||
            rawState.length != expectedPrevLen ||
            n <= p * 3) {
          return fallbackFull();
        }
        final prev2 = isAppend ? rawState.last : rawState.prev2;
        final k = 2.0 / (p + 1.0);
        final e1 = c.close * k + prev2.e1 * (1.0 - k);
        final e2 = e1 * k + prev2.e2 * (1.0 - k);
        final list = ensureLen(previous.series[0].values);
        list[lastIdx] = 2.0 * e1 - e2;
        incrementalCache![config.id] = _DemaTailState(
          period: p,
          length: n,
          prev2: prev2,
          last: (e1: e1, e2: e2),
        );
        return wrapMutated(<List<double?>>[list]);

      case IndicatorType.tema:
        final p = math.max(1, config.intParam('period', 20));
        final rawState = incrementalCache?[config.id];
        if (rawState is! _TemaTailState ||
            rawState.period != p ||
            rawState.length != expectedPrevLen ||
            n <= p * 4) {
          return fallbackFull();
        }
        final prev2 = isAppend ? rawState.last : rawState.prev2;
        final k = 2.0 / (p + 1.0);
        final e1 = c.close * k + prev2.e1 * (1.0 - k);
        final e2 = e1 * k + prev2.e2 * (1.0 - k);
        final e3 = e2 * k + prev2.e3 * (1.0 - k);
        final list = ensureLen(previous.series[0].values);
        list[lastIdx] = 3.0 * e1 - 3.0 * e2 + e3;
        incrementalCache![config.id] = _TemaTailState(
          period: p,
          length: n,
          prev2: prev2,
          last: (e1: e1, e2: e2, e3: e3),
        );
        return wrapMutated(<List<double?>>[list]);

      case IndicatorType.hma:
        final p = math.max(1, config.intParam('period', 20));
        final sqrtP = math.max(1, math.sqrt(p.toDouble()).round());
        final windowLen = p + sqrtP + 4;
        if (n <= windowLen) return fallbackFull();
        final list = ensureLen(previous.series[0].values);
        final tailCloses = <double>[
          for (var i = n - windowLen; i < n; i++) candles[i].close,
        ];
        list[lastIdx] = hma(tailCloses, p).last;
        return wrapMutated(<List<double?>>[list]);

      case IndicatorType.vwap:
        final list = ensureLen(previous.series[0].values);
        final dt = c.dateTime;
        final curDay = dt.year * 10000 + dt.month * 100 + dt.day;
        var cumPV = 0.0;
        var cumV = 0.0;
        for (var i = lastIdx; i >= 0; i--) {
          final ci = candles[i];
          final dti = ci.dateTime;
          final dk = dti.year * 10000 + dti.month * 100 + dti.day;
          if (dk != curDay) break;
          final vol = ci.volume > 0 ? ci.volume : 1.0;
          cumPV += ci.hlc3 * vol;
          cumV += vol;
        }
        list[lastIdx] = cumV > 0 ? (cumPV / cumV) : null;
        return wrapMutated(<List<double?>>[list]);

      case IndicatorType.bollingerBands:
        final p = math.max(2, config.intParam('period', 20));
        final mult = config.doubleParam('stdDev', 2.0);
        final upper = ensureLen(previous.series[0].values);
        final basis = ensureLen(previous.series[1].values);
        final lower = ensureLen(previous.series[2].values);
        if (n < p) {
          upper[lastIdx] = null;
          basis[lastIdx] = null;
          lower[lastIdx] = null;
        } else {
          var sum = 0.0;
          for (var i = n - p; i < n; i++) {
            sum += candles[i].close;
          }
          final mean = sum / p;
          var sqSum = 0.0;
          for (var i = n - p; i < n; i++) {
            final d = candles[i].close - mean;
            sqSum += d * d;
          }
          final sd = math.sqrt(sqSum / p);
          basis[lastIdx] = mean;
          upper[lastIdx] = mean + mult * sd;
          lower[lastIdx] = mean - mult * sd;
        }
        return wrapMutated(<List<double?>>[upper, basis, lower]);

      case IndicatorType.keltnerChannel:
        final p = math.max(2, config.intParam('period', 20));
        final mult = config.doubleParam('multiplier', 1.5);
        final rawState = incrementalCache?[config.id];
        if (rawState is! _KeltnerTailState ||
            rawState.period != p ||
            rawState.length != expectedPrevLen ||
            n <= p + 1) {
          return fallbackFull();
        }
        final prev2 = isAppend ? rawState.last : rawState.prev2;
        final k = 2.0 / (p + 1.0);
        final emaVal = c.close * k + prev2.ema * (1.0 - k);
        final trVal = _trueRangeAt(candles, lastIdx);
        final atrVal = (prev2.atr * (p - 1) + trVal) / p;
        final upper = ensureLen(previous.series[0].values);
        final mid = ensureLen(previous.series[1].values);
        final lower = ensureLen(previous.series[2].values);
        mid[lastIdx] = emaVal;
        upper[lastIdx] = emaVal + mult * atrVal;
        lower[lastIdx] = emaVal - mult * atrVal;
        incrementalCache![config.id] = _KeltnerTailState(
          period: p,
          length: n,
          prev2: prev2,
          last: (ema: emaVal, atr: atrVal),
        );
        return wrapMutated(<List<double?>>[upper, mid, lower]);

      case IndicatorType.donchianChannel:
        final p = math.max(2, config.intParam('period', 20));
        final upper = ensureLen(previous.series[0].values);
        final mid = ensureLen(previous.series[1].values);
        final lower = ensureLen(previous.series[2].values);
        if (n < p) {
          upper[lastIdx] = null;
          mid[lastIdx] = null;
          lower[lastIdx] = null;
        } else {
          var hi = -double.infinity;
          var lo = double.infinity;
          for (var i = n - p; i < n; i++) {
            if (candles[i].high > hi) hi = candles[i].high;
            if (candles[i].low < lo) lo = candles[i].low;
          }
          upper[lastIdx] = hi;
          lower[lastIdx] = lo;
          mid[lastIdx] = (hi + lo) * 0.5;
        }
        return wrapMutated(<List<double?>>[upper, mid, lower]);

      case IndicatorType.supertrend:
        final p = math.max(1, config.intParam('period', 10));
        final mult = config.doubleParam('multiplier', 3.0);
        final rawState = incrementalCache?[config.id];
        if (rawState is! _SupertrendTailState ||
            rawState.period != p ||
            rawState.length != expectedPrevLen ||
            n <= p + 1) {
          return fallbackFull();
        }
        final prev2 = isAppend ? rawState.last : rawState.prev2;
        final trVal = _trueRangeAt(candles, lastIdx);
        final atrVal = (prev2.atr * (p - 1) + trVal) / p;
        final basicUpper = c.hl2 + mult * atrVal;
        final basicLower = c.hl2 - mult * atrVal;
        final prevClose = candles[lastIdx - 1].close;
        final finalUpper =
            (basicUpper < prev2.finalUpper || prevClose > prev2.finalUpper)
            ? basicUpper
            : prev2.finalUpper;
        final finalLower =
            (basicLower > prev2.finalLower || prevClose < prev2.finalLower)
            ? basicLower
            : prev2.finalLower;
        var inUptrend = prev2.inUptrend;
        if (inUptrend && c.close < finalLower) {
          inUptrend = false;
        } else if (!inUptrend && c.close > finalUpper) {
          inUptrend = true;
        }
        final bullLine = ensureLen(previous.series[0].values);
        final bearLine = ensureLen(previous.series[1].values);
        bullLine[lastIdx] = inUptrend ? finalLower : null;
        bearLine[lastIdx] = inUptrend ? null : finalUpper;
        incrementalCache![config.id] = _SupertrendTailState(
          period: p,
          length: n,
          prev2: prev2,
          last: (
            atr: atrVal,
            finalUpper: finalUpper,
            finalLower: finalLower,
            inUptrend: inUptrend,
          ),
        );
        return wrapMutated(<List<double?>>[bullLine, bearLine]);

      case IndicatorType.parabolicSar:
        final step = config.doubleParam('step', 0.02);
        final maxStep = config.doubleParam('maxStep', 0.2);
        final rawState = incrementalCache?[config.id];
        if (rawState is! _PsarTailState ||
            rawState.step != step ||
            rawState.maxStep != maxStep ||
            rawState.length != expectedPrevLen ||
            n < 4) {
          return fallbackFull();
        }
        final prev2 = isAppend ? rawState.last : rawState.prev2;
        final prevCandle = candles[lastIdx - 1];
        final prev2Candle = candles[lastIdx - 2];
        var isBull = prev2.isBull;
        var ep = prev2.ep;
        var af = prev2.af;
        var sar = prev2.sar + af * (ep - prev2.sar);
        if (isBull) {
          sar = math.min(sar, prevCandle.low);
          sar = math.min(sar, prev2Candle.low);
          if (c.low < sar) {
            isBull = false;
            sar = ep;
            ep = c.low;
            af = step;
          } else if (c.high > ep) {
            ep = c.high;
            af = math.min(maxStep, af + step);
          }
        } else {
          sar = math.max(sar, prevCandle.high);
          sar = math.max(sar, prev2Candle.high);
          if (c.high > sar) {
            isBull = true;
            sar = ep;
            ep = c.high;
            af = step;
          } else if (c.low < ep) {
            ep = c.low;
            af = math.min(maxStep, af + step);
          }
        }
        final out = ensureLen(previous.series[0].values);
        out[lastIdx] = sar;
        incrementalCache![config.id] = _PsarTailState(
          step: step,
          maxStep: maxStep,
          length: n,
          prev2: prev2,
          last: (sar: sar, ep: ep, af: af, isBull: isBull),
        );
        return wrapMutated(<List<double?>>[out]);

      case IndicatorType.ichimoku:
        final convP = math.max(1, config.intParam('conversion', 9));
        final baseP = math.max(1, config.intParam('base', 26));
        final spanBP = math.max(1, config.intParam('spanB', 52));
        double? tailMid(int p) {
          if (n < p) return null;
          var hi = -double.infinity;
          var lo = double.infinity;
          for (var j = n - p; j < n; j++) {
            if (candles[j].high > hi) hi = candles[j].high;
            if (candles[j].low < lo) lo = candles[j].low;
          }
          return (hi + lo) * 0.5;
        }
        final tenkan = ensureLen(previous.series[0].values);
        final kijun = ensureLen(previous.series[1].values);
        final spanA = ensureLen(previous.series[2].values);
        final spanB = ensureLen(previous.series[3].values);
        final t = tailMid(convP);
        final k = tailMid(baseP);
        tenkan[lastIdx] = t;
        kijun[lastIdx] = k;
        spanA[lastIdx] = (t != null && k != null) ? (t + k) * 0.5 : null;
        spanB[lastIdx] = tailMid(spanBP);
        return wrapMutated(<List<double?>>[tenkan, kijun, spanA, spanB]);

      case IndicatorType.pivotPoints:
        if (!isAppend && n >= 2) {
          final dCur = c.dateTime;
          final dPrev = candles[lastIdx - 1].dateTime;
          if (dCur.year == dPrev.year &&
              dCur.month == dPrev.month &&
              dCur.day == dPrev.day) {
            return previous; // Previous day's OHLC did not change.
          }
        }
        return fallbackFull();

      case IndicatorType.autoFib:
        final lookback = math.max(5, config.intParam('lookback', 50));
        return _computeAutoFib(config, candles, lookback);

      case IndicatorType.volume:
        final maPeriod = math.max(1, config.intParam('maPeriod', 20));
        final volList = ensureLen(previous.series[0].values);
        final maList = ensureLen(previous.series[1].values);
        volList[lastIdx] = c.volume;
        if (n < maPeriod) {
          maList[lastIdx] = null;
        } else {
          var sum = 0.0;
          for (var i = n - maPeriod; i < n; i++) {
            sum += candles[i].volume;
          }
          maList[lastIdx] = sum / maPeriod;
        }
        return wrapMutated(<List<double?>>[volList, maList]);

      case IndicatorType.rsi:
        final p = math.max(1, config.intParam('period', 14));
        final rawState = incrementalCache?[config.id];
        if (rawState is! _RsiTailState ||
            rawState.period != p ||
            rawState.length != expectedPrevLen ||
            n <= p + 1) {
          return fallbackFull();
        }
        final prev2 = isAppend ? rawState.last : rawState.prev2;
        final diff = c.close - candles[lastIdx - 1].close;
        final gain = diff > 0 ? diff : 0.0;
        final loss = diff < 0 ? -diff : 0.0;
        final avgGain = (prev2.avgGain * (p - 1) + gain) / p;
        final avgLoss = (prev2.avgLoss * (p - 1) + loss) / p;
        final rsiVal = avgLoss <= 1e-12
            ? 100.0
            : 100.0 - (100.0 / (1.0 + avgGain / avgLoss));
        final out = ensureLen(previous.series[0].values);
        out[lastIdx] = rsiVal;
        incrementalCache![config.id] = _RsiTailState(
          period: p,
          length: n,
          prev2: prev2,
          last: (avgGain: avgGain, avgLoss: avgLoss),
        );
        return wrapMutated(<List<double?>>[out]);

      case IndicatorType.macd:
        final fast = math.max(1, config.intParam('fast', 12));
        final slow = math.max(fast + 1, config.intParam('slow', 26));
        final signal = math.max(1, config.intParam('signal', 9));
        final rawState = incrementalCache?[config.id];
        if (rawState is! _MacdTailState ||
            rawState.fast != fast ||
            rawState.slow != slow ||
            rawState.signal != signal ||
            rawState.length != expectedPrevLen ||
            n <= slow + signal + 1) {
          return fallbackFull();
        }
        final prev2 = isAppend ? rawState.last : rawState.prev2;
        final kFast = 2.0 / (fast + 1.0);
        final kSlow = 2.0 / (slow + 1.0);
        final kSig = 2.0 / (signal + 1.0);
        final fastVal = c.close * kFast + prev2.fast * (1.0 - kFast);
        final slowVal = c.close * kSlow + prev2.slow * (1.0 - kSlow);
        final macdVal = fastVal - slowVal;
        final sigVal = macdVal * kSig + prev2.signal * (1.0 - kSig);
        final histVal = macdVal - sigVal;
        final histList = ensureLen(previous.series[0].values);
        final macdList = ensureLen(previous.series[1].values);
        final sigList = ensureLen(previous.series[2].values);
        histList[lastIdx] = histVal;
        macdList[lastIdx] = macdVal;
        sigList[lastIdx] = sigVal;
        incrementalCache![config.id] = _MacdTailState(
          fast: fast,
          slow: slow,
          signal: signal,
          length: n,
          prev2: prev2,
          last: (fast: fastVal, slow: slowVal, signal: sigVal),
        );
        return wrapMutated(<List<double?>>[histList, macdList, sigList]);

      case IndicatorType.stochastic:
        final kPeriod = math.max(1, config.intParam('kPeriod', 14));
        final dPeriod = math.max(1, config.intParam('dPeriod', 3));
        final kList = ensureLen(previous.series[0].values);
        final dList = ensureLen(previous.series[1].values);
        if (n < kPeriod) {
          kList[lastIdx] = null;
          dList[lastIdx] = null;
        } else {
          var hi = -double.infinity;
          var lo = double.infinity;
          for (var j = n - kPeriod; j < n; j++) {
            if (candles[j].high > hi) hi = candles[j].high;
            if (candles[j].low < lo) lo = candles[j].low;
          }
          final denom = hi - lo;
          kList[lastIdx] = denom <= 1e-12
              ? 50.0
              : ((c.close - lo) / denom) * 100.0;
          if (n < kPeriod + dPeriod - 1) {
            dList[lastIdx] = null;
          } else {
            var kSum = 0.0;
            var ok = true;
            for (var j = n - dPeriod; j < n; j++) {
              final kv = kList[j];
              if (kv == null) {
                ok = false;
                break;
              }
              kSum += kv;
            }
            dList[lastIdx] = ok ? (kSum / dPeriod) : null;
          }
        }
        return wrapMutated(<List<double?>>[kList, dList]);

      case IndicatorType.adx:
        final p = math.max(2, config.intParam('period', 14));
        final rawState = incrementalCache?[config.id];
        if (rawState is! _AdxTailState ||
            rawState.period != p ||
            rawState.length != expectedPrevLen ||
            n <= p * 2 + 1) {
          return fallbackFull();
        }
        final prev2 = isAppend ? rawState.last : rawState.prev2;
        final prevC = candles[lastIdx - 1];
        final trVal = _trueRangeAt(candles, lastIdx);
        final up = c.high - prevC.high;
        final down = prevC.low - c.low;
        final pDm = (up > down && up > 0) ? up : 0.0;
        final mDm = (down > up && down > 0) ? down : 0.0;
        final sTr = prev2.sTr - (prev2.sTr / p) + trVal;
        final sP = prev2.sP - (prev2.sP / p) + pDm;
        final sM = prev2.sM - (prev2.sM / p) + mDm;
        final pdi = sTr > 1e-12 ? (100.0 * sP / sTr) : 0.0;
        final mdi = sTr > 1e-12 ? (100.0 * sM / sTr) : 0.0;
        final sumDi = pdi + mdi;
        final dxVal = sumDi > 1e-12 ? (100.0 * (pdi - mdi).abs() / sumDi) : 0.0;
        final adxVal = ((prev2.adx * (p - 1)) + dxVal) / p;
        final adxList = ensureLen(previous.series[0].values);
        final pdiList = ensureLen(previous.series[1].values);
        final mdiList = ensureLen(previous.series[2].values);
        adxList[lastIdx] = adxVal;
        pdiList[lastIdx] = pdi;
        mdiList[lastIdx] = mdi;
        incrementalCache![config.id] = _AdxTailState(
          period: p,
          length: n,
          prev2: prev2,
          last: (sTr: sTr, sP: sP, sM: sM, adx: adxVal),
        );
        return wrapMutated(<List<double?>>[adxList, pdiList, mdiList]);

      case IndicatorType.atr:
        final p = math.max(1, config.intParam('period', 14));
        if (n <= p) return fallbackFull();
        final list = ensureLen(previous.series[0].values);
        final prevAtr = list[lastIdx - 1];
        if (prevAtr == null) return fallbackFull();
        final trVal = _trueRangeAt(candles, lastIdx);
        list[lastIdx] = (prevAtr * (p - 1) + trVal) / p;
        return wrapMutated(<List<double?>>[list]);

      case IndicatorType.cci:
        final p = math.max(1, config.intParam('period', 14));
        final list = ensureLen(previous.series[0].values);
        if (n < p) {
          list[lastIdx] = null;
        } else {
          var sum = 0.0;
          for (var j = n - p; j < n; j++) {
            sum += candles[j].hlc3;
          }
          final mean = sum / p;
          var devSum = 0.0;
          for (var j = n - p; j < n; j++) {
            devSum += (candles[j].hlc3 - mean).abs();
          }
          final meanDev = devSum / p;
          list[lastIdx] = meanDev <= 1e-12
              ? 0.0
              : (c.hlc3 - mean) / (0.015 * meanDev);
        }
        return wrapMutated(<List<double?>>[list]);

      case IndicatorType.mfi:
        final p = math.max(1, config.intParam('period', 14));
        final list = ensureLen(previous.series[0].values);
        if (n <= p) {
          list[lastIdx] = null;
        } else {
          var pSum = 0.0;
          var nSum = 0.0;
          for (var j = n - p; j < n; j++) {
            final tp = candles[j].hlc3;
            final prevTp = candles[j - 1].hlc3;
            final mf = tp * (candles[j].volume > 0 ? candles[j].volume : 1.0);
            if (tp > prevTp) {
              pSum += mf;
            } else if (tp < prevTp) {
              nSum += mf;
            }
          }
          list[lastIdx] = nSum <= 1e-12
              ? 100.0
              : 100.0 - (100.0 / (1.0 + pSum / nSum));
        }
        return wrapMutated(<List<double?>>[list]);

      case IndicatorType.obv:
        final list = ensureLen(previous.series[0].values);
        if (n == 1) {
          list[0] = 0.0;
        } else {
          final prevObv = list[lastIdx - 1] ?? 0.0;
          final prevClose = candles[lastIdx - 1].close;
          if (c.close > prevClose) {
            list[lastIdx] = prevObv + c.volume;
          } else if (c.close < prevClose) {
            list[lastIdx] = prevObv - c.volume;
          } else {
            list[lastIdx] = prevObv;
          }
        }
        return wrapMutated(<List<double?>>[list]);

      case IndicatorType.cvd:
        final list = ensureLen(previous.series[0].values);
        final prevCum = n >= 2 ? (list[lastIdx - 1] ?? 0.0) : 0.0;
        final span = c.high - c.low;
        final ratio = span > 1e-12
            ? ((c.close - c.open) / span).clamp(-1.0, 1.0)
            : 0.0;
        list[lastIdx] = prevCum + c.volume * ratio;
        return wrapMutated(<List<double?>>[list]);

      case IndicatorType.vwma:
      case IndicatorType.williamsR:
      case IndicatorType.aroon:
      case IndicatorType.chaikinMoneyFlow:
      case IndicatorType.awesomeOscillator:
      case IndicatorType.rateOfChange:
      case IndicatorType.standardDeviation:
      case IndicatorType.choppiness:
        final values = _windowOf(config)(candles, lastIdx);
        return wrapMutated(<List<double?>>[
          for (final (i, s) in previous.series.indexed)
            ensureLen(s.values)..[lastIdx] = values[i],
        ]);

      case IndicatorType.trix:
        final (:period, :signal) = _trixParams(config);
        final rawState = incrementalCache?[config.id];
        if (rawState is! _TrixTailState ||
            rawState.params != (period: period, signal: signal) ||
            rawState.length != expectedPrevLen) {
          return fallbackFull();
        }
        final prev2 = isAppend ? rawState.last : rawState.prev2;
        final k = 2.0 / (period + 1.0);
        final kSig = 2.0 / (signal + 1.0);
        final e1 = c.close * k + prev2.e1 * (1.0 - k);
        final e2 = e1 * k + prev2.e2 * (1.0 - k);
        final e3 = e2 * k + prev2.e3 * (1.0 - k);
        final value = _trixValue(e3, prev2.e3);
        final sigVal = value * kSig + prev2.signal * (1.0 - kSig);
        final trixList = ensureLen(previous.series[0].values);
        final sigList = ensureLen(previous.series[1].values);
        trixList[lastIdx] = value;
        sigList[lastIdx] = sigVal;
        incrementalCache![config.id] = _TrixTailState(
          params: rawState.params,
          length: n,
          prev2: prev2,
          last: (e1: e1, e2: e2, e3: e3, signal: sigVal),
        );
        return wrapMutated(<List<double?>>[trixList, sigList]);

      case IndicatorType.stochasticRsi:
        final params = _stochRsiParams(config);
        final rawState = incrementalCache?[config.id];
        if (rawState is! _StochRsiTailState ||
            rawState.params != params ||
            rawState.rsi.length != expectedPrevLen) {
          return fallbackFull();
        }
        final p = params.period;
        final prev2 = isAppend ? rawState.last : rawState.prev2;
        final diff = c.close - candles[lastIdx - 1].close;
        final avgGain = (prev2.avgGain * (p - 1) + math.max(0.0, diff)) / p;
        final avgLoss = (prev2.avgLoss * (p - 1) + math.max(0.0, -diff)) / p;
        final rsiVal = avgLoss <= 1e-12
            ? 100.0
            : 100.0 - (100.0 / (1.0 + avgGain / avgLoss));
        final rsiList = rawState.rsi;
        if (isAppend) {
          rsiList.add(rsiVal);
        } else {
          rsiList[lastIdx] = rsiVal;
        }
        final kList = ensureLen(previous.series[0].values);
        final dList = ensureLen(previous.series[1].values);
        kList[lastIdx] = _stochRsiK(rsiList, lastIdx, params);
        dList[lastIdx] = _averageOfLast(kList, lastIdx, params.smoothD);
        incrementalCache![config.id] = _StochRsiTailState(
          params: params,
          rsi: rsiList,
          prev2: prev2,
          last: (avgGain: avgGain, avgLoss: avgLoss),
        );
        return wrapMutated(<List<double?>>[kList, dList]);

      default:
        throw UnimplementedError('${config.type} has no definition');
    }
  }

  /// Values of a window indicator at one bar, in the order of its series.
  static List<double?> Function(List<Candle> candles, int bar) _windowOf(
    IndicatorInstanceConfig config,
  ) {
    final p = _windowPeriod(config);
    return switch (config.type) {
      IndicatorType.vwma => (c, bar) => <double?>[vwmaAt(c, bar, p)],
      IndicatorType.williamsR => (c, bar) => <double?>[williamsRAt(c, bar, p)],
      IndicatorType.aroon => (c, bar) {
        final aroon = aroonAt(c, bar, p);
        return <double?>[aroon?.up, aroon?.down];
      },
      IndicatorType.chaikinMoneyFlow => (c, bar) => <double?>[
        chaikinMoneyFlowAt(c, bar, p),
      ],
      IndicatorType.awesomeOscillator => (c, bar) => <double?>[
        awesomeOscillatorAt(c, bar, p, _awesomeSlow(config)),
      ],
      IndicatorType.rateOfChange => (c, bar) => <double?>[
        rateOfChangeAt(c, bar, p),
      ],
      IndicatorType.standardDeviation => (c, bar) => <double?>[
        standardDeviationAt(c, bar, p),
      ],
      IndicatorType.choppiness => (c, bar) => <double?>[
        choppinessAt(c, bar, p),
      ],
      _ => throw ArgumentError.value(config.type, 'type', 'has no window'),
    };
  }

  static int _windowPeriod(IndicatorInstanceConfig config) =>
      switch (config.type) {
        IndicatorType.awesomeOscillator => math.max(
          1,
          config.intParam('fast', 5),
        ),
        IndicatorType.rateOfChange => math.max(1, config.intParam('period', 9)),
        // The logarithm of a single bar's length is zero.
        IndicatorType.choppiness => math.max(2, config.intParam('period', 14)),
        IndicatorType.williamsR ||
        IndicatorType.aroon => math.max(1, config.intParam('period', 14)),
        _ => math.max(1, config.intParam('period', 20)),
      };

  static int _awesomeSlow(IndicatorInstanceConfig config) =>
      math.max(1, config.intParam('slow', 34));

  static IndicatorOutput _computeWindowed(
    IndicatorInstanceConfig config,
    List<Candle> candles,
  ) {
    final p = _windowPeriod(config);
    final valuesAt = _windowOf(config);
    final rows = <List<double?>>[
      for (var bar = 0; bar < candles.length; bar++) valuesAt(candles, bar),
    ];

    IndicatorPlotSeries line(
      String id,
      String label,
      Color color, {
      int index = 0,
    }) => IndicatorPlotSeries(
      id: id,
      label: label,
      values: <double?>[for (final row in rows) row[index]],
      color: config.colorAt(index, color),
    );

    IndicatorOutput output(
      String title,
      List<IndicatorPlotSeries> series, {
      List<IndicatorHorizontalLevel> levels =
          const <IndicatorHorizontalLevel>[],
      double? min,
      double? max,
    }) => IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: title,
      placement: config.type.defaultPlacement,
      series: series,
      levels: levels,
      yMinHint: min,
      yMaxHint: max,
    );

    const blue = Color(0xFF38BDF8);
    const teal = Color(0xFF14B8A6);
    const green = Color(0xFF16A34A);
    const red = Color(0xFFEF4444);
    const zero = <IndicatorHorizontalLevel>[
      IndicatorHorizontalLevel(value: 0.0, color: Color(0x6694A3B8)),
    ];

    return switch (config.type) {
      IndicatorType.vwma => output('VWMA ($p)', <IndicatorPlotSeries>[
        line('vwma', 'VWMA', const Color(0xFFA855F7)),
      ]),
      IndicatorType.williamsR => output(
        '%R ($p)',
        <IndicatorPlotSeries>[line('percentR', '%R', blue)],
        levels: const <IndicatorHorizontalLevel>[
          IndicatorHorizontalLevel(value: -20.0, color: Color(0x88EF4444)),
          IndicatorHorizontalLevel(value: -80.0, color: Color(0x8816A34A)),
        ],
        min: -100.0,
        max: 0.0,
      ),
      IndicatorType.aroon => output(
        'Aroon ($p)',
        <IndicatorPlotSeries>[
          line('up', 'Up', green),
          line('down', 'Down', red, index: 1),
        ],
        min: 0.0,
        max: 100.0,
      ),
      IndicatorType.chaikinMoneyFlow => output(
        'CMF ($p)',
        <IndicatorPlotSeries>[line('cmf', 'CMF', teal)],
        levels: zero,
      ),
      IndicatorType.awesomeOscillator => output(
        'AO ($p, ${_awesomeSlow(config)})',
        <IndicatorPlotSeries>[
          IndicatorPlotSeries(
            id: 'ao',
            label: 'AO',
            values: <double?>[for (final row in rows) row[0]],
            color: config.colorAt(0, green),
            negativeColor: config.colorAt(1, red),
            style: IndicatorPlotStyle.histogram,
          ),
        ],
        levels: zero,
      ),
      IndicatorType.rateOfChange => output('ROC ($p)', <IndicatorPlotSeries>[
        line('roc', 'ROC', blue),
      ], levels: zero),
      IndicatorType.standardDeviation => output(
        'StDev ($p)',
        <IndicatorPlotSeries>[line('stdev', 'StDev', teal)],
      ),
      IndicatorType.choppiness => output(
        'CHOP ($p)',
        <IndicatorPlotSeries>[line('chop', 'CHOP', blue)],
        levels: const <IndicatorHorizontalLevel>[
          IndicatorHorizontalLevel(value: 61.8, color: Color(0x6694A3B8)),
          IndicatorHorizontalLevel(value: 38.2, color: Color(0x6694A3B8)),
        ],
        min: 0.0,
        max: 100.0,
      ),
      _ => throw ArgumentError.value(config.type, 'type', 'has no window'),
    };
  }

  static ({int period, int signal}) _trixParams(
    IndicatorInstanceConfig config,
  ) => (
    period: math.max(1, config.intParam('period', 18)),
    signal: math.max(1, config.intParam('signal', 9)),
  );

  /// Change of the triple average in hundredths of a percent.
  static double _trixValue(double average, double previous) =>
      previous.abs() < 1e-12
      ? 0.0
      : (average - previous) / previous.abs() * 10000.0;

  static IndicatorOutput _computeTrix(
    IndicatorInstanceConfig config,
    List<double> closes, {
    Map<String, Object?>? incrementalCache,
  }) {
    final params = _trixParams(config);
    final (:period, :signal) = params;
    final n = closes.length;
    final e1 = ema(closes, period);
    final e2 = _emaNullable(e1, period);
    final e3 = _emaNullable(e2, period);
    final values = List<double?>.generate(n, (i) {
      if (i == 0 || e3[i - 1] == null) return null;
      return _trixValue(e3[i]!, e3[i - 1]!);
    });
    final signals = _emaNullable(values, signal);
    if (incrementalCache != null && n >= 2 && signals[n - 2] != null) {
      _TrixTail at(int i) =>
          (e1: e1[i]!, e2: e2[i]!, e3: e3[i]!, signal: signals[i]!);
      incrementalCache[config.id] = _TrixTailState(
        params: params,
        length: n,
        prev2: at(n - 2),
        last: at(n - 1),
      );
    }
    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'TRIX ($period, $signal)',
      placement: config.type.defaultPlacement,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'trix',
          label: 'TRIX',
          values: values,
          color: config.colorAt(0, const Color(0xFF38BDF8)),
        ),
        IndicatorPlotSeries(
          id: 'signal',
          label: 'Signal',
          values: signals,
          color: config.colorAt(1, const Color(0xFFF59E0B)),
        ),
      ],
      levels: const <IndicatorHorizontalLevel>[
        IndicatorHorizontalLevel(value: 0.0, color: Color(0x6694A3B8)),
      ],
    );
  }

  static _StochRsiParams _stochRsiParams(IndicatorInstanceConfig config) => (
    period: math.max(1, config.intParam('period', 14)),
    stochPeriod: math.max(1, config.intParam('stochPeriod', 14)),
    smoothK: math.max(1, config.intParam('smoothK', 3)),
    smoothD: math.max(1, config.intParam('smoothD', 3)),
  );

  static double? _averageOfLast(List<double?> values, int bar, int length) {
    if (bar + 1 < length) return null;
    var sum = 0.0;
    for (var i = bar + 1 - length; i <= bar; i++) {
      final v = values[i];
      if (v == null) return null;
      sum += v;
    }
    return sum / length;
  }

  /// %K at [bar]: where the RSI is in its recent range, then smoothed.
  static double? _stochRsiK(
    List<double?> rsi,
    int bar,
    _StochRsiParams params,
  ) {
    final (:period, :stochPeriod, :smoothK, smoothD: _) = params;
    // The first RSI value is at index `period`.
    if (bar < period + stochPeriod + smoothK - 2) return null;
    var sum = 0.0;
    for (var i = bar + 1 - smoothK; i <= bar; i++) {
      var high = -double.infinity;
      var low = double.infinity;
      for (var j = i + 1 - stochPeriod; j <= i; j++) {
        high = math.max(high, rsi[j]!);
        low = math.min(low, rsi[j]!);
      }
      final span = high - low;
      sum += span <= 1e-12 ? 50.0 : (rsi[i]! - low) / span * 100.0;
    }
    return sum / smoothK;
  }

  static IndicatorOutput _computeStochasticRsi(
    IndicatorInstanceConfig config,
    List<double> closes, {
    Map<String, Object?>? incrementalCache,
  }) {
    final params = _stochRsiParams(config);
    final n = closes.length;
    final rsiCache = <String, Object?>{};
    final rsi = _computeRsiOutput(
      config,
      closes,
      params.period,
      incrementalCache: rsiCache,
    ).series.single.values;
    final kValues = List<double?>.generate(
      n,
      (i) => _stochRsiK(rsi, i, params),
    );
    final dValues = List<double?>.generate(
      n,
      (i) => _averageOfLast(kValues, i, params.smoothD),
    );
    if (incrementalCache != null) {
      final tail = rsiCache[config.id];
      if (tail is _RsiTailState) {
        incrementalCache[config.id] = _StochRsiTailState(
          params: params,
          rsi: rsi,
          prev2: tail.prev2,
          last: tail.last,
        );
      }
    }
    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title:
          'StochRSI (${params.period}, ${params.stochPeriod}, '
          '${params.smoothK}, ${params.smoothD})',
      placement: config.type.defaultPlacement,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'k',
          label: '%K',
          values: kValues,
          color: config.colorAt(0, const Color(0xFF38BDF8)),
        ),
        IndicatorPlotSeries(
          id: 'd',
          label: '%D',
          values: dValues,
          color: config.colorAt(1, const Color(0xFFF59E0B)),
        ),
      ],
      levels: const <IndicatorHorizontalLevel>[
        IndicatorHorizontalLevel(value: 80.0, color: Color(0x88EF4444)),
        IndicatorHorizontalLevel(value: 20.0, color: Color(0x8816A34A)),
      ],
      yMinHint: 0.0,
      yMaxHint: 100.0,
    );
  }

  static double _trueRangeAt(List<Candle> candles, int i) {
    final c = candles[i];
    if (i == 0) return c.high - c.low;
    final prevClose = candles[i - 1].close;
    return math.max(
      c.high - c.low,
      math.max((c.high - prevClose).abs(), (c.low - prevClose).abs()),
    );
  }

  static IndicatorOutput _computeDemaOutput(
    IndicatorInstanceConfig config,
    List<double> values,
    int period, {
    Map<String, Object?>? incrementalCache,
  }) {
    final e1 = ema(values, period);
    final e2 = _emaNullable(e1, period);
    final n = values.length;
    final out = List<double?>.generate(
      n,
      (i) => (e1[i] == null || e2[i] == null) ? null : (2.0 * e1[i]! - e2[i]!),
    );
    if (incrementalCache != null &&
        n > period * 3 &&
        e1[n - 2] != null &&
        e2[n - 2] != null &&
        e1[n - 1] != null &&
        e2[n - 1] != null) {
      incrementalCache[config.id] = _DemaTailState(
        period: period,
        length: n,
        prev2: (e1: e1[n - 2]!, e2: e2[n - 2]!),
        last: (e1: e1[n - 1]!, e2: e2[n - 1]!),
      );
    }
    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'DEMA ($period)',
      placement: config.type.defaultPlacement,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'dema',
          label: 'DEMA',
          values: out,
          color: config.colorAt(0, const Color(0xFFA855F7)),
        ),
      ],
    );
  }

  static IndicatorOutput _computeTemaOutput(
    IndicatorInstanceConfig config,
    List<double> values,
    int period, {
    Map<String, Object?>? incrementalCache,
  }) {
    final e1 = ema(values, period);
    final e2 = _emaNullable(e1, period);
    final e3 = _emaNullable(e2, period);
    final n = values.length;
    final out = List<double?>.generate(
      n,
      (i) => (e1[i] == null || e2[i] == null || e3[i] == null)
          ? null
          : (3.0 * e1[i]! - 3.0 * e2[i]! + e3[i]!),
    );
    if (incrementalCache != null &&
        n > period * 4 &&
        e1[n - 2] != null &&
        e2[n - 2] != null &&
        e3[n - 2] != null &&
        e1[n - 1] != null &&
        e2[n - 1] != null &&
        e3[n - 1] != null) {
      incrementalCache[config.id] = _TemaTailState(
        period: period,
        length: n,
        prev2: (e1: e1[n - 2]!, e2: e2[n - 2]!, e3: e3[n - 2]!),
        last: (e1: e1[n - 1]!, e2: e2[n - 1]!, e3: e3[n - 1]!),
      );
    }
    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'TEMA ($period)',
      placement: config.type.defaultPlacement,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'tema',
          label: 'TEMA',
          values: out,
          color: config.colorAt(0, const Color(0xFFA855F7)),
        ),
      ],
    );
  }

  static IndicatorOutput _computeRsiOutput(
    IndicatorInstanceConfig config,
    List<double> values,
    int period, {
    Map<String, Object?>? incrementalCache,
  }) {
    final n = values.length;
    final out = List<double?>.filled(n, null, growable: true);
    if (n > period && period > 0) {
      var gainSum = 0.0;
      var lossSum = 0.0;
      for (var i = 1; i <= period; i++) {
        final diff = values[i] - values[i - 1];
        if (diff >= 0) {
          gainSum += diff;
        } else {
          lossSum -= diff;
        }
      }
      var avgGain = gainSum / period;
      var avgLoss = lossSum / period;
      out[period] = avgLoss <= 1e-12
          ? 100.0
          : 100.0 - (100.0 / (1.0 + avgGain / avgLoss));

      var prevGain = avgGain;
      var prevLoss = avgLoss;
      for (var i = period + 1; i < n; i++) {
        prevGain = avgGain;
        prevLoss = avgLoss;
        final diff = values[i] - values[i - 1];
        final gain = diff > 0 ? diff : 0.0;
        final loss = diff < 0 ? -diff : 0.0;
        avgGain = (avgGain * (period - 1) + gain) / period;
        avgLoss = (avgLoss * (period - 1) + loss) / period;
        out[i] = avgLoss <= 1e-12
            ? 100.0
            : 100.0 - (100.0 / (1.0 + avgGain / avgLoss));
      }
      if (incrementalCache != null && n > period + 1) {
        incrementalCache[config.id] = _RsiTailState(
          period: period,
          length: n,
          prev2: (avgGain: prevGain, avgLoss: prevLoss),
          last: (avgGain: avgGain, avgLoss: avgLoss),
        );
      }
    }
    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'RSI ($period)',
      placement: config.type.defaultPlacement,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'rsi',
          label: 'RSI',
          values: out,
          color: config.colorAt(0, const Color(0xFFA855F7)),
        ),
      ],
      levels: const <IndicatorHorizontalLevel>[
        IndicatorHorizontalLevel(
          value: 70.0,
          color: Color(0x88EF4444),
          label: '70',
        ),
        IndicatorHorizontalLevel(
          value: 30.0,
          color: Color(0x8816A34A),
          label: '30',
        ),
      ],
      yMinHint: 0.0,
      yMaxHint: 100.0,
    );
  }

  /// Rolling Simple Moving Average.
  static List<double?> sma(List<double> values, int period) {
    final n = values.length;
    final out = List<double?>.filled(n, null);
    if (n < period || period <= 0) return out;
    var sum = 0.0;
    for (var i = 0; i < n; i++) {
      sum += values[i];
      if (i >= period) sum -= values[i - period];
      if (i >= period - 1) {
        out[i] = sum / period;
      }
    }
    return out;
  }

  /// Rolling Exponential Moving Average seeded by initial SMA.
  static List<double?> ema(List<double> values, int period) {
    final n = values.length;
    final out = List<double?>.filled(n, null);
    if (n < period || period <= 0) return out;
    var sum = 0.0;
    for (var i = 0; i < period; i++) {
      sum += values[i];
    }
    var prev = sum / period;
    out[period - 1] = prev;
    final k = 2.0 / (period + 1.0);
    for (var i = period; i < n; i++) {
      prev = values[i] * k + prev * (1.0 - k);
      out[i] = prev;
    }
    return out;
  }

  /// Linearly Weighted Moving Average.
  static List<double?> wma(List<double> values, int period) {
    final n = values.length;
    final out = List<double?>.filled(n, null);
    if (n < period || period <= 0) return out;
    final denom = period * (period + 1) * 0.5;
    for (var i = period - 1; i < n; i++) {
      var weighted = 0.0;
      for (var j = 0; j < period; j++) {
        weighted += values[i - period + 1 + j] * (j + 1);
      }
      out[i] = weighted / denom;
    }
    return out;
  }

  /// Double Exponential Moving Average (`2 * EMA - EMA(EMA)`).
  static List<double?> dema(List<double> values, int period) {
    final e1 = ema(values, period);
    final e2 = _emaNullable(e1, period);
    return List<double?>.generate(values.length, (i) {
      if (e1[i] == null || e2[i] == null) return null;
      return 2.0 * e1[i]! - e2[i]!;
    });
  }

  /// Triple Exponential Moving Average (`3*E1 - 3*E2 + E3`).
  static List<double?> tema(List<double> values, int period) {
    final e1 = ema(values, period);
    final e2 = _emaNullable(e1, period);
    final e3 = _emaNullable(e2, period);
    return List<double?>.generate(values.length, (i) {
      if (e1[i] == null || e2[i] == null || e3[i] == null) return null;
      return 3.0 * e1[i]! - 3.0 * e2[i]! + e3[i]!;
    });
  }

  /// Hull Moving Average (`WMA(2*WMA(n/2) - WMA(n), sqrt(n))`).
  static List<double?> hma(List<double> values, int period) {
    final half = math.max(1, period ~/ 2);
    final sqrtP = math.max(1, math.sqrt(period.toDouble()).round());
    final wHalf = wma(values, half);
    final wFull = wma(values, period);
    final diff = List<double?>.generate(values.length, (i) {
      if (wHalf[i] == null || wFull[i] == null) return null;
      return 2.0 * wHalf[i]! - wFull[i]!;
    });
    return _wmaNullable(diff, sqrtP);
  }

  /// Wilder's Average True Range.
  static List<double?> atr(List<Candle> candles, int period) {
    final n = candles.length;
    final out = List<double?>.filled(n, null);
    if (n == 0 || period <= 0 || n < period) return out;

    final tr = List<double>.filled(n, 0.0);
    tr[0] = candles[0].high - candles[0].low;
    for (var i = 1; i < n; i++) {
      final c = candles[i];
      final prevClose = candles[i - 1].close;
      tr[i] = math.max(
        c.high - c.low,
        math.max((c.high - prevClose).abs(), (c.low - prevClose).abs()),
      );
    }

    var sum = 0.0;
    for (var i = 0; i < period; i++) {
      sum += tr[i];
    }
    var prevAtr = sum / period;
    out[period - 1] = prevAtr;
    for (var i = period; i < n; i++) {
      prevAtr = (prevAtr * (period - 1) + tr[i]) / period;
      out[i] = prevAtr;
    }
    return out;
  }

  /// Wilder's Relative Strength Index (0..100).
  static List<double?> rsi(List<double> values, int period) {
    final n = values.length;
    final out = List<double?>.filled(n, null);
    if (n <= period || period <= 0) return out;

    var gainSum = 0.0;
    var lossSum = 0.0;
    for (var i = 1; i <= period; i++) {
      final diff = values[i] - values[i - 1];
      if (diff >= 0) {
        gainSum += diff;
      } else {
        lossSum -= diff;
      }
    }

    var avgGain = gainSum / period;
    var avgLoss = lossSum / period;
    out[period] = avgLoss <= 1e-12
        ? 100.0
        : 100.0 - (100.0 / (1.0 + avgGain / avgLoss));

    for (var i = period + 1; i < n; i++) {
      final diff = values[i] - values[i - 1];
      final gain = diff > 0 ? diff : 0.0;
      final loss = diff < 0 ? -diff : 0.0;
      avgGain = (avgGain * (period - 1) + gain) / period;
      avgLoss = (avgLoss * (period - 1) + loss) / period;
      out[i] = avgLoss <= 1e-12
          ? 100.0
          : 100.0 - (100.0 / (1.0 + avgGain / avgLoss));
    }
    return out;
  }

  static IndicatorOutput _computeSessionVwap(
    IndicatorInstanceConfig config,
    List<Candle> candles,
  ) {
    final out = List<double?>.filled(candles.length, null);
    var cumPV = 0.0;
    var cumV = 0.0;
    int? currentDayKey;

    for (var i = 0; i < candles.length; i++) {
      final c = candles[i];
      final dt = c.dateTime;
      final dayKey = dt.year * 10000 + dt.month * 100 + dt.day;
      if (currentDayKey != dayKey) {
        currentDayKey = dayKey;
        cumPV = 0.0;
        cumV = 0.0;
      }
      final vol = c.volume > 0 ? c.volume : 1.0;
      cumPV += c.hlc3 * vol;
      cumV += vol;
      out[i] = cumPV / cumV;
    }

    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'VWAP',
      placement: IndicatorPlacement.overlay,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'vwap',
          label: 'VWAP',
          values: out,
          color: config.colorAt(0, const Color(0xFFEC4899)),
        ),
      ],
    );
  }

  static IndicatorOutput _computeBollinger(
    IndicatorInstanceConfig config,
    List<double> closes,
    int period,
    double stdDevMult,
  ) {
    final n = closes.length;
    final basis = sma(closes, period);
    final upper = List<double?>.filled(n, null);
    final lower = List<double?>.filled(n, null);

    for (var i = period - 1; i < n; i++) {
      final mean = basis[i]!;
      var sqSum = 0.0;
      for (var j = i - period + 1; j <= i; j++) {
        final d = closes[j] - mean;
        sqSum += d * d;
      }
      final sd = math.sqrt(sqSum / period);
      upper[i] = mean + stdDevMult * sd;
      lower[i] = mean - stdDevMult * sd;
    }

    final cBand = config.colorAt(0, const Color(0xFF38BDF8));
    final cMid = config.colorAt(1, const Color(0xFFF59E0B));
    final cLower = config.colorAt(2, cBand);

    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'BB ($period, ${stdDevMult.toStringAsFixed(1)})',
      placement: IndicatorPlacement.overlay,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'upper',
          label: 'Upper',
          values: upper,
          color: cBand,
        ),
        IndicatorPlotSeries(
          id: 'basis',
          label: 'Basis',
          values: basis,
          color: cMid,
        ),
        IndicatorPlotSeries(
          id: 'lower',
          label: 'Lower',
          values: lower,
          color: cLower,
        ),
      ],
      bands: <IndicatorCloudBand>[
        IndicatorCloudBand(
          upperSeriesIndex: 0,
          lowerSeriesIndex: 2,
          fillColor: cBand.withValues(alpha: 0.1),
        ),
      ],
    );
  }

  static IndicatorOutput _computeKeltner(
    IndicatorInstanceConfig config,
    List<Candle> candles,
    List<double> closes,
    int period,
    double mult, {
    Map<String, Object?>? incrementalCache,
  }) {
    final mid = ema(closes, period);
    final atrVals = atr(candles, period);
    final n = candles.length;
    final upper = List<double?>.filled(n, null, growable: true);
    final lower = List<double?>.filled(n, null, growable: true);
    for (var i = 0; i < n; i++) {
      if (mid[i] != null && atrVals[i] != null) {
        upper[i] = mid[i]! + mult * atrVals[i]!;
        lower[i] = mid[i]! - mult * atrVals[i]!;
      }
    }
    if (incrementalCache != null &&
        n > period + 1 &&
        mid[n - 2] != null &&
        atrVals[n - 2] != null &&
        mid[n - 1] != null &&
        atrVals[n - 1] != null) {
      incrementalCache[config.id] = _KeltnerTailState(
        period: period,
        length: n,
        prev2: (ema: mid[n - 2]!, atr: atrVals[n - 2]!),
        last: (ema: mid[n - 1]!, atr: atrVals[n - 1]!),
      );
    }
    final cBand = config.colorAt(0, const Color(0xFF22D3EE));
    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'KC ($period, ${mult.toStringAsFixed(1)})',
      placement: IndicatorPlacement.overlay,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'upper',
          label: 'Upper',
          values: upper,
          color: cBand,
        ),
        IndicatorPlotSeries(
          id: 'mid',
          label: 'EMA',
          values: mid,
          color: config.colorAt(1, const Color(0xFF94A3B8)),
        ),
        IndicatorPlotSeries(
          id: 'lower',
          label: 'Lower',
          values: lower,
          color: config.colorAt(2, cBand),
        ),
      ],
      bands: <IndicatorCloudBand>[
        IndicatorCloudBand(
          upperSeriesIndex: 0,
          lowerSeriesIndex: 2,
          fillColor: cBand.withValues(alpha: 0.08),
        ),
      ],
    );
  }

  static IndicatorOutput _computeDonchian(
    IndicatorInstanceConfig config,
    List<Candle> candles,
    int period,
  ) {
    final n = candles.length;
    final upper = List<double?>.filled(n, null);
    final lower = List<double?>.filled(n, null);
    final mid = List<double?>.filled(n, null);

    for (var i = period - 1; i < n; i++) {
      var hi = -double.infinity;
      var lo = double.infinity;
      for (var j = i - period + 1; j <= i; j++) {
        if (candles[j].high > hi) hi = candles[j].high;
        if (candles[j].low < lo) lo = candles[j].low;
      }
      upper[i] = hi;
      lower[i] = lo;
      mid[i] = (hi + lo) * 0.5;
    }

    final cBand = config.colorAt(0, const Color(0xFF14B8A6));
    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'DC ($period)',
      placement: IndicatorPlacement.overlay,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'upper',
          label: 'Upper',
          values: upper,
          color: cBand,
        ),
        IndicatorPlotSeries(
          id: 'mid',
          label: 'Basis',
          values: mid,
          color: config.colorAt(1, const Color(0xFF94A3B8)),
        ),
        IndicatorPlotSeries(
          id: 'lower',
          label: 'Lower',
          values: lower,
          color: config.colorAt(2, cBand),
        ),
      ],
      bands: <IndicatorCloudBand>[
        IndicatorCloudBand(
          upperSeriesIndex: 0,
          lowerSeriesIndex: 2,
          fillColor: cBand.withValues(alpha: 0.08),
        ),
      ],
    );
  }

  static IndicatorOutput _computeSupertrend(
    IndicatorInstanceConfig config,
    List<Candle> candles,
    int period,
    double mult, {
    Map<String, Object?>? incrementalCache,
  }) {
    final n = candles.length;
    final bullLine = List<double?>.filled(n, null, growable: true);
    final bearLine = List<double?>.filled(n, null, growable: true);
    final atrVals = atr(candles, period);

    var finalUpper = 0.0;
    var finalLower = 0.0;
    var inUptrend = true;
    var initialized = false;
    var prev2Atr = 0.0;
    var prev2Upper = 0.0;
    var prev2Lower = 0.0;
    var prev2Up = true;
    var prev2Init = false;

    for (var i = 0; i < n; i++) {
      if (i == n - 1 && n >= 2 && atrVals[n - 2] != null && initialized) {
        prev2Atr = atrVals[n - 2]!;
        prev2Upper = finalUpper;
        prev2Lower = finalLower;
        prev2Up = inUptrend;
        prev2Init = true;
      }
      final a = atrVals[i];
      if (a == null) continue;
      final c = candles[i];
      final basicUpper = c.hl2 + mult * a;
      final basicLower = c.hl2 - mult * a;

      if (!initialized) {
        finalUpper = basicUpper;
        finalLower = basicLower;
        inUptrend = c.close >= finalLower;
        initialized = true;
      } else {
        final prevClose = candles[i - 1].close;
        finalUpper = (basicUpper < finalUpper || prevClose > finalUpper)
            ? basicUpper
            : finalUpper;
        finalLower = (basicLower > finalLower || prevClose < finalLower)
            ? basicLower
            : finalLower;

        if (inUptrend && c.close < finalLower) {
          inUptrend = false;
        } else if (!inUptrend && c.close > finalUpper) {
          inUptrend = true;
        }
      }

      if (inUptrend) {
        bullLine[i] = finalLower;
      } else {
        bearLine[i] = finalUpper;
      }
    }

    if (incrementalCache != null &&
        n > period + 1 &&
        prev2Init &&
        atrVals[n - 1] != null) {
      incrementalCache[config.id] = _SupertrendTailState(
        period: period,
        length: n,
        prev2: (
          atr: prev2Atr,
          finalUpper: prev2Upper,
          finalLower: prev2Lower,
          inUptrend: prev2Up,
        ),
        last: (
          atr: atrVals[n - 1]!,
          finalUpper: finalUpper,
          finalLower: finalLower,
          inUptrend: inUptrend,
        ),
      );
    }

    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'Supertrend ($period, ${mult.toStringAsFixed(1)})',
      placement: IndicatorPlacement.overlay,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'up',
          label: 'Up',
          values: bullLine,
          color: config.colorAt(0, const Color(0xFF16A34A)),
          strokeWidth: 1.75,
        ),
        IndicatorPlotSeries(
          id: 'down',
          label: 'Down',
          values: bearLine,
          color: config.colorAt(1, const Color(0xFFEF4444)),
          strokeWidth: 1.75,
        ),
      ],
    );
  }

  static IndicatorOutput _computeParabolicSar(
    IndicatorInstanceConfig config,
    List<Candle> candles,
    double step,
    double maxStep, {
    Map<String, Object?>? incrementalCache,
  }) {
    final n = candles.length;
    final out = List<double?>.filled(n, null, growable: true);
    if (n < 2) return _emptyOutput(config, 'PSAR');

    var isBull = candles[1].close >= candles[0].close;
    var sar = isBull ? candles[0].low : candles[0].high;
    var ep = isBull ? candles[0].high : candles[0].low;
    var af = step;
    out[0] = sar;
    var prev2Sar = sar;
    var prev2Ep = ep;
    var prev2Af = af;
    var prev2Bull = isBull;

    for (var i = 1; i < n; i++) {
      if (i == n - 1) {
        prev2Sar = sar;
        prev2Ep = ep;
        prev2Af = af;
        prev2Bull = isBull;
      }
      final c = candles[i];
      final prev = candles[i - 1];
      sar = sar + af * (ep - sar);

      if (isBull) {
        sar = math.min(sar, prev.low);
        if (i >= 2) sar = math.min(sar, candles[i - 2].low);
        if (c.low < sar) {
          isBull = false;
          sar = ep;
          ep = c.low;
          af = step;
        } else if (c.high > ep) {
          ep = c.high;
          af = math.min(maxStep, af + step);
        }
      } else {
        sar = math.max(sar, prev.high);
        if (i >= 2) sar = math.max(sar, candles[i - 2].high);
        if (c.high > sar) {
          isBull = true;
          sar = ep;
          ep = c.high;
          af = step;
        } else if (c.low < ep) {
          ep = c.low;
          af = math.min(maxStep, af + step);
        }
      }
      out[i] = sar;
    }

    if (incrementalCache != null && n >= 4) {
      incrementalCache[config.id] = _PsarTailState(
        step: step,
        maxStep: maxStep,
        length: n,
        prev2: (sar: prev2Sar, ep: prev2Ep, af: prev2Af, isBull: prev2Bull),
        last: (sar: sar, ep: ep, af: af, isBull: isBull),
      );
    }

    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'PSAR (${step.toStringAsFixed(2)}, ${maxStep.toStringAsFixed(2)})',
      placement: IndicatorPlacement.overlay,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'psar',
          label: 'PSAR',
          values: out,
          color: config.colorAt(0, const Color(0xFFFACC15)),
          style: IndicatorPlotStyle.dots,
          strokeWidth: 2.5,
        ),
      ],
    );
  }

  static IndicatorOutput _computeIchimoku(
    IndicatorInstanceConfig config,
    List<Candle> candles,
  ) {
    final convP = math.max(1, config.intParam('conversion', 9));
    final baseP = math.max(1, config.intParam('base', 26));
    final spanBP = math.max(1, config.intParam('spanB', 52));
    final n = candles.length;

    List<double?> midpoint(int p) {
      final res = List<double?>.filled(n, null);
      for (var i = p - 1; i < n; i++) {
        var hi = -double.infinity;
        var lo = double.infinity;
        for (var j = i - p + 1; j <= i; j++) {
          if (candles[j].high > hi) hi = candles[j].high;
          if (candles[j].low < lo) lo = candles[j].low;
        }
        res[i] = (hi + lo) * 0.5;
      }
      return res;
    }

    final tenkan = midpoint(convP);
    final kijun = midpoint(baseP);
    final spanA = List<double?>.generate(n, (i) {
      if (tenkan[i] == null || kijun[i] == null) return null;
      return (tenkan[i]! + kijun[i]!) * 0.5;
    });
    final spanB = midpoint(spanBP);

    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'Ichimoku ($convP, $baseP, $spanBP)',
      placement: IndicatorPlacement.overlay,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'tenkan',
          label: 'Tenkan',
          values: tenkan,
          color: config.colorAt(0, const Color(0xFF38BDF8)),
        ),
        IndicatorPlotSeries(
          id: 'kijun',
          label: 'Kijun',
          values: kijun,
          color: config.colorAt(1, const Color(0xFFEF4444)),
        ),
        IndicatorPlotSeries(
          id: 'spanA',
          label: 'Span A',
          values: spanA,
          color: config.colorAt(2, const Color(0xFF16A34A)),
          strokeWidth: 1.0,
        ),
        IndicatorPlotSeries(
          id: 'spanB',
          label: 'Span B',
          values: spanB,
          color: config.colorAt(3, const Color(0xFFEF4444)),
          strokeWidth: 1.0,
        ),
      ],
      bands: <IndicatorCloudBand>[
        IndicatorCloudBand(
          upperSeriesIndex: 2,
          lowerSeriesIndex: 3,
          fillColor: config
              .colorAt(2, const Color(0xFF16A34A))
              .withValues(alpha: 0.14),
          bearishFillColor: config
              .colorAt(3, const Color(0xFFEF4444))
              .withValues(alpha: 0.14),
        ),
      ],
    );
  }

  static IndicatorOutput _computePivots(
    IndicatorInstanceConfig config,
    List<Candle> candles,
  ) {
    if (candles.isEmpty) return _emptyOutput(config, 'Pivots');

    // Classical pivots from the previous day that has bars, or from the first
    // bar if there is only one day.
    int dayOf(Candle c) {
      final d = c.dateTime;
      return d.year * 10000 + d.month * 100 + d.day;
    }

    final today = dayOf(candles.last);
    var i = candles.length - 1;
    while (i > 0 && dayOf(candles[i]) == today) {
      i--;
    }
    final prevClose = candles[i].close;
    var prevHigh = candles[i].high;
    var prevLow = candles[i].low;
    final previousDay = dayOf(candles[i]);
    if (previousDay != today) {
      for (i--; i >= 0 && dayOf(candles[i]) == previousDay; i--) {
        prevHigh = math.max(prevHigh, candles[i].high);
        prevLow = math.min(prevLow, candles[i].low);
      }
    }

    final pp = (prevHigh + prevLow + prevClose) / 3.0;
    final r1 = 2.0 * pp - prevLow;
    final s1 = 2.0 * pp - prevHigh;
    final r2 = pp + (prevHigh - prevLow);
    final s2 = pp - (prevHigh - prevLow);

    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'Pivot Points',
      placement: IndicatorPlacement.overlay,
      series: const <IndicatorPlotSeries>[],
      levels: <IndicatorHorizontalLevel>[
        IndicatorHorizontalLevel(
          value: r2,
          color: config
              .colorAt(1, const Color(0xFF16A34A))
              .withValues(alpha: 0.7),
          label: 'R2',
        ),
        IndicatorHorizontalLevel(
          value: r1,
          color: config.colorAt(1, const Color(0xFF16A34A)),
          label: 'R1',
        ),
        IndicatorHorizontalLevel(
          value: pp,
          color: config.colorAt(0, const Color(0xFFF59E0B)),
          label: 'PP',
          dashed: false,
        ),
        IndicatorHorizontalLevel(
          value: s1,
          color: config.colorAt(2, const Color(0xFFEF4444)),
          label: 'S1',
        ),
        IndicatorHorizontalLevel(
          value: s2,
          color: config
              .colorAt(2, const Color(0xFFEF4444))
              .withValues(alpha: 0.7),
          label: 'S2',
        ),
      ],
    );
  }

  static IndicatorOutput _computeAutoFib(
    IndicatorInstanceConfig config,
    List<Candle> candles,
    int lookback,
  ) {
    if (candles.isEmpty) return _emptyOutput(config, 'Auto Fib');
    final start = math.max(0, candles.length - lookback);
    var hi = -double.infinity;
    var lo = double.infinity;
    var hiIdx = start;
    var loIdx = start;
    for (var i = start; i < candles.length; i++) {
      if (candles[i].high > hi) {
        hi = candles[i].high;
        hiIdx = i;
      }
      if (candles[i].low < lo) {
        lo = candles[i].low;
        loIdx = i;
      }
    }
    final isUptrend = loIdx <= hiIdx;
    final fibs = FibonacciMath.computeRetracement(
      startPrice: isUptrend ? lo : hi,
      endPrice: isUptrend ? hi : lo,
      ratios: const <double>[0.0, 0.382, 0.5, 0.618, 1.0],
    );
    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'Auto Fib ($lookback)',
      placement: IndicatorPlacement.overlay,
      series: const <IndicatorPlotSeries>[],
      levels: fibs
          .map(
            (f) => IndicatorHorizontalLevel(
              value: f.price,
              color: f.color,
              label: f.ratio.toStringAsFixed(3),
            ),
          )
          .toList(growable: false),
    );
  }

  static IndicatorOutput _computeVolume(
    IndicatorInstanceConfig config,
    List<Candle> candles,
    int maPeriod,
  ) {
    final signedVol = candles
        .map((c) => c.isBullish ? c.volume : -c.volume)
        .toList(growable: false);
    final rawVol = candles.map((c) => c.volume).toList(growable: false);
    final volMa = sma(rawVol, maPeriod);

    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'Volume ($maPeriod)',
      placement: IndicatorPlacement.subchart,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'volume',
          label: 'Vol',
          values: signedVol.map<double?>((v) => v.abs()).toList(growable: true),
          color: config.colorAt(0, const Color(0xFF16A34A)),
          negativeColor: config.colorAt(1, const Color(0xFFEF4444)),
          style: IndicatorPlotStyle.histogram,
        ),
        IndicatorPlotSeries(
          id: 'volMa',
          label: 'MA',
          values: volMa,
          color: config.colorAt(2, const Color(0xFFF59E0B)),
        ),
      ],
      yMinHint: 0.0,
    );
  }

  static IndicatorOutput _computeMacd(
    IndicatorInstanceConfig config,
    List<double> closes,
    int fast,
    int slow,
    int signal, {
    Map<String, Object?>? incrementalCache,
  }) {
    final n = closes.length;
    final fastEma = ema(closes, fast);
    final slowEma = ema(closes, slow);
    final macdLine = List<double?>.generate(n, (i) {
      if (fastEma[i] == null || slowEma[i] == null) return null;
      return fastEma[i]! - slowEma[i]!;
    });
    final signalLine = _emaNullable(macdLine, signal);
    final hist = List<double?>.generate(n, (i) {
      if (macdLine[i] == null || signalLine[i] == null) return null;
      return macdLine[i]! - signalLine[i]!;
    });
    if (incrementalCache != null &&
        n > slow + signal + 1 &&
        fastEma[n - 2] != null &&
        slowEma[n - 2] != null &&
        signalLine[n - 2] != null &&
        fastEma[n - 1] != null &&
        slowEma[n - 1] != null &&
        signalLine[n - 1] != null) {
      incrementalCache[config.id] = _MacdTailState(
        fast: fast,
        slow: slow,
        signal: signal,
        length: n,
        prev2: (
          fast: fastEma[n - 2]!,
          slow: slowEma[n - 2]!,
          signal: signalLine[n - 2]!,
        ),
        last: (
          fast: fastEma[n - 1]!,
          slow: slowEma[n - 1]!,
          signal: signalLine[n - 1]!,
        ),
      );
    }

    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'MACD ($fast, $slow, $signal)',
      placement: IndicatorPlacement.subchart,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'hist',
          label: 'Hist',
          values: hist,
          color: config.colorAt(2, const Color(0xFF16A34A)),
          negativeColor: config.colorAt(3, const Color(0xFFEF4444)),
          style: IndicatorPlotStyle.histogram,
        ),
        IndicatorPlotSeries(
          id: 'macd',
          label: 'MACD',
          values: macdLine,
          color: config.colorAt(0, const Color(0xFF38BDF8)),
        ),
        IndicatorPlotSeries(
          id: 'signal',
          label: 'Signal',
          values: signalLine,
          color: config.colorAt(1, const Color(0xFFF59E0B)),
        ),
      ],
      levels: const <IndicatorHorizontalLevel>[
        IndicatorHorizontalLevel(value: 0.0, color: Color(0x6694A3B8)),
      ],
    );
  }

  static IndicatorOutput _computeStochastic(
    IndicatorInstanceConfig config,
    List<Candle> candles,
    int kPeriod,
    int dPeriod,
  ) {
    final n = candles.length;
    final kLine = List<double?>.filled(n, null);
    for (var i = kPeriod - 1; i < n; i++) {
      var hi = -double.infinity;
      var lo = double.infinity;
      for (var j = i - kPeriod + 1; j <= i; j++) {
        if (candles[j].high > hi) hi = candles[j].high;
        if (candles[j].low < lo) lo = candles[j].low;
      }
      final denom = hi - lo;
      kLine[i] = denom <= 1e-12
          ? 50.0
          : ((candles[i].close - lo) / denom) * 100.0;
    }
    final dLine = _smaNullable(kLine, dPeriod);

    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'Stoch ($kPeriod, $dPeriod)',
      placement: IndicatorPlacement.subchart,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'k',
          label: '%K',
          values: kLine,
          color: config.colorAt(0, const Color(0xFF38BDF8)),
        ),
        IndicatorPlotSeries(
          id: 'd',
          label: '%D',
          values: dLine,
          color: config.colorAt(1, const Color(0xFFF59E0B)),
        ),
      ],
      levels: const <IndicatorHorizontalLevel>[
        IndicatorHorizontalLevel(value: 80.0, color: Color(0x88EF4444)),
        IndicatorHorizontalLevel(value: 20.0, color: Color(0x8816A34A)),
      ],
      yMinHint: 0.0,
      yMaxHint: 100.0,
    );
  }

  static IndicatorOutput _computeAdx(
    IndicatorInstanceConfig config,
    List<Candle> candles,
    int period, {
    Map<String, Object?>? incrementalCache,
  }) {
    final n = candles.length;
    final plusDi = List<double?>.filled(n, null, growable: true);
    final minusDi = List<double?>.filled(n, null, growable: true);
    final adxOut = List<double?>.filled(n, null, growable: true);
    if (n <= period * 2) {
      return IndicatorOutput(
        instanceId: config.id,
        type: config.type,
        title: 'ADX ($period)',
        placement: IndicatorPlacement.subchart,
        series: <IndicatorPlotSeries>[
          IndicatorPlotSeries(
            id: 'adx',
            label: 'ADX',
            values: adxOut,
            color: config.colorAt(0, const Color(0xFFF8FAFC)),
          ),
        ],
      );
    }

    final tr = List<double>.filled(n, 0.0);
    final pDm = List<double>.filled(n, 0.0);
    final mDm = List<double>.filled(n, 0.0);
    for (var i = 1; i < n; i++) {
      final cur = candles[i];
      final prev = candles[i - 1];
      tr[i] = math.max(
        cur.high - cur.low,
        math.max((cur.high - prev.close).abs(), (cur.low - prev.close).abs()),
      );
      final up = cur.high - prev.high;
      final down = prev.low - cur.low;
      pDm[i] = (up > down && up > 0) ? up : 0.0;
      mDm[i] = (down > up && down > 0) ? down : 0.0;
    }

    var sTr = 0.0;
    var sP = 0.0;
    var sM = 0.0;
    for (var i = 1; i <= period; i++) {
      sTr += tr[i];
      sP += pDm[i];
      sM += mDm[i];
    }

    var prev2STr = 0.0;
    var prev2SP = 0.0;
    var prev2SM = 0.0;
    final dx = List<double?>.filled(n, null);
    for (var i = period; i < n; i++) {
      if (i == n - 1) {
        prev2STr = sTr;
        prev2SP = sP;
        prev2SM = sM;
      }
      if (i > period) {
        sTr = sTr - (sTr / period) + tr[i];
        sP = sP - (sP / period) + pDm[i];
        sM = sM - (sM / period) + mDm[i];
      }
      final pdi = sTr > 1e-12 ? (100.0 * sP / sTr) : 0.0;
      final mdi = sTr > 1e-12 ? (100.0 * sM / sTr) : 0.0;
      plusDi[i] = pdi;
      minusDi[i] = mdi;
      final sum = pdi + mdi;
      dx[i] = sum > 1e-12 ? (100.0 * (pdi - mdi).abs() / sum) : 0.0;
    }

    var dxSum = 0.0;
    for (var i = period; i < period * 2; i++) {
      dxSum += dx[i] ?? 0.0;
    }
    var prevAdx = dxSum / period;
    adxOut[period * 2 - 1] = prevAdx;
    var prev2AdxVal = prevAdx;
    for (var i = period * 2; i < n; i++) {
      prev2AdxVal = prevAdx;
      prevAdx = ((prevAdx * (period - 1)) + (dx[i] ?? 0.0)) / period;
      adxOut[i] = prevAdx;
    }
    if (incrementalCache != null && n > period * 2 + 1) {
      incrementalCache[config.id] = _AdxTailState(
        period: period,
        length: n,
        prev2: (sTr: prev2STr, sP: prev2SP, sM: prev2SM, adx: prev2AdxVal),
        last: (sTr: sTr, sP: sP, sM: sM, adx: prevAdx),
      );
    }

    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: 'ADX ($period)',
      placement: IndicatorPlacement.subchart,
      series: <IndicatorPlotSeries>[
        IndicatorPlotSeries(
          id: 'adx',
          label: 'ADX',
          values: adxOut,
          color: config.colorAt(0, const Color(0xFFF8FAFC)),
        ),
        IndicatorPlotSeries(
          id: 'pdi',
          label: '+DI',
          values: plusDi,
          color: config.colorAt(1, const Color(0xFF16A34A)),
        ),
        IndicatorPlotSeries(
          id: 'mdi',
          label: '-DI',
          values: minusDi,
          color: config.colorAt(2, const Color(0xFFEF4444)),
        ),
      ],
      levels: const <IndicatorHorizontalLevel>[
        IndicatorHorizontalLevel(value: 25.0, color: Color(0x6694A3B8)),
      ],
      yMinHint: 0.0,
    );
  }

  static List<double?> _cci(List<Candle> candles, int period) {
    final n = candles.length;
    final out = List<double?>.filled(n, null);
    if (n < period || period <= 0) return out;
    final tp = candles.map((c) => c.hlc3).toList(growable: false);
    final tpSma = sma(tp, period);
    for (var i = period - 1; i < n; i++) {
      final mean = tpSma[i]!;
      var devSum = 0.0;
      for (var j = i - period + 1; j <= i; j++) {
        devSum += (tp[j] - mean).abs();
      }
      final meanDev = devSum / period;
      out[i] = meanDev <= 1e-12 ? 0.0 : (tp[i] - mean) / (0.015 * meanDev);
    }
    return out;
  }

  static List<double?> _mfi(List<Candle> candles, int period) {
    final n = candles.length;
    final out = List<double?>.filled(n, null);
    if (n <= period || period <= 0) return out;

    final pos = List<double>.filled(n, 0.0);
    final neg = List<double>.filled(n, 0.0);
    for (var i = 1; i < n; i++) {
      final tp = candles[i].hlc3;
      final prevTp = candles[i - 1].hlc3;
      final mf = tp * (candles[i].volume > 0 ? candles[i].volume : 1.0);
      if (tp > prevTp) {
        pos[i] = mf;
      } else if (tp < prevTp) {
        neg[i] = mf;
      }
    }

    for (var i = period; i < n; i++) {
      var pSum = 0.0;
      var nSum = 0.0;
      for (var j = i - period + 1; j <= i; j++) {
        pSum += pos[j];
        nSum += neg[j];
      }
      out[i] = nSum <= 1e-12 ? 100.0 : 100.0 - (100.0 / (1.0 + pSum / nSum));
    }
    return out;
  }

  static List<double?> _obv(List<Candle> candles) {
    final n = candles.length;
    final out = List<double?>.filled(n, null);
    if (n == 0) return out;
    var obv = 0.0;
    out[0] = obv;
    for (var i = 1; i < n; i++) {
      if (candles[i].close > candles[i - 1].close) {
        obv += candles[i].volume;
      } else if (candles[i].close < candles[i - 1].close) {
        obv -= candles[i].volume;
      }
      out[i] = obv;
    }
    return out;
  }

  static List<double?> _cvd(List<Candle> candles) {
    final n = candles.length;
    final out = List<double?>.filled(n, null);
    var cum = 0.0;
    for (var i = 0; i < n; i++) {
      final c = candles[i];
      final span = c.high - c.low;
      final ratio = span > 1e-12
          ? ((c.close - c.open) / span).clamp(-1.0, 1.0)
          : 0.0;
      cum += c.volume * ratio;
      out[i] = cum;
    }
    return out;
  }

  static List<double?> _emaNullable(List<double?> values, int period) {
    final firstValid = values.indexWhere((v) => v != null);
    if (firstValid < 0) return List<double?>.filled(values.length, null);
    final slice = values.sublist(firstValid).cast<double>();
    final computed = ema(slice, period);
    final out = List<double?>.filled(values.length, null);
    for (var i = 0; i < computed.length; i++) {
      out[firstValid + i] = computed[i];
    }
    return out;
  }

  static List<double?> _smaNullable(List<double?> values, int period) {
    final firstValid = values.indexWhere((v) => v != null);
    if (firstValid < 0) return List<double?>.filled(values.length, null);
    final slice = values.sublist(firstValid).cast<double>();
    final computed = sma(slice, period);
    final out = List<double?>.filled(values.length, null);
    for (var i = 0; i < computed.length; i++) {
      out[firstValid + i] = computed[i];
    }
    return out;
  }

  static List<double?> _wmaNullable(List<double?> values, int period) {
    final firstValid = values.indexWhere((v) => v != null);
    if (firstValid < 0) return List<double?>.filled(values.length, null);
    final slice = values.sublist(firstValid).cast<double>();
    final computed = wma(slice, period);
    final out = List<double?>.filled(values.length, null);
    for (var i = 0; i < computed.length; i++) {
      out[firstValid + i] = computed[i];
    }
    return out;
  }

  static IndicatorOutput _emptyOutput(
    IndicatorInstanceConfig config,
    String title,
  ) {
    return IndicatorOutput(
      instanceId: config.id,
      type: config.type,
      title: title,
      placement: config.type.defaultPlacement,
      series: const <IndicatorPlotSeries>[],
    );
  }
}

class _DemaTailState {
  const _DemaTailState({
    required this.period,
    required this.length,
    required this.prev2,
    required this.last,
  });
  final int period;
  final int length;
  final ({double e1, double e2}) prev2;
  final ({double e1, double e2}) last;
}

class _TemaTailState {
  const _TemaTailState({
    required this.period,
    required this.length,
    required this.prev2,
    required this.last,
  });
  final int period;
  final int length;
  final ({double e1, double e2, double e3}) prev2;
  final ({double e1, double e2, double e3}) last;
}

class _RsiTailState {
  const _RsiTailState({
    required this.period,
    required this.length,
    required this.prev2,
    required this.last,
  });
  final int period;
  final int length;
  final ({double avgGain, double avgLoss}) prev2;
  final ({double avgGain, double avgLoss}) last;
}

typedef _TrixTail = ({double e1, double e2, double e3, double signal});

class _TrixTailState {
  const _TrixTailState({
    required this.params,
    required this.length,
    required this.prev2,
    required this.last,
  });
  final ({int period, int signal}) params;
  final int length;
  final _TrixTail prev2;
  final _TrixTail last;
}

typedef _StochRsiParams = ({
  int period,
  int stochPeriod,
  int smoothK,
  int smoothD,
});

class _StochRsiTailState {
  const _StochRsiTailState({
    required this.params,
    required this.rsi,
    required this.prev2,
    required this.last,
  });
  final _StochRsiParams params;

  /// RSI of every bar, updated in place.
  final List<double?> rsi;
  final ({double avgGain, double avgLoss}) prev2;
  final ({double avgGain, double avgLoss}) last;
}

class _MacdTailState {
  const _MacdTailState({
    required this.fast,
    required this.slow,
    required this.signal,
    required this.length,
    required this.prev2,
    required this.last,
  });
  final int fast;
  final int slow;
  final int signal;
  final int length;
  final ({double fast, double slow, double signal}) prev2;
  final ({double fast, double slow, double signal}) last;
}

class _KeltnerTailState {
  const _KeltnerTailState({
    required this.period,
    required this.length,
    required this.prev2,
    required this.last,
  });
  final int period;
  final int length;
  final ({double ema, double atr}) prev2;
  final ({double ema, double atr}) last;
}

class _SupertrendTailState {
  const _SupertrendTailState({
    required this.period,
    required this.length,
    required this.prev2,
    required this.last,
  });
  final int period;
  final int length;
  final ({double atr, double finalUpper, double finalLower, bool inUptrend})
  prev2;
  final ({double atr, double finalUpper, double finalLower, bool inUptrend})
  last;
}

class _PsarTailState {
  const _PsarTailState({
    required this.step,
    required this.maxStep,
    required this.length,
    required this.prev2,
    required this.last,
  });
  final double step;
  final double maxStep;
  final int length;
  final ({double sar, double ep, double af, bool isBull}) prev2;
  final ({double sar, double ep, double af, bool isBull}) last;
}

class _AdxTailState {
  const _AdxTailState({
    required this.period,
    required this.length,
    required this.prev2,
    required this.last,
  });
  final int period;
  final int length;
  final ({double sTr, double sP, double sM, double adx}) prev2;
  final ({double sTr, double sP, double sM, double adx}) last;
}
