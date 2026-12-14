import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _baseCandles(int count, {int startMs = 1700000000000}) {
  return List<Candle>.generate(count, (int i) {
    final open = 100.0 + (i % 12) * 0.8;
    final close = open + (i.isEven ? 1.2 : -0.7);
    return Candle(
      timestampMs: startMs + i * Timeframe.m1.durationMs,
      open: open,
      high: (open > close ? open : close) + 1.5,
      low: (open < close ? open : close) - 1.5,
      close: close,
      volume: 1000.0 + i * 5.0,
    );
  });
}

void main() {
  group('Fault Tolerance & Input Sanitization', () {
    test(
      'filters NaN/Infinity/negative ticks, fixes inverted H/L, and maintains chronological order on late ticks',
      () {
        final ctrl = CandleChartController(
          initialCandles: _baseCandles(10),
          timeframe: Timeframe.m1,
        );
        final lastTs = ctrl.candles.last.timestampMs;

        // Invalid NaN / Infinity / negative timestamps are safely ignored.
        ctrl.appendOrUpdateLiveCandle(
          Candle(
            timestampMs: lastTs + Timeframe.m1.durationMs,
            open: 100,
            high: double.nan,
            low: 99,
            close: 100,
          ),
        );
        ctrl.appendOrUpdateLiveCandle(
          Candle(
            timestampMs: lastTs + Timeframe.m1.durationMs,
            open: double.infinity,
            high: 105,
            low: 99,
            close: 100,
          ),
        );
        ctrl.appendOrUpdateLiveCandle(
          const Candle(
            timestampMs: -1,
            open: 100,
            high: 101,
            low: 99,
            close: 100,
          ),
        );
        expect(ctrl.candleCount, 10);

        // Inverted high/low gets sanitized on ingest.
        ctrl.appendOrUpdateLiveCandle(
          Candle(
            timestampMs: lastTs + Timeframe.m1.durationMs,
            open: 110,
            high: 105, // deliberately below open/close
            low: 115, // deliberately above open/close
            close: 112,
            volume: 200,
          ),
        );
        expect(ctrl.candleCount, 11);
        expect(ctrl.latestCandle!.high, closeTo(115.0, 1e-9));
        expect(ctrl.latestCandle!.low, closeTo(105.0, 1e-9));

        // Out-of-order late bar merges cleanly in sorted timestamp order.
        final midGapTs = ctrl.candles[4].timestampMs + 30000;
        ctrl.appendOrUpdateLiveCandle(
          Candle(
            timestampMs: midGapTs,
            open: 103,
            high: 104,
            low: 102,
            close: 103.5,
          ),
        );
        expect(ctrl.candleCount, 12);
        for (var i = 1; i < ctrl.candles.length; i++) {
          expect(
            ctrl.candles[i].timestampMs,
            greaterThan(ctrl.candles[i - 1].timestampMs),
          );
        }

        // Replacing an older bar by exact timestamp updates without duplicating.
        ctrl.appendOrUpdateLiveCandle(
          Candle(
            timestampMs: midGapTs,
            open: 103,
            high: 109,
            low: 101,
            close: 108,
          ),
        );
        expect(ctrl.candleCount, 12);
        expect(ctrl.candles[5].close, closeTo(108.0, 1e-9));

        ctrl.dispose();
      },
    );

    test('incremental Heikin-Ashi tail updates match full series computation', () {
      final initial = _baseCandles(25);
      final ctrl = CandleChartController(
        initialCandles: initial,
        timeframe: Timeframe.m1,
        chartType: CandleChartType.heikinAshi,
      );

      final lastTs = ctrl.candles.last.timestampMs;
      // Mutate tail bar several times + append 3 new bars
      ctrl.appendOrUpdateLiveCandle(
        Candle(
          timestampMs: lastTs,
          open: 105,
          high: 120,
          low: 100,
          close: 118,
          volume: 1500,
        ),
      );
      ctrl.appendOrUpdateLiveCandle(
        Candle(
          timestampMs: lastTs + Timeframe.m1.durationMs,
          open: 118,
          high: 122,
          low: 114,
          close: 116,
          volume: 900,
        ),
      );
      ctrl.appendOrUpdateLiveCandle(
        Candle(
          timestampMs: lastTs + Timeframe.m1.durationMs * 2,
          open: 116,
          high: 119,
          low: 110,
          close: 111,
          volume: 1100,
        ),
      );

      final expected = CandleSeriesTransform.toHeikinAshi(ctrl.candles);
      expect(ctrl.displayCandles.length, expected.length);
      for (var i = 0; i < expected.length; i++) {
        expect(ctrl.displayCandles[i], expected[i]);
      }

      ctrl.dispose();
    });
  });

  group('High-Frequency Ingestion, Coalescing & Multi-Tool Stress', () {
    testWidgets(
      'coalesces 2,000 rapid enqueueLiveCandle ticks with 37 drawings, indicators, and ChartInlineOhlc',
      (WidgetTester tester) async {
        final initial = _baseCandles(400);
        final chartCtrl = CandleChartController(
          initialCandles: initial,
          timeframe: Timeframe.m1,
          bufferCapacity: 2048,
        );
        var notifyCount = 0;
        chartCtrl.addListener(() => notifyCount++);

        final indCtrl = IndicatorController(chartController: chartCtrl)
          ..addIndicator(IndicatorType.ema)
          ..addIndicator(IndicatorType.rsi);

        final drawCtrl = ChartDrawController();
        // Add one of every drawing tool across visible & historical bars so
        // culling + VWAP caching + hit-testing execute under load.
        for (var i = 0; i < DrawingType.values.length; i++) {
          final type = DrawingType.values[i];
          if (type.group == DrawingToolGroup.cursors) {
            continue;
          }
          final idx = (i * 8).clamp(0, initial.length - 5);
          drawCtrl.addDrawing(
            ChartDrawingData(
              id: 'stress_$i',
              type: type,
              anchors: <DrawingAnchorPoint>[
                DrawingAnchorPoint(
                  timestampMs: initial[idx].timestampMs,
                  price: initial[idx].low,
                ),
                DrawingAnchorPoint(
                  timestampMs: initial[idx + 2].timestampMs,
                  price: initial[idx + 2].high,
                ),
                DrawingAnchorPoint(
                  timestampMs: initial[idx + 4].timestampMs,
                  price: initial[idx + 4].close,
                ),
              ],
            ),
            select: false,
            recordHistory: false,
          );
        }

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 1000,
              height: 600,
              child: FintechMultiPaneChart(
                controller: chartCtrl,
                indicatorController: indCtrl,
                drawController: drawCtrl,
                showInlineOhlc: true,
                symbolLabel: 'STRESS',
              ),
            ),
          ),
        );
        await tester.pump();
        notifyCount = 0;

        // Burst 2,000 live ticks through enqueueLiveCandle in a tight loop.
        final baseTs = chartCtrl.candles.last.timestampMs;
        final sw = Stopwatch()..start();
        for (var i = 0; i < 2000; i++) {
          final barOffset = i ~/ 10; // 10 updates per candle
          final ts = baseTs + barOffset * Timeframe.m1.durationMs;
          final price = 110.0 + (i % 50) * 0.25;
          chartCtrl.enqueueLiveCandle(
            Candle(
              timestampMs: ts,
              open: 110.0,
              high: price + 1.0,
              low: 109.0,
              close: price,
              volume: 500.0 + i,
            ),
          );
        }
        await tester.pump();
        sw.stop();

        // 2,000 ticks coalesced cleanly into single frame notification(s).
        expect(notifyCount, lessThanOrEqualTo(5));
        expect(sw.elapsedMilliseconds, lessThan(4000));
        expect(chartCtrl.candleCount, 400 + 199);

        // Simulate mouse hover gestures across the plot with 35+ drawings loaded.
        final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer(location: const Offset(300, 200));
        addTearDown(gesture.removePointer);
        await tester.pump();
        for (var x = 310.0; x <= 410.0; x += 10.0) {
          await gesture.moveTo(Offset(x, 210));
          await tester.pump(const Duration(milliseconds: 16));
        }

        // Safe dispose mid-animation/hover leaves zero errors.
        drawCtrl.dispose();
        indCtrl.dispose();
        chartCtrl.dispose();
      },
    );
  });
}
