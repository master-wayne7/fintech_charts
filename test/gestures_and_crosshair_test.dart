import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _sampleCandles(int count) {
  const start = 1700000000000;
  return List<Candle>.generate(count, (i) {
    final open = 100.0 + i * 0.5;
    final close = open + (i.isEven ? 2.0 : -1.5);
    return Candle(
      timestampMs: start + i * Timeframe.m5.durationMs,
      open: open,
      high: (open > close ? open : close) + 3.0,
      low: (open < close ? open : close) - 3.0,
      close: close,
      volume: 1000.0 + i * 10,
    );
  });
}

void main() {
  group('CrossHairController & CrosshairSyncController', () {
    test('snaps X to nearest bar and Y to nearest OHLC in magnet mode', () {
      final candles = _sampleCandles(30);
      final controller = CandleChartController(initialCandles: candles);
      const plotRect = Rect.fromLTWH(0, 0, 400, 240);
      final mapper = controller.createMapper(plotRect);
      final details = CandleChartRenderDetails(
        size: const Size(464, 266),
        plotRect: plotRect,
        yAxisRect: const Rect.fromLTWH(400, 0, 64, 240),
        xAxisRect: const Rect.fromLTWH(0, 240, 400, 26),
        viewport: mapper.viewport,
        mapper: mapper,
        pixelLayout: CandlePixelGrid.computeLayout(
          barSpacing: mapper.viewport.barSpacing,
          devicePixelRatio: 1.0,
        ),
      );

      final crossHair = CrossHairController(
        trackingMode: CrossHairTrackingMode.magnet,
      );

      const targetIdx = 20;
      final targetCandle = candles[targetIdx];
      final targetX = mapper.viewport.xForBarIndex(targetIdx.toDouble()) + 1.5;
      final nearHighY = mapper.viewport.yForPrice(targetCandle.high - 0.1);

      crossHair.updateFromLocalPosition(Offset(targetX, nearHighY), details);
      expect(crossHair.isActive, isTrue);
      expect(crossHair.state.snappedCandleIndex, targetIdx);
      expect(crossHair.state.snappedPrice, closeTo(targetCandle.high, 1e-6));
      expect(crossHair.state.snappedTimeMs, targetCandle.timestampMs);

      crossHair.setTrackingMode(CrossHairTrackingMode.none);
      expect(crossHair.isActive, isFalse);

      crossHair.dispose();
      controller.dispose();
    });

    test(
      'CrosshairSyncController enforces active driver ownership on clear',
      () {
        final sync = CrosshairSyncController();
        final ownerA = Object();
        final ownerB = Object();

        sync.publish(owner: ownerA, timestampMs: 123456, price: 99.5);
        expect(sync.isActive, isTrue);
        expect(sync.timestampMs, 123456);

        // Non-driver cannot clear ownerA's session.
        sync.clear(owner: ownerB);
        expect(sync.isActive, isTrue);

        sync.clear(owner: ownerA);
        expect(sync.isActive, isFalse);

        sync.dispose();
      },
    );
  });

  group('FintechCandleChart Stage 2 Interactions', () {
    testWidgets('hover activates crosshair & inline OHLC; exit hides it', (
      WidgetTester tester,
    ) async {
      final controller = CandleChartController(
        initialCandles: _sampleCandles(50),
      );
      final crossHair = CrossHairController();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 500,
              height: 320,
              child: FintechCandleChart(
                controller: controller,
                crossHairController: crossHair,
                showInlineOhlc: true,
                symbolLabel: 'NIFTY',
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('NIFTY'), findsOneWidget);
      expect(crossHair.isActive, isFalse);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      await tester.pump();

      final chartCenter = tester.getCenter(find.byType(FintechCandleChart));
      await gesture.moveTo(chartCenter);
      await tester.pump();
      expect(crossHair.isActive, isTrue);
      expect(crossHair.state.snappedCandle, isNotNull);

      await gesture.moveTo(const Offset(1, 1)); // Outside centered 500x320 box
      await tester.pump();
      expect(crossHair.isActive, isFalse);

      await gesture.removePointer();
      crossHair.dispose();
      controller.dispose();
    });

    testWidgets(
      'Y-axis drag scales price manually and double-tap restores autoScaleY',
      (WidgetTester tester) async {
        final controller = CandleChartController(
          initialCandles: _sampleCandles(50),
        );
        CandleChartRenderDetails? details;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 500,
                height: 320,
                child: FintechCandleChart(
                  controller: controller,
                  onRenderDetails: (d) => details = d,
                ),
              ),
            ),
          ),
        );

        final boxTopLeft = tester.getTopLeft(find.byType(FintechCandleChart));
        final yAxisGlobalCenter = boxTopLeft + details!.yAxisRect.center;

        expect(controller.autoScaleY, isTrue);
        await tester.dragFrom(yAxisGlobalCenter, const Offset(0, -60));
        await tester.pump();
        expect(controller.autoScaleY, isFalse);

        // Double-tap on Y-axis re-enables autoScaleY.
        await tester.tapAt(yAxisGlobalCenter);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(yAxisGlobalCenter);
        await tester.pump(const Duration(milliseconds: 300));
        expect(controller.autoScaleY, isTrue);

        controller.dispose();
      },
    );

    testWidgets(
      'Two-finger hold activates crosshair on touch and ends on release',
      (WidgetTester tester) async {
        final controller = CandleChartController(
          initialCandles: _sampleCandles(50),
        );
        final crossHair = CrossHairController();

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 500,
                height: 320,
                child: FintechCandleChart(
                  controller: controller,
                  crossHairController: crossHair,
                  twoFingerHoldDuration: const Duration(milliseconds: 150),
                ),
              ),
            ),
          ),
        );

        final center = tester.getCenter(find.byType(FintechCandleChart));
        final g1 = await tester.startGesture(center + const Offset(-20, 0));
        final g2 = await tester.startGesture(center + const Offset(20, 0));

        // Before hold duration elapses, crosshair is still inactive.
        await tester.pump(const Duration(milliseconds: 80));
        expect(crossHair.isActive, isFalse);

        // Once hold duration elapses, crosshair activates at midpoint.
        await tester.pump(const Duration(milliseconds: 120));
        expect(crossHair.isActive, isTrue);

        // Moving fingers updates crosshair position.
        final firstTime = crossHair.state.snappedTimeMs;
        await g1.moveBy(const Offset(-40, 0));
        await g2.moveBy(const Offset(-40, 0));
        await tester.pump();
        expect(crossHair.state.snappedTimeMs, isNot(firstTime));

        await g1.up();
        await g2.up();
        await tester.pump();
        expect(crossHair.isActive, isFalse);

        crossHair.dispose();
        controller.dispose();
      },
    );

    testWidgets('CrosshairSyncController syncs two charts cleanly', (
      WidgetTester tester,
    ) async {
      final candles = _sampleCandles(60);
      final c1 = CandleChartController(initialCandles: candles);
      final c2 = CandleChartController(initialCandles: candles);
      final ch1 = CrossHairController();
      final ch2 = CrossHairController();
      final sync = CrosshairSyncController();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: <Widget>[
              Expanded(
                child: FintechCandleChart(
                  controller: c1,
                  crossHairController: ch1,
                  crosshairSyncController: sync,
                ),
              ),
              Expanded(
                child: FintechCandleChart(
                  controller: c2,
                  crossHairController: ch2,
                  crosshairSyncController: sync,
                ),
              ),
            ],
          ),
        ),
      );

      final chart1Center = tester.getCenter(
        find.byWidgetPredicate(
          (w) => w is FintechCandleChart && identical(w.controller, c1),
        ),
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(chart1Center);
      await tester.pump();

      expect(ch1.isActive, isTrue);
      expect(ch2.isActive, isTrue);
      expect(ch2.state.snappedTimeMs, ch1.state.snappedTimeMs);

      await mouse.removePointer();
      sync.dispose();
      ch1.dispose();
      ch2.dispose();
      c1.dispose();
      c2.dispose();
    });

    testWidgets('Inertial fling scroll advances rightBarIndex over frames', (
      WidgetTester tester,
    ) async {
      final controller = CandleChartController(
        initialCandles: _sampleCandles(200),
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 500,
              height: 320,
              child: FintechCandleChart(controller: controller),
            ),
          ),
        ),
      );

      final startRight = controller.rightBarIndex;
      await tester.fling(
        find.byType(FintechCandleChart),
        const Offset(180, 0),
        1200,
      );
      final rightAfterLift = controller.rightBarIndex;
      expect(rightAfterLift, lessThan(startRight));

      await tester.pump(); // Starts Ticker at elapsed = 0
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.rightBarIndex, lessThan(rightAfterLift));

      await tester.pumpAndSettle();
      controller.dispose();
    });
  });
}
