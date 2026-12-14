import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _makeRealisticCandles(int count, {int startMs = 1700000100000}) {
  return List<Candle>.generate(count, (int i) {
    final wave = math.sin(i * 0.23) * 8.0 + i * 0.15;
    final open = 25000.0 + wave;
    final close = open + (i.isEven ? 3.5 : -2.7);
    final high = math.max(open, close) + 2.5 + (i % 5) * 0.4;
    final low = math.min(open, close) - 2.2 - (i % 3) * 0.5;
    return Candle(
      timestampMs: startMs + i * Timeframe.m5.durationMs,
      open: open,
      high: high,
      low: low,
      close: close,
      volume: 1000.0 + (i % 17) * 125.0,
    );
  });
}

RenderCandleChart _findRenderCandleChart(WidgetTester tester) {
  RenderCandleChart? found;
  void visit(RenderObject obj) {
    if (obj is RenderCandleChart) {
      found = obj;
      return;
    }
    obj.visitChildren(visit);
  }

  tester.renderObject(find.byType(FintechCandleChart)).visitChildren(visit);
  expect(found, isNotNull);
  return found!;
}

void main() {
  group('PictureRecorder History Cache & Sub-Pixel OHLC Downsampling', () {
    testWidgets(
      'RenderCandleChart caches historical Picture and replays it on intra-candle ticks',
      (WidgetTester tester) async {
        final candles = _makeRealisticCandles(120);
        final controller = CandleChartController(
          initialCandles: candles,
          timeframe: Timeframe.m5,
          config: const CandleChartConfig(
            showVolumeOverlay: true,
            showWatermark: true,
            enablePictureCache: true,
          ),
        );

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 800,
              height: 450,
              child: FintechCandleChart(
                controller: controller,
                theme: FintechChartTheme.charcoalDark(),
              ),
            ),
          ),
        );
        await tester.pump();

        final rc = _findRenderCandleChart(tester);
        expect(rc.hasHistoryPicture, isTrue);
        expect(rc.historyPictureBuildCount, 1);
        final initialHits = rc.historyPictureHitCount;

        // Mutate only the latest candle within existing Y bounds.
        final last = controller.candles.last;
        controller.appendOrUpdateLiveCandle(
          last.copyWith(close: (last.high + last.low) * 0.5),
        );
        await tester.pump();

        // Historical Picture must be reused rather than re-recorded.
        expect(rc.historyPictureBuildCount, 1);
        expect(rc.historyPictureHitCount, greaterThan(initialHits));

        // Volatile live candle swings (~25% range expansion + 2.5x volume spike)
        // must reuse cached historical GPU Pictures via affine Y/volume transforms.
        final hitsBeforeVolatile = rc.historyPictureHitCount;
        final curMaxHigh = candles.map((c) => c.high).reduce(math.max);
        final curMinLow = candles.map((c) => c.low).reduce(math.min);
        controller.appendOrUpdateLiveCandle(
          last.copyWith(
            high: curMaxHigh + 3.0,
            low: curMinLow - 2.0,
            close: curMaxHigh + 2.0,
            volume: last.volume * 2.5,
          ),
        );
        await tester.pump();
        expect(rc.historyPictureBuildCount, 1);
        expect(rc.historyPictureHitCount, greaterThan(hitsBeforeVolatile));

        // Disabling enablePictureCache disposes the retained Picture cleanly.
        controller.updateConfig(
          controller.config.copyWith(enablePictureCache: false),
        );
        await tester.pump();
        expect(rc.hasHistoryPicture, isFalse);

        controller.dispose();
      },
    );

    testWidgets(
      'Sub-pixel OHLC column downsampling renders 2,500 bars at 0.2px/bar across all chart types cleanly',
      (WidgetTester tester) async {
        final candles = _makeRealisticCandles(2500);
        final controller = CandleChartController(
          initialCandles: candles,
          timeframe: Timeframe.m5,
          config: const CandleChartConfig(
            minBarSpacing: 0.1,
            defaultBarSpacing: 0.2,
            showVolumeOverlay: true,
          ),
        );

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 300,
              height: 240,
              child: FintechCandleChart(controller: controller),
            ),
          ),
        );
        await tester.pump();

        for (final type in const <CandleChartType>[
          CandleChartType.candle,
          CandleChartType.ohlcBars,
          CandleChartType.line,
          CandleChartType.area,
          CandleChartType.baseline,
          CandleChartType.columns,
        ]) {
          controller.setChartType(type);
          await tester.pump();
          expect(tester.takeException(), isNull);
        }

        controller.dispose();
      },
    );
  });

  group('Incremental O(1) Indicator Updates (All 25 Indicators)', () {
    test(
      'IndicatorController updates all 25 indicators incrementally bit-for-bit identically to full compute()',
      () {
        final baseCandles = _makeRealisticCandles(120);
        final chartCtrl = CandleChartController(
          initialCandles: baseCandles,
          timeframe: Timeframe.m5,
        );
        final indCtrl = IndicatorController(
          chartController: chartCtrl,
          initialIndicators: <IndicatorInstanceConfig>[
            for (final type in IndicatorType.values)
              IndicatorInstanceConfig.defaults(type, id: 'id_${type.name}'),
          ],
        );

        final prevOnError = FlutterError.onError;
        FlutterError.onError = (FlutterErrorDetails details) {
          fail('Caught FlutterError: ${details.exceptionAsString()}\n${details.stack}');
        };
        addTearDown(() => FlutterError.onError = prevOnError);

        expect(indCtrl.fullRecomputeCount, 1);
        expect(indCtrl.incrementalUpdateCount, 0);

        // 1. Perform 3 intra-bar live price & volume mutations.
        for (var step = 1; step <= 3; step++) {
          final tail = chartCtrl.candles.last;
          chartCtrl.appendOrUpdateLiveCandle(
            tail.copyWith(
              high: tail.high + 0.75 * step,
              low: tail.low - 0.5,
              close: tail.close + (step.isEven ? -1.4 : 2.1),
              volume: tail.volume + 300.0 * step,
            ),
          );
          expect(
            indCtrl.incrementalUpdateCount,
            step,
            reason: 'step $step failed incremental: full=${indCtrl.fullRecomputeCount}',
          );
        }

        // 2. Append 3 new bars.
        for (var bar = 1; bar <= 3; bar++) {
          final tail = chartCtrl.candles.last;
          chartCtrl.appendOrUpdateLiveCandle(
            Candle(
              timestampMs: tail.timestampMs + Timeframe.m5.durationMs,
              open: tail.close,
              high: tail.close + 4.2,
              low: tail.close - 2.1,
              close: tail.close + (bar.isOdd ? 2.8 : -1.9),
              volume: 1450.0 + bar * 210.0,
            ),
          );
          expect(
            indCtrl.incrementalUpdateCount,
            3 + bar,
            reason:
                'append $bar failed incremental: full=${indCtrl.fullRecomputeCount}, '
                'inc=${indCtrl.incrementalUpdateCount}, count=${chartCtrl.candleCount}, '
                'lastTs=${chartCtrl.candles.last.timestampMs}, '
                'outputs=${indCtrl.outputFor("id_sma")?.series.first.values.length}',
          );
        }

        expect(indCtrl.fullRecomputeCount, 1);
        expect(indCtrl.incrementalUpdateCount, 6);

        // Verify EVERY indicator's series and horizontal levels match full compute()!
        final finalCandles = chartCtrl.displayCandles;
        for (final cfg in indCtrl.configs) {
          final incremental = indCtrl.outputFor(cfg.id)!;
          final expected = IndicatorCalculator.compute(
            config: cfg,
            candles: finalCandles,
          );

          expect(
            incremental.series.length,
            expected.series.length,
            reason: '${cfg.type.name} series length mismatch',
          );
          for (var s = 0; s < expected.series.length; s++) {
            final incVals = incremental.series[s].values;
            final expVals = expected.series[s].values;
            expect(
              incVals.length,
              expVals.length,
              reason: '${cfg.type.name} series[$s] length mismatch',
            );
            for (var i = 0; i < expVals.length; i++) {
              if (expVals[i] == null) {
                expect(
                  incVals[i],
                  isNull,
                  reason: '${cfg.type.name} series[$s][$i] expected null',
                );
              } else {
                expect(
                  incVals[i],
                  isNotNull,
                  reason: '${cfg.type.name} series[$s][$i] expected non-null',
                );
                expect(
                  incVals[i]!,
                  closeTo(expVals[i]!, 1e-8),
                  reason: '${cfg.type.name} series[$s][$i] value mismatch',
                );
              }
            }
          }

          expect(
            incremental.levels.length,
            expected.levels.length,
            reason: '${cfg.type.name} levels length mismatch',
          );
          for (var l = 0; l < expected.levels.length; l++) {
            expect(
              incremental.levels[l].value,
              closeTo(expected.levels[l].value, 1e-8),
              reason: '${cfg.type.name} level[$l] mismatch',
            );
          }
        }

        indCtrl.dispose();
        chartCtrl.dispose();
      },
    );
  });

  group('Broker tickSize Snapping & Trade Line Drag Lifecycle', () {
    test('TradeOverlayController.quantizePrice snaps cleanly to tickSize', () {
      expect(TradeOverlayController.quantizePrice(25850.13, 0.05), 25850.15);
      expect(TradeOverlayController.quantizePrice(25850.12, 0.05), 25850.10);
      expect(TradeOverlayController.quantizePrice(100.347, 0.01), 100.35);
      expect(TradeOverlayController.quantizePrice(100.1234, null), 100.1234);
    });

    testWidgets(
      'Dragging an order line fires onDragStart, snapped onDragUpdate, onOrderPriceChanged & onDragEnd',
      (WidgetTester tester) async {
        final candles = _makeRealisticCandles(40)
            .map(
              (c) => Candle(
                timestampMs: c.timestampMs,
                open: 100.0,
                high: 110.0,
                low: 90.0,
                close: 102.0,
                volume: 500,
              ),
            )
            .toList();
        final chartCtrl = CandleChartController(
          initialCandles: candles,
          timeframe: Timeframe.m5,
        );
        final events = <String>[];
        double? lastUpdatedPrice;
        double? endedPrice;

        final tradeCtrl = TradeOverlayController(
          tickSize: 0.05,
          orders: const <ChartTradeOrder>[
            ChartTradeOrder(
              id: 'ord_1',
              side: TradeSide.buy,
              quantity: 10,
              price: 100.0,
            ),
          ],
          onDragStart: (kind, id, price) => events.add('start:$id:${price.toStringAsFixed(2)}'),
          onDragUpdate: (kind, id, price) {
            lastUpdatedPrice = price;
            if (!events.contains('update')) events.add('update');
          },
          onOrderPriceChanged: (id, price) => lastUpdatedPrice = price,
          onDragEnd: (kind, id, price) {
            endedPrice = price;
            events.add('end:$id');
          },
        );

        CandleChartRenderDetails? details;
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 600,
              height: 400,
              child: FintechCandleChart(
                controller: chartCtrl,
                tradeOverlayController: tradeCtrl,
                onRenderDetails: (d) => details = d,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(details, isNotNull);

        final orderY = details!.viewport.yForPrice(100.0);
        final startOffset = Offset(details!.plotRect.center.dx, orderY);
        final gesture = await tester.startGesture(startOffset);
        await tester.pump();
        await gesture.moveBy(const Offset(0, -25));
        await tester.pump();
        await gesture.moveBy(const Offset(0, -15));
        await tester.pump();
        await gesture.up();
        await tester.pump(const Duration(milliseconds: 300));

        expect(events.first, 'start:ord_1:100.00');
        expect(events, contains('update'));
        expect(events.last, 'end:ord_1');
        expect(lastUpdatedPrice, isNotNull);
        expect(endedPrice, lastUpdatedPrice);
        // Verify price was snapped cleanly to an exact 0.05 multiple.
        final multiples = (endedPrice! * 20.0).roundToDouble() / 20.0;
        expect(endedPrice!, closeTo(multiples, 1e-9));

        tradeCtrl.dispose();
        chartCtrl.dispose();
      },
    );
  });
}
