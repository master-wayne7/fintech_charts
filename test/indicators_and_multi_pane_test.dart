import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _sampleCandles(int count) {
  const start = 1700000000000;
  return List<Candle>.generate(count, (i) {
    final wave = (i % 10) < 5 ? (i % 5) * 1.5 : (5 - (i % 5)) * 1.5;
    final base = 100.0 + i * 0.4 + wave;
    final close = base + (i.isEven ? 1.5 : -1.0);
    return Candle(
      timestampMs: start + i * Timeframe.m5.durationMs,
      open: base,
      high: (base > close ? base : close) + 2.0,
      low: (base < close ? base : close) - 2.0,
      close: close,
      volume: 1000.0 + i * 50.0,
    );
  });
}

void main() {
  group('IndicatorCalculator Math', () {
    test('SMA, EMA, Bollinger, MACD, and RSI produce exact values', () {
      final smaOut = IndicatorCalculator.sma(<double>[10, 20, 30, 40, 50], 3);
      expect(smaOut, <double?>[null, null, 20.0, 30.0, 40.0]);

      final emaOut = IndicatorCalculator.ema(<double>[10, 20, 30, 40, 50], 3);
      // Seed SMA(10,20,30)=20; k=0.5 -> 40*0.5+20*0.5=30 -> 50*0.5+30*0.5=40
      expect(emaOut, <double?>[null, null, 20.0, 30.0, 40.0]);

      final upRsi = IndicatorCalculator.rsi(
        List<double>.generate(20, (i) => 100.0 + i),
        14,
      );
      expect(upRsi.last, closeTo(100.0, 1e-9));

      final candles = _sampleCandles(60);
      final bb = IndicatorCalculator.compute(
        config: IndicatorInstanceConfig.defaults(
          IndicatorType.bollingerBands,
          id: 'bb1',
        ),
        candles: candles,
      );
      expect(bb.series.length, 3);
      expect(bb.series[0].values.last!, greaterThan(bb.series[1].values.last!));
      expect(bb.series[1].values.last!, greaterThan(bb.series[2].values.last!));

      final macd = IndicatorCalculator.compute(
        config: IndicatorInstanceConfig.defaults(
          IndicatorType.macd,
          id: 'macd1',
        ),
        candles: candles,
      );
      final hist = macd.series[0].values.last!;
      final macdLine = macd.series[1].values.last!;
      final signal = macd.series[2].values.last!;
      expect(hist, closeTo(macdLine - signal, 1e-9));
    });

    test(
      'computes all 25 IndicatorTypes cleanly on normal and empty series',
      () {
        final candles = _sampleCandles(80);
        for (final type in IndicatorType.values) {
          final cfg = IndicatorInstanceConfig.defaults(
            type,
            id: 't_${type.name}',
          );
          final out = IndicatorCalculator.compute(
            config: cfg,
            candles: candles,
          );
          expect(out.type, type);
          for (final s in out.series) {
            for (final v in s.values) {
              if (v != null) {
                expect(v.isFinite, isTrue, reason: 'Non-finite value in $type');
              }
            }
          }

          // Empty candle list must never throw.
          final emptyOut = IndicatorCalculator.compute(
            config: cfg,
            candles: const <Candle>[],
          );
          expect(emptyOut.type, type);
        }
      },
    );
  });

  group('IndicatorController', () {
    test('caches outputs across pan/zoom, recomputes on live tick, and serializes JSON', () {
      final chartCtrl = CandleChartController(
        initialCandles: _sampleCandles(60),
      );
      final indCtrl = IndicatorController(chartController: chartCtrl);

      final rsiCfg = indCtrl.addIndicator(IndicatorType.rsi);
      final firstOutput = indCtrl.outputFor(rsiCfg.id)!;

      // Panning and zooming must NOT discard cached output identity.
      chartCtrl.scrollByPixels(40);
      chartCtrl.zoomX(1.2, plotRect: const Rect.fromLTWH(0, 0, 400, 200));
      expect(identical(indCtrl.outputFor(rsiCfg.id), firstOutput), isTrue);

      // Appending a live candle DOES recompute.
      final last = chartCtrl.latestCandle!;
      chartCtrl.appendOrUpdateLiveCandle(
        Candle(
          timestampMs: last.timestampMs + Timeframe.m5.durationMs,
          open: last.close,
          high: last.close + 5,
          low: last.close - 1,
          close: last.close + 4,
          volume: 5000,
        ),
      );
      expect(indCtrl.outputFor(rsiCfg.id)!.series.first.values.length, 61);

      // Resize clamping
      indCtrl.resizeSubChart(rsiCfg.id, 500);
      expect(indCtrl.configs.first.subChartHeight, 360.0);
      indCtrl.resizeSubChart(rsiCfg.id, 10);
      expect(indCtrl.configs.first.subChartHeight, 60.0);

      // JSON round-trip
      final json = indCtrl.exportJson();
      indCtrl.clearAll();
      expect(indCtrl.configs, isEmpty);
      indCtrl.importJson(json);
      expect(indCtrl.configs.length, 1);
      expect(indCtrl.configs.first.type, IndicatorType.rsi);

      indCtrl.dispose();
      chartCtrl.dispose();
    });
  });

  group('FintechMultiPaneChart, Resizer & Indicator Panels', () {
    testWidgets('renders overlays + resizable sub-charts and syncs crosshair', (
      WidgetTester tester,
    ) async {
      final chartCtrl = CandleChartController(
        initialCandles: _sampleCandles(80),
      );
      final indCtrl = IndicatorController(chartController: chartCtrl);
      final syncCtrl = CrosshairSyncController();

      indCtrl.addIndicator(IndicatorType.ema);
      indCtrl.addIndicator(IndicatorType.bollingerBands);
      indCtrl.addIndicator(IndicatorType.ichimoku);
      final rsiCfg = indCtrl.addIndicator(IndicatorType.rsi);
      indCtrl.addIndicator(IndicatorType.macd);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 600,
              height: 520,
              child: FintechMultiPaneChart(
                controller: chartCtrl,
                indicatorController: indCtrl,
                crosshairSyncController: syncCtrl,
                symbolLabel: 'BANKNIFTY',
              ),
            ),
          ),
        ),
      );

      // Drag resizer divider upward by 30px -> RSI sub-pane grows by 30px.
      final initialH = indCtrl.configs
          .firstWhere((c) => c.id == rsiCfg.id)
          .subChartHeight;
      await tester.drag(
        find.byKey(ValueKey<String>('resizer_${rsiCfg.id}')),
        const Offset(0, -30),
      );
      await tester.pump();
      final resizedH = indCtrl.configs
          .firstWhere((c) => c.id == rsiCfg.id)
          .subChartHeight;
      expect(resizedH, closeTo(initialH + 30, 1e-6));

      // Mouse hover on main pane activates synced crosshair.
      final mainCenter = tester.getCenter(find.byType(FintechCandleChart));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(mainCenter);
      await tester.pump();
      expect(syncCtrl.isActive, isTrue);

      await mouse.removePointer();
      syncCtrl.dispose();
      indCtrl.dispose();
      chartCtrl.dispose();
    });

    testWidgets(
      'IndicatorSelectorPanel filters/adds and ActiveIndicatorsPanel edits/removes',
      (WidgetTester tester) async {
        final chartCtrl = CandleChartController(
          initialCandles: _sampleCandles(40),
        );
        final indCtrl = IndicatorController(chartController: chartCtrl);

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 340,
                height: 460,
                child: Column(
                  children: <Widget>[
                    ActiveIndicatorsPanel(indicatorController: indCtrl),
                    Expanded(
                      child: IndicatorSelectorPanel(
                        indicatorController: indCtrl,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        // Filter to Oscillators and add RSI.
        await tester.tap(
          find.byKey(const ValueKey<String>('ind_cat_oscillator')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey<String>('add_ind_rsi')));
        await tester.pump();

        expect(indCtrl.configs.length, 1);
        final id = indCtrl.configs.first.id;
        expect(find.text('RSI (14)'), findsOneWidget);

        // Increment period from 14 -> 15.
        await tester.tap(find.byKey(ValueKey<String>('inc_period_$id')));
        await tester.pump();
        expect(find.text('RSI (15)'), findsOneWidget);

        // Remove indicator.
        await tester.tap(find.byKey(ValueKey<String>('remove_ind_$id')));
        await tester.pump();
        expect(indCtrl.configs, isEmpty);

        indCtrl.dispose();
        chartCtrl.dispose();
      },
    );

    testWidgets(
      'IndicatorLegendOverlay and SubChartIndicatorPane reveal hover controls to hide, reorder, and remove',
      (WidgetTester tester) async {
        final chartCtrl = CandleChartController(
          initialCandles: _sampleCandles(70),
        );
        final indCtrl = IndicatorController(chartController: chartCtrl);
        final ema = indCtrl.addIndicator(IndicatorType.ema);
        final sma = indCtrl.addIndicator(IndicatorType.sma);
        final atr = indCtrl.addIndicator(IndicatorType.atr);
        final rsi = indCtrl.addIndicator(IndicatorType.rsi);

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 800,
              height: 600,
              child: FintechMultiPaneChart(
                controller: chartCtrl,
                indicatorController: indCtrl,
                symbolLabel: 'NIFTY',
              ),
            ),
          ),
        );
        await tester.pump();

        // 1. Hover EMA overlay legend pill -> reveal Hide, ↑ reorder, ✕ remove
        final emaPill = find.byKey(ValueKey<String>('legend_pill_${ema.id}'));
        expect(emaPill, findsOneWidget);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: tester.getCenter(emaPill));
        addTearDown(mouse.removePointer);
        await tester.pump();

        expect(
          find.byKey(ValueKey<String>('legend_hide_${ema.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey<String>('legend_front_${ema.id}')),
          findsOneWidget,
        );

        // Toggle visibility on EMA
        await tester.tap(find.byKey(ValueKey<String>('legend_hide_${ema.id}')));
        await tester.pump();
        expect(
          indCtrl.configs.firstWhere((c) => c.id == ema.id).visible,
          isFalse,
        );

        // Bring EMA forward above SMA
        await tester.tap(
          find.byKey(ValueKey<String>('legend_front_${ema.id}')),
        );
        await tester.pump();
        expect(indCtrl.overlayConfigs.last.id, ema.id);

        // Remove SMA via legend pill
        final smaPill = find.byKey(ValueKey<String>('legend_pill_${sma.id}'));
        await mouse.moveTo(tester.getCenter(smaPill));
        await tester.pump();
        await tester.tap(
          find.byKey(ValueKey<String>('legend_remove_${sma.id}')),
        );
        await tester.pump();
        expect(indCtrl.overlayConfigs.length, 1);

        // 2. Hover top sub-pane (ATR) -> reveals ↓ button; clicking ↓ swaps ATR below RSI
        final topSubPane = find.byType(SubChartIndicatorPane).first;
        await mouse.moveTo(tester.getCenter(topSubPane));
        await tester.pump();

        expect(
          find.byKey(ValueKey<String>('sub_down_${atr.id}')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(ValueKey<String>('sub_down_${atr.id}')));
        await tester.pump();

        expect(indCtrl.subChartConfigs[0].id, rsi.id);
        expect(indCtrl.subChartConfigs[1].id, atr.id);

        indCtrl.dispose();
        chartCtrl.dispose();
      },
    );
  });
}
