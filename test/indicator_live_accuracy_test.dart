import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Candle _bar(int i, {double? close}) {
  final open = 100 + 10 * math.sin(i / 9);
  final c = close ?? open + (i.isEven ? 1 : -1);
  return Candle(
    timestampMs: 1700000100000 + i * Timeframe.m5.durationMs,
    open: open,
    high: math.max(open, c) + 1,
    low: math.min(open, c) - 1,
    close: c,
    volume: 1000.0 + i % 50,
  );
}

List<Candle> _bars(int count) => List<Candle>.generate(count, _bar);

/// Fails if any live output differs from recomputing it from scratch.
void _expectExact(IndicatorController live, String reason) {
  for (final config in live.configs) {
    final expected = IndicatorCalculator.compute(
      config: config,
      candles: List<Candle>.of(live.chartController.displayCandles),
    );
    final actual = live.outputFor(config.id)!;
    expect(actual.series.length, expected.series.length, reason: reason);
    for (var s = 0; s < expected.series.length; s++) {
      final want = expected.series[s].values;
      final got = actual.series[s].values;
      final label = '$reason: ${config.type.name}/${expected.series[s].id}';
      expect(got.length, want.length, reason: label);
      for (var i = 0; i < want.length; i++) {
        if (want[i] == null || got[i] == null) {
          expect(got[i], want[i], reason: '$label at bar $i');
        } else if ((got[i]! - want[i]!).abs() > 1e-6) {
          fail('$label at bar $i: got ${got[i]}, want ${want[i]}');
        }
      }
    }
  }
}

void main() {
  late CandleChartController chart;
  late IndicatorController indicators;

  void create({int count = 300, CandleChartType? type}) {
    chart = CandleChartController(
      initialCandles: _bars(count),
      chartType: type ?? CandleChartType.candle,
      config: const CandleChartConfig(renkoBrickSize: 1),
    );
    indicators = IndicatorController(chartController: chart);
    for (final t in IndicatorType.values) {
      indicators.addIndicator(t);
    }
    addTearDown(chart.dispose);
    addTearDown(indicators.dispose);
  }

  Future<void> flush(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  group('all indicators match a full recalculation', () {
    testWidgets('when a bar closes and the next opens in one frame', (
      WidgetTester tester,
    ) async {
      create();
      chart
        ..enqueueLiveCandle(_bar(299, close: 130))
        ..enqueueLiveCandle(_bar(300));
      await flush(tester);
      _expectExact(indicators, 'rollover');
      for (var i = 301; i < 320; i++) {
        chart.enqueueLiveCandle(_bar(i));
        await flush(tester);
      }
      _expectExact(indicators, 'later bars');
      expect(indicators.fullRecomputeCount, 1, reason: 'stays incremental');
    });

    testWidgets('when several or many bars arrive in one frame', (
      WidgetTester tester,
    ) async {
      create();
      chart.appendLiveCandlesBatch(<Candle>[
        _bar(299, close: 80),
        for (var i = 300; i < 304; i++) _bar(i, close: 90.0 + i % 7),
      ]);
      await flush(tester);
      _expectExact(indicators, '4 bars');
      expect(indicators.fullRecomputeCount, 1);
      chart.appendLiveCandlesBatch(<Candle>[
        for (var i = 304; i < 400; i++) _bar(i),
      ]);
      await flush(tester);
      _expectExact(indicators, '96 bars');
    });

    test('after an older bar is corrected or inserted late', () {
      create();
      chart.appendOrUpdateLiveCandle(_bar(280, close: 140));
      _expectExact(indicators, 'corrected');
      chart
        ..appendOrUpdateLiveCandle(_bar(302))
        ..appendOrUpdateLiveCandle(_bar(301));
      _expectExact(indicators, 'inserted');
    });

    testWidgets('when a correction and a new bar share a frame', (
      WidgetTester tester,
    ) async {
      create();
      chart
        ..enqueueLiveCandle(_bar(250, close: 70))
        ..enqueueLiveCandle(_bar(300));
      await flush(tester);
      _expectExact(indicators, 'mixed');
    });

    for (final type in <CandleChartType>[
      CandleChartType.candle,
      CandleChartType.heikinAshi,
      CandleChartType.renko,
    ]) {
      testWidgets('through random live traffic on ${type.name}', (
        WidgetTester tester,
      ) async {
        for (var seed = 0; seed < 4; seed++) {
          // Starts short to cover indicator warm-up as well.
          create(count: 20, type: type);
          final random = math.Random(seed);
          var last = 19;
          for (var frame = 0; frame < 120; frame++) {
            for (var t = random.nextInt(5); t >= 0; t--) {
              final roll = random.nextInt(10);
              final target = roll < 5
                  ? last
                  : roll < 9
                  ? ++last
                  : random.nextInt(last);
              chart.enqueueLiveCandle(
                _bar(target, close: 85 + random.nextDouble() * 30),
              );
            }
            await flush(tester);
            _expectExact(indicators, '${type.name} seed $seed frame $frame');
          }
        }
      });
    }
  });

  test('re-sent identical old bars and quiet renko ticks do no work', () {
    create();
    var notifications = 0;
    chart
      ..addListener(() => notifications++)
      ..appendOrUpdateLiveCandle(_bar(280));
    expect(notifications, 0);
    expect(indicators.fullRecomputeCount, 1);

    create(type: CandleChartType.renko);
    final close = _bar(299).close;
    chart.appendOrUpdateLiveCandle(_bar(299, close: close + 0.0001));
    expect(indicators.fullRecomputeCount, 1);
  });

  test('scripts rerun when an older bar is corrected', () {
    create();
    final script = ScriptController(
      chartController: chart,
      initialSource: "indicator('E')\nplot(ema(close, 5), title='E')",
    );
    addTearDown(script.dispose);
    expect(script.lastError, isNull);
    double? at280() => script.lastResult!.output.series.single.values[280];
    final before = at280()!;
    chart.appendOrUpdateLiveCandle(_bar(280, close: 140));
    expect(at280(), greaterThan(before + 5));
  });

  testWidgets('a corrected older candle is redrawn', (
    WidgetTester tester,
  ) async {
    create();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FintechCandleChart(controller: chart),
      ),
    );
    await tester.pump();
    final render = tester.allRenderObjects
        .whereType<RenderCandleChart>()
        .single;
    final builds = render.historyPictureBuildCount;
    // Inside the existing price range, so only the bar itself changes.
    final old = _bar(290);
    chart.appendOrUpdateLiveCandle(
      old.copyWith(close: (old.high + old.low) / 2),
    );
    await tester.pump();
    expect(render.historyPictureBuildCount, builds + 1);

    chart.appendOrUpdateLiveCandle(_bar(299, close: _bar(299).close + 0.1));
    await tester.pump();
    expect(render.historyPictureBuildCount, builds + 1, reason: 'tick reuses');
  });
}
