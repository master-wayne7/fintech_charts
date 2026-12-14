import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _sampleCandles(int count) {
  const start = 1700000000000;
  return List<Candle>.generate(count, (i) {
    final open = 100.0 + (i % 7) - 3.0 + i * 0.2;
    final close = open + (i.isEven ? 2.5 : -1.8);
    return Candle(
      timestampMs: start + i * Timeframe.m5.durationMs,
      open: open,
      high: (open > close ? open : close) + 1.5,
      low: (open < close ? open : close) - 1.5,
      close: close,
      volume: 1000 + i * 25,
    );
  });
}

void main() {
  group('CandleChartController', () {
    test('handles pan, focal zoom, live updates, prepend, and resetView', () {
      final controller = CandleChartController(
        initialCandles: _sampleCandles(80),
        timeframe: Timeframe.m5,
      );
      const plotRect = Rect.fromLTWH(0, 0, 400, 240);
      final initialRight = controller.rightBarIndex;
      final initialSpacing = controller.barSpacing;

      // Pan left by 50px -> shifts rightBarIndex backward.
      controller.scrollByPixels(50, plotWidth: plotRect.width);
      expect(controller.rightBarIndex, lessThan(initialRight));

      // Focal zoom preserves bar under focalX.
      const focalX = 200.0;
      final barBefore = controller.buildViewport(plotRect).barIndexForX(focalX);
      controller.zoomX(1.5, plotRect: plotRect, focalX: focalX);
      final barAfter = controller.buildViewport(plotRect).barIndexForX(focalX);
      expect(controller.barSpacing, greaterThan(initialSpacing));
      expect(barAfter, closeTo(barBefore, 1e-6));

      // Update forming live candle (same timestamp) vs append new candle.
      final latest = controller.latestCandle!;
      controller.appendOrUpdateLiveCandle(
        latest.copyWith(close: latest.close + 3),
      );
      expect(controller.candleCount, 80);
      expect(controller.latestCandle!.close, latest.close + 3);

      controller.appendOrUpdateLiveCandle(
        Candle(
          timestampMs: latest.timestampMs + Timeframe.m5.durationMs,
          open: latest.close + 3,
          high: latest.close + 5,
          low: latest.close + 1,
          close: latest.close + 4,
        ),
      );
      expect(controller.candleCount, 81);

      // Prepending historical candles keeps rightBarIndex anchored on same data.
      final beforePrepend = controller.rightBarIndex;
      controller.prependHistoricalCandles(_sampleCandles(10));
      expect(controller.candleCount, 91);
      expect(controller.rightBarIndex, closeTo(beforePrepend + 10, 1e-6));

      controller.resetView();
      expect(controller.barSpacing, initialSpacing);
      expect(controller.autoScaleY, isTrue);
    });
  });

  group('FintechCandleChart widget & RenderCandleChart', () {
    testWidgets(
      'lays out, paints, pans, scrolls to zoom, and double-taps to reset',
      (WidgetTester tester) async {
        final controller = CandleChartController(
          initialCandles: _sampleCandles(100),
        );
        CandleChartRenderDetails? lastDetails;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 500,
                height: 320,
                child: FintechCandleChart(
                  controller: controller,
                  theme: FintechChartTheme.dark(),
                  onRenderDetails: (details) => lastDetails = details,
                ),
              ),
            ),
          ),
        );

        expect(lastDetails, isNotNull);
        expect(lastDetails!.plotRect.width, closeTo(500 - 64, 1e-6));
        expect(lastDetails!.plotRect.height, closeTo(320 - 26, 1e-6));
        expect(lastDetails!.mapper.visibleBarRange(), isNotNull);

        final initialRight = controller.rightBarIndex;
        await tester.drag(find.byType(FintechCandleChart), const Offset(80, 0));
        await tester.pump();
        expect(controller.rightBarIndex, lessThan(initialRight));

        // Double-tap resets view back to latest candle + default spacing.
        await tester.tap(find.byType(FintechCandleChart));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.byType(FintechCandleChart));
        await tester.pump(const Duration(milliseconds: 300));
        expect(controller.rightBarIndex, closeTo(initialRight, 1e-6));

        // Pointer scroll event zooms X-axis.
        final center = tester.getCenter(find.byType(FintechCandleChart));
        final oldSpacing = controller.barSpacing;
        tester.binding.handlePointerEvent(
          PointerScrollEvent(
            position: center,
            scrollDelta: const Offset(0, -120),
          ),
        );
        await tester.pump();
        expect(controller.barSpacing, greaterThan(oldSpacing));

        controller.dispose();
      },
    );
  });
}
