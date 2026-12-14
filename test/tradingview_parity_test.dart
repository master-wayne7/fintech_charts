import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _makeSampleCandles({int count = 60, double start = 100.0}) {
  final out = <Candle>[];
  final baseTs = DateTime.utc(2025, 12, 10, 9, 15).millisecondsSinceEpoch;
  var p = start;
  for (var i = 0; i < count; i++) {
    final delta = (i % 5 == 0 ? 1.8 : -0.6) + (i * 0.05);
    final open = p;
    final close = (open + delta).clamp(10.0, 500.0);
    final high = (open > close ? open : close) + 1.2;
    final low = (open < close ? open : close) - 1.1;
    out.add(
      Candle(
        timestampMs: baseTs + i * 300000,
        open: open,
        high: high,
        low: low,
        close: close,
        volume: 1000.0 + (i % 7) * 400.0,
      ),
    );
    p = close;
  }
  return out;
}

void main() {
  group('Stage TV-1: PriceScaleMode, Inverted Scale & New Chart Types', () {
    test('ChartViewport yForPrice/priceForY round-trip for Linear, Log, % & Inverted', () {
      const rect = Rect.fromLTWH(0, 0, 500, 400);
      for (final mode in PriceScaleMode.values) {
        for (final inverted in const <bool>[false, true]) {
          final vp = ChartViewport(
            plotRect: rect,
            rightBarIndex: 20,
            barSpacing: 12,
            minPrice: 100.0,
            maxPrice: 200.0,
            scaleMode: mode,
            invertedScale: inverted,
            scaleAnchorPrice: 125.0,
          );
          final y150 = vp.yForPrice(150.0);
          final recovered = vp.priceForY(y150);
          expect(recovered, closeTo(150.0, 1e-6));

          final yLow = vp.yForPrice(110.0);
          final yHigh = vp.yForPrice(190.0);
          if (inverted) {
            expect(yLow, lessThan(yHigh));
          } else {
            expect(yLow, greaterThan(yHigh));
          }
        }
      }

      // Percentage & Indexed-100 formatting & nice ticks
      const pctVp = ChartViewport(
        plotRect: rect,
        rightBarIndex: 20,
        barSpacing: 12,
        minPrice: 95.0,
        maxPrice: 110.0,
        scaleMode: PriceScaleMode.percentage,
        scaleAnchorPrice: 100.0,
      );
      expect(pctVp.formatDisplayValue(105.0), '+5.00%');
      expect(pctVp.formatDisplayValue(98.5), '-1.50%');
      final pctTicks = AxisTickCalculator.computeYTicks(viewport: pctVp);
      expect(pctTicks.any((t) => t.label.endsWith('%')), isTrue);

      const idxVp = ChartViewport(
        plotRect: rect,
        rightBarIndex: 20,
        barSpacing: 12,
        minPrice: 95.0,
        maxPrice: 110.0,
        scaleMode: PriceScaleMode.indexedTo100,
        scaleAnchorPrice: 100.0,
      );
      expect(idxVp.formatDisplayValue(105.0), '105.00');
      final idxTicks = AxisTickCalculator.computeYTicks(viewport: idxVp);
      expect(idxTicks, isNotEmpty);
    });

    testWidgets(
      'Paints ohlcBars, baseline & columns under Inverted + Log modes without errors',
      (WidgetTester tester) async {
        final ctrl = CandleChartController(
          initialCandles: _makeSampleCandles(),
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            pageRouteBuilder:
                <T>(RouteSettings settings, WidgetBuilder builder) =>
                    PageRouteBuilder<T>(
                      settings: settings,
                      pageBuilder: (BuildContext ctx, _, _) => builder(ctx),
                    ),
            home: SizedBox(
              width: 480,
              height: 320,
              child: FintechCandleChart(controller: ctrl),
            ),
          ),
        );
        await tester.pump();

        for (final type in const <CandleChartType>[
          CandleChartType.ohlcBars,
          CandleChartType.baseline,
          CandleChartType.columns,
        ]) {
          ctrl.setChartType(type);
          await tester.pump();
          expect(tester.takeException(), isNull);
        }

        ctrl.setInvertedScale(true);
        ctrl.setPriceScaleMode(PriceScaleMode.percentage);
        await tester.pump();
        expect(tester.takeException(), isNull);

        ctrl.dispose();
      },
    );
  });

  group('Stage TV-2: Visible Range Volume Profile (VPVR)', () {
    test(
      'VolumeProfileCalculator computes bins, POC, and 70% Value Area bounds',
      () {
        final candles = _makeSampleCandles(count: 50);
        final vpvr = VolumeProfileCalculator.compute(
          candles: candles,
          binCount: 20,
        );
        expect(vpvr, isNotNull);
        expect(vpvr!.bins.length, 20);
        expect(vpvr.pocBinIndex, inInclusiveRange(0, 19));
        expect(vpvr.valPrice, lessThanOrEqualTo(vpvr.pocPrice));
        expect(vpvr.vahPrice, greaterThanOrEqualTo(vpvr.pocPrice));
        expect(vpvr.totalVolume, greaterThan(0));
      },
    );

    testWidgets(
      'RenderCandleChart paints VPVR when showVolumeProfile is enabled',
      (WidgetTester tester) async {
        final ctrl = CandleChartController(
          initialCandles: _makeSampleCandles(count: 50),
          config: const CandleChartConfig(showVolumeProfile: true),
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            pageRouteBuilder:
                <T>(RouteSettings settings, WidgetBuilder builder) =>
                    PageRouteBuilder<T>(
                      settings: settings,
                      pageBuilder: (BuildContext ctx, _, _) => builder(ctx),
                    ),
            home: SizedBox(
              width: 480,
              height: 320,
              child: FintechCandleChart(controller: ctrl),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        ctrl.dispose();
      },
    );
  });

  group('Stage TV-3: Bar Replay & Compare Symbol Overlays', () {
    testWidgets(
      'BarReplayController slices history, steps forward/back, and restores on exit',
      (WidgetTester tester) async {
        final candles = _makeSampleCandles(count: 40);
        final ctrl = CandleChartController(initialCandles: candles);
        final replay = BarReplayController(chartController: ctrl);

        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            pageRouteBuilder:
                <T>(RouteSettings settings, WidgetBuilder builder) =>
                    PageRouteBuilder<T>(
                      settings: settings,
                      pageBuilder: (BuildContext ctx, _, _) => builder(ctx),
                    ),
            home: Column(
              children: <Widget>[
                BarReplayControls(replayController: replay),
                Expanded(child: FintechCandleChart(controller: ctrl)),
              ],
            ),
          ),
        );
        await tester.pump();

        replay.startReplay(startIndex: 20);
        await tester.pump();
        expect(replay.isActive, isTrue);
        expect(ctrl.candleCount, 21);
        expect(
          find.byKey(const ValueKey<String>('bar_replay_toolbar')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('replay_step_forward')),
        );
        await tester.pump();
        expect(ctrl.candleCount, 22);

        await tester.tap(
          find.byKey(const ValueKey<String>('replay_step_back')),
        );
        await tester.pump();
        expect(ctrl.candleCount, 21);

        replay.seekToIndex(30);
        expect(ctrl.candleCount, 31);

        await tester.tap(find.byKey(const ValueKey<String>('replay_speed')));
        await tester.pump();
        expect(replay.speedMultiplier, 2.0);

        await tester.tap(find.byKey(const ValueKey<String>('replay_exit')));
        await tester.pump();
        expect(replay.isActive, isFalse);
        expect(ctrl.candleCount, 40);

        replay.dispose();
        ctrl.dispose();
      },
    );

    testWidgets(
      'CompareSymbolController overlays %-normalized secondary series cleanly',
      (WidgetTester tester) async {
        final primary = _makeSampleCandles(count: 40, start: 25000.0);
        final secondary = _makeSampleCandles(count: 40, start: 53000.0);
        final ctrl = CandleChartController(initialCandles: primary);
        final compare = CompareSymbolController();

        compare.addOrUpdateSeries(
          CompareSymbolSeries(
            id: 'cmp_bnf',
            symbol: 'BANKNIFTY',
            candles: secondary,
          ),
        );

        expect(
          compare.series.first.closeAtOrBefore(primary[15].timestampMs),
          closeTo(secondary[15].close, 1e-6),
        );

        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            pageRouteBuilder:
                <T>(RouteSettings settings, WidgetBuilder builder) =>
                    PageRouteBuilder<T>(
                      settings: settings,
                      pageBuilder: (BuildContext ctx, _, _) => builder(ctx),
                    ),
            home: SizedBox(
              width: 480,
              height: 320,
              child: FintechCandleChart(
                controller: ctrl,
                compareController: compare,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        compare.toggleVisibility('cmp_bnf');
        expect(compare.series.first.visible, isFalse);
        compare.removeSeries('cmp_bnf');
        expect(compare.series, isEmpty);

        compare.dispose();
        ctrl.dispose();
      },
    );
  });

  group('Stage TV-4: ObjectTreePanel, DataWindowPanel & Pine barcolor DSL', () {
    testWidgets(
      'ObjectTreePanel & DataWindowPanel inspect & toggle layers cleanly',
      (WidgetTester tester) async {
        final candles = _makeSampleCandles(count: 40);
        final ctrl = CandleChartController(initialCandles: candles);
        final ind = IndicatorController(chartController: ctrl)
          ..addIndicator(IndicatorType.ema);
        final draw = ChartDrawController(
          initialDrawings: <ChartDrawingData>[
            ChartDrawingData(
              id: 'd1',
              type: DrawingType.horizontalLine,
              anchors: <DrawingAnchorPoint>[
                DrawingAnchorPoint(
                  timestampMs: candles.last.timestampMs,
                  price: candles.last.close,
                ),
              ],
            ),
          ],
        );
        final cross = CrossHairController();
        final compare = CompareSymbolController(
          initialSeries: <CompareSymbolSeries>[
            CompareSymbolSeries(
              id: 'cmp_1',
              symbol: 'SENSEX',
              candles: _makeSampleCandles(count: 40, start: 85000),
            ),
          ],
        );

        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            pageRouteBuilder:
                <T>(RouteSettings settings, WidgetBuilder builder) =>
                    PageRouteBuilder<T>(
                      settings: settings,
                      pageBuilder: (BuildContext ctx, _, _) => builder(ctx),
                    ),
            home: Row(
              children: <Widget>[
                SizedBox(
                  width: 260,
                  height: 400,
                  child: ObjectTreePanel(
                    chartController: ctrl,
                    indicatorController: ind,
                    drawController: draw,
                    compareController: compare,
                  ),
                ),
                SizedBox(
                  width: 260,
                  height: 400,
                  child: DataWindowPanel(
                    chartController: ctrl,
                    crossHairController: cross,
                    indicatorController: ind,
                    compareController: compare,
                    symbolLabel: 'NIFTY50',
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey<String>('object_tree_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('data_window_panel')),
          findsOneWidget,
        );
        expect(find.text('Volume Profile (VPVR)'), findsOneWidget);
        expect(find.text('NIFTY50'), findsOneWidget);
        expect(find.text('SENSEX'), findsNWidgets(2));

        await tester.tap(find.byKey(const ValueKey<String>('tree_vpvr_row')));
        // Tap eye icon on VPVR row -> toggles showVolumeProfile
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey<String>('tree_vpvr_row')),
            matching: find.text('🚫'),
          ),
        );
        await tester.pump();
        expect(ctrl.config.showVolumeProfile, isTrue);

        compare.dispose();
        cross.dispose();
        draw.dispose();
        ind.dispose();
        ctrl.dispose();
      },
    );

    test('Pine DSL executes barcolor(), ta.change, ta.roc, ta.tr & updates barColorOverrides', () {
      final candles = _makeSampleCandles(count: 30);
      final ctrl = CandleChartController(initialCandles: candles);
      final ind = IndicatorController(chartController: ctrl);
      final script = ScriptController(
        chartController: ctrl,
        indicatorController: ind,
        initialSource: '''indicator('BarColor Test', overlay=true)
chg = ta.change(close, 1)
r = ta.roc(close, 5)
range = ta.tr()
plot(r, title='ROC')
if chg >= 0 {
  barcolor(color.cyan)
} else {
  barcolor(color.purple)
}''',
      );

      expect(script.lastError, isNull);
      expect(script.lastResult?.barColors, isNotNull);
      expect(script.lastResult!.barColors!.length, candles.length);
      expect(ctrl.barColorOverrides, isNotNull);
      expect(ctrl.barColorOverrides!.length, candles.length);

      script.clearOutput();
      expect(ctrl.barColorOverrides, isNull);

      script.dispose();
      ind.dispose();
      ctrl.dispose();
    });

    testWidgets(
      'Live streaming auto-follows new candles and expands manual Y-zoom when idle, without interfering while interacting',
      (WidgetTester tester) async {
        final candles = _makeSampleCandles(count: 35, start: 100.0);
        final ctrl = CandleChartController(initialCandles: candles);
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            pageRouteBuilder:
                <T>(RouteSettings settings, WidgetBuilder builder) =>
                    PageRouteBuilder<T>(
                      settings: settings,
                      pageBuilder: (BuildContext ctx, _, _) => builder(ctx),
                    ),
            home: SizedBox(
              width: 480,
              height: 320,
              child: FintechCandleChart(controller: ctrl),
            ),
          ),
        );
        await tester.pump();

        const plotRect = Rect.fromLTWH(0, 0, 416, 294);
        // Simulate slight manual Y-zoom (disables autoScaleY) and slightly tight X edge (-0.5 bar)
        ctrl.zoomY(1.2, plotRect: plotRect);
        ctrl.setViewportPosition(rightBarIndex: (candles.length - 1) - 0.5);
        final beforeVp = ctrl.buildViewport(plotRect);
        expect(ctrl.autoScaleY, isFalse);

        // Append a new candle above the manual maxPrice while user is NOT interacting
        final last = candles.last;
        final breakoutPrice = beforeVp.maxPrice + 35.0;
        ctrl.appendOrUpdateLiveCandle(
          Candle(
            timestampMs: last.timestampMs + 300000,
            open: last.close,
            high: breakoutPrice,
            low: last.close,
            close: breakoutPrice - 2.0,
            volume: 1200,
          ),
        );
        await tester.pump();

        // Must advance X so the new candle is inside view AND expand maxPrice cleanly
        final afterVp = ctrl.buildViewport(plotRect);
        expect(ctrl.rightBarIndex, greaterThanOrEqualTo(ctrl.candleCount - 1));
        expect(afterVp.maxPrice, greaterThan(breakoutPrice));

        // Now simulate user holding/dragging pointer -> live tick must NOT override zoom or scroll
        final holdGesture = await tester.startGesture(
          const Offset(200, 150),
          kind: PointerDeviceKind.touch,
        );
        await tester.pump();
        expect(ctrl.isUserInteracting, isTrue);

        final lockedMaxDuringGesture = ctrl.buildViewport(plotRect).maxPrice;
        final lockedRightDuringGesture = ctrl.rightBarIndex;
        final nextLast = ctrl.latestCandle!;
        ctrl.appendOrUpdateLiveCandle(
          Candle(
            timestampMs: nextLast.timestampMs + 300000,
            open: nextLast.close,
            high: lockedMaxDuringGesture + 50.0,
            low: nextLast.close,
            close: lockedMaxDuringGesture + 45.0,
            volume: 1500,
          ),
        );
        await tester.pump();

        expect(ctrl.rightBarIndex, closeTo(lockedRightDuringGesture, 1e-6));
        expect(
          ctrl.buildViewport(plotRect).maxPrice,
          closeTo(lockedMaxDuringGesture, 1e-6),
        );

        await holdGesture.up();
        await tester.pump(const Duration(milliseconds: 500));
        expect(ctrl.isUserInteracting, isFalse);

        ctrl.dispose();
      },
    );
  });
}
