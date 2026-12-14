import 'dart:async';
import 'dart:typed_data';

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _makeSampleCandles(int count, {int startMs = 1700000000000}) {
  return List<Candle>.generate(count, (int i) {
    final base = 100.0 + i * 0.5;
    return Candle(
      timestampMs: startMs + i * Timeframe.m5.durationMs,
      open: base,
      high: base + 1.5,
      low: base - 1.0,
      close: base + 0.4,
      volume: 100.0 + i,
    );
  });
}

void main() {
  group('WebSocket & Tick Stream Ingestion', () {
    test(
      'MarketTick.fromJson & Candle.fromJson parse custom keys and strings',
      () {
        final tick = MarketTick.fromJson(
          <String, dynamic>{'t': '1700000000000', 'p': '25410.75', 'v': '12.5'},
          timestampKey: 't',
          priceKey: 'p',
          volumeKey: 'v',
        );
        expect(tick.timestampMs, 1700000000000);
        expect(tick.price, 25410.75);
        expect(tick.volume, 12.5);
        expect(tick.isValid, isTrue);

        final candle = Candle.fromJson(
          <String, dynamic>{
            'ts': 1700000000000,
            'o': '100',
            'h': '105',
            'l': '99',
            'c': '103',
            'q': '500',
          },
          timestampKey: 'ts',
          openKey: 'o',
          highKey: 'h',
          lowKey: 'l',
          closeKey: 'c',
          volumeKey: 'q',
        );
        expect(candle.open, 100.0);
        expect(candle.high, 105.0);
        expect(candle.low, 99.0);
        expect(candle.close, 103.0);
        expect(candle.volume, 500.0);
      },
    );

    test(
      'ingestTradeTick aggregates ticks into OHLCV bars and rolls buckets',
      () {
        final controller = CandleChartController(
          timeframe: Timeframe.m5,
          marketHours: MarketHours.continuous24x7,
        );
        const bucket0 = 1700000100000; // multiple of 5m (300000ms)
        controller.ingestTradeTick(
          timestampMs: bucket0 + 10000,
          price: 100.0,
          volume: 5.0,
          coalesce: false,
        );
        controller.ingestTradeTick(
          timestampMs: bucket0 + 60000,
          price: 104.0,
          volume: 3.0,
          coalesce: false,
        );
        controller.ingestTradeTick(
          timestampMs: bucket0 + 120000,
          price: 98.5,
          volume: 2.0,
          coalesce: false,
        );
        controller.ingestTradeTick(
          timestampMs: bucket0 + 200000,
          price: 102.0,
          volume: 1.5,
          coalesce: false,
        );

        expect(controller.candleCount, 1);
        final bar0 = controller.candles.single;
        expect(bar0.timestampMs, bucket0);
        expect(bar0.open, 100.0);
        expect(bar0.high, 104.0);
        expect(bar0.low, 98.5);
        expect(bar0.close, 102.0);
        expect(bar0.volume, 11.5);

        // Next 5m bucket starts a fresh candle.
        controller.ingestTradeTick(
          timestampMs: bucket0 + 305000,
          price: 103.0,
          volume: 4.0,
          coalesce: false,
        );
        expect(controller.candleCount, 2);
        expect(controller.candles.last.timestampMs, bucket0 + 300000);
        expect(controller.candles.last.open, 103.0);
        expect(controller.candles.last.volume, 4.0);

        // Invalid ticks are safely ignored.
        controller.ingestTradeTick(
          timestampMs: bucket0 + 310000,
          price: double.nan,
          volume: 1.0,
          coalesce: false,
        );
        expect(controller.candles.last.close, 103.0);

        controller.dispose();
      },
    );

    test('bindTickStream ingests async WebSocket events and auto-cancels on dispose', () async {
      final ws = StreamController<Map<String, dynamic>>.broadcast();
      final controller = CandleChartController(
        timeframe: Timeframe.m1,
        marketHours: MarketHours.continuous24x7,
      );

      controller.bindTickStream<Map<String, dynamic>>(
        ws.stream,
        mapper: (Map<String, dynamic> m) => MarketTick.fromJson(
          m,
          timestampKey: 'ts',
          priceKey: 'ltp',
          volumeKey: 'qty',
        ),
        coalesce: false,
      );

      expect(ws.hasListener, isTrue);
      ws.add(<String, dynamic>{'ts': 1700000100000, 'ltp': 200.0, 'qty': 10});
      ws.add(<String, dynamic>{'ts': 1700000120000, 'ltp': 205.5, 'qty': 5});
      await Future<void>.delayed(Duration.zero);

      expect(controller.candleCount, 1);
      expect(controller.candles.single.high, 205.5);
      expect(controller.candles.single.volume, 15.0);

      controller.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(ws.hasListener, isFalse);
      await ws.close();
    });

    test(
      'onLoadMoreHistory triggers once at left edge and re-arms after prepend',
      () async {
        var historyRequests = 0;
        final initial = _makeSampleCandles(30, startMs: 1700009000000);
        late final CandleChartController controller;
        controller = CandleChartController(
          initialCandles: initial,
          timeframe: Timeframe.m5,
          config: const CandleChartConfig(historyLoadThresholdBars: 10),
          onLoadMoreHistory: () => historyRequests++,
        );

        // Pan far left to reach index 0.
        controller.scrollByPixels(2000.0, plotWidth: 400.0);
        await Future<void>.delayed(Duration.zero);
        expect(historyRequests, 1);

        // Subsequent pans before prepend must not re-fire continuously.
        controller.scrollByPixels(50.0, plotWidth: 400.0);
        await Future<void>.delayed(Duration.zero);
        expect(historyRequests, 1);

        // Prepending older bars re-arms pagination for the new oldest edge.
        final older = _makeSampleCandles(
          20,
          startMs: initial.first.timestampMs - 20 * Timeframe.m5.durationMs,
        );
        controller.prependHistoricalCandles(older);
        controller.scrollByPixels(2000.0, plotWidth: 400.0);
        await Future<void>.delayed(Duration.zero);
        expect(historyRequests, 2);

        controller.dispose();
      },
    );

    test('TickVolumeMode.cumulativeSession derives bar deltas & handles session resets', () {
      final controller = CandleChartController(
        timeframe: Timeframe.m5,
        marketHours: MarketHours.continuous24x7,
      );
      const bucket0 = 1700000100000;

      // First cumulative packet seeds baseline (0 delta so bar volume doesn't spike).
      controller.ingestTradeTick(
        timestampMs: bucket0 + 1000,
        price: 100.0,
        volume: 50000.0,
        volumeMode: TickVolumeMode.cumulativeSession,
        coalesce: false,
      );
      controller.ingestTradeTick(
        timestampMs: bucket0 + 5000,
        price: 102.0,
        volume: 50120.0,
        volumeMode: TickVolumeMode.cumulativeSession,
        coalesce: false,
      );
      controller.ingestTradeTick(
        timestampMs: bucket0 + 9000,
        price: 101.0,
        volume: 50200.0,
        volumeMode: TickVolumeMode.cumulativeSession,
        coalesce: false,
      );
      expect(controller.candles.single.volume, 200.0);

      // Session rollover (exchange volume counter resets to small number).
      controller.ingestTradeTick(
        timestampMs: bucket0 + 305000,
        price: 103.0,
        volume: 35.0,
        volumeMode: TickVolumeMode.cumulativeSession,
        coalesce: false,
      );
      expect(controller.candleCount, 2);
      expect(controller.candles.last.volume, 35.0);

      controller.dispose();
    });

    test('ingestPackedTicks, ingestPackedCandles & bindPackedTickStream handle Float64List buffers with zero JSON/wrappers', () async {
      final controller = CandleChartController(
        timeframe: Timeframe.m5,
        marketHours: MarketHours.continuous24x7,
      );
      var notifications = 0;
      controller.addListener(() => notifications++);

      const b0 = 1700000100000.0;
      const b1 = b0 + 300000.0;
      final packed = Float64List.fromList(<double>[
        b0 + 1000, 100.0, 10.0,
        b0 + 5000, double.nan, 5.0, // invalid row skipped cleanly
        b0 + 8000, 104.5, 15.0,
        b1 + 2000, 105.0, 20.0,
      ]);
      final ingested = controller.ingestPackedTicks(
        packed,
        stride: 3,
        coalesce: false,
      );
      expect(ingested, 3);
      expect(controller.candleCount, 2);
      expect(controller.candles[0].open, 100.0);
      expect(controller.candles[0].high, 104.5);
      expect(controller.candles[0].volume, 25.0);
      expect(controller.candles[1].close, 105.0);
      expect(notifications, 1); // single notification for entire batch

      // Stride-2 quote-only packed buffer (ts, price).
      final quoteCount = controller.ingestPackedTicks(
        Float64List.fromList(<double>[b1 + 4000, 106.0]),
        stride: 2,
        coalesce: false,
      );
      expect(quoteCount, 1);
      expect(controller.candles[1].high, 106.0);
      expect(controller.candles[1].volume, 20.0);

      // Stream<Float64List> binding (e.g., from Isolate TransferableTypedData).
      final streamCtrl = StreamController<Float64List>.broadcast();
      controller.bindPackedTickStream(streamCtrl.stream, coalesce: false);
      streamCtrl.add(Float64List.fromList(<double>[b1 + 9000, 107.0, 5.0]));
      await Future<void>.delayed(Duration.zero);
      expect(controller.candles[1].close, 107.0);
      expect(controller.candles[1].volume, 25.0);

      // Packed OHLCV candles batch.
      const b2 = b1 + 300000.0;
      final candleIngested = controller.ingestPackedCandles(
        Float64List.fromList(<double>[b2, 107.0, 110.0, 106.5, 109.0, 80.0]),
        stride: 6,
        coalesce: false,
      );
      expect(candleIngested, 1);
      expect(controller.candleCount, 3);
      expect(controller.candles.last.close, 109.0);

      controller.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(streamCtrl.hasListener, isFalse);
      await streamCtrl.close();
    });
  });

  group('Theme, Custom Placements, Slots & Gesture Flags', () {
    test(
      'FintechChartTheme supports explicit surface overrides & copyWith',
      () {
        final base = FintechChartTheme.dark();
        expect(base.surfaceBackgroundColor, const Color(0xEE222222));

        final custom = base.copyWith(
          surfaceBackgroundColor: const Color(0xFF102A43),
          surfaceTextColor: const Color(0xFFF0F4F8),
        );
        expect(custom.surfaceBackgroundColor, const Color(0xFF102A43));
        expect(custom.surfaceTextColor, const Color(0xFFF0F4F8));
      },
    );

    testWidgets(
      'FintechCandleChart renders emptyStateBuilder, custom slots, alignment, and gesture flags',
      (WidgetTester tester) async {
        final controller = CandleChartController(
          timeframe: Timeframe.m5,
          config: CandleChartConfig(
            priceFormatter: (double p) => '\$${p.toStringAsFixed(1)}',
          ),
        );
        final indicatorCtrl = IndicatorController(chartController: controller)
          ..addIndicator(IndicatorType.sma);
        var customMenuClicked = false;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 800,
              height: 500,
              child: FintechMultiPaneChart(
                controller: controller,
                indicatorController: indicatorCtrl,
                theme: FintechChartTheme.charcoalDark(),
                inlineOhlcAlignment: Alignment.bottomLeft,
                legendAlignment: Alignment.topRight,
                navPillAlignment: Alignment.topCenter,
                enableWheelZoom: false,
                enableDoubleTapReset: false,
                showCrosshair: false,
                emptyStateBuilder: (BuildContext context) => const Text(
                  'Waiting for stream...',
                  key: ValueKey<String>('empty_chart_msg'),
                ),
                overlayBuilder:
                    (BuildContext context, FintechChartOverlayContext info) {
                      return Align(
                        alignment: Alignment.bottomRight,
                        child: Text(
                          'Bars: ${info.controller.candleCount}',
                          key: const ValueKey<String>('custom_hud_badge'),
                        ),
                      );
                    },
                extraContextMenuItems:
                    (BuildContext context, CandleChartRenderDetails? details) =>
                        <ChartContextMenuItem>[
                          ChartContextMenuItem(
                            label: 'Custom Action',
                            icon: '*',
                            onTap: () => customMenuClicked = true,
                          ),
                        ],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey<String>('empty_chart_msg')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('custom_hud_badge')),
          findsOneWidget,
        );

        // Populating candles hides emptyStateBuilder cleanly.
        controller.setCandles(_makeSampleCandles(40));
        await tester.pump();
        expect(
          find.byKey(const ValueKey<String>('empty_chart_msg')),
          findsNothing,
        );
        expect(find.text('Bars: 40'), findsOneWidget);

        // Custom alignment & flags applied cleanly without layout/paint exceptions.
        expect(tester.takeException(), isNull);

        // Verify extraContextMenuItems renders and triggers on right-click.
        const down = PointerDownEvent(
          position: Offset(200, 200),
          buttons: kSecondaryMouseButton,
          kind: PointerDeviceKind.mouse,
        );
        tester.binding.handlePointerEvent(down);
        tester.binding.handlePointerEvent(
          const PointerUpEvent(
            position: Offset(200, 200),
            kind: PointerDeviceKind.mouse,
          ),
        );
        await tester.pump();

        expect(find.text('Custom Action'), findsOneWidget);
        await tester.tap(find.text('Custom Action'));
        await tester.pump();
        expect(customMenuClicked, isTrue);

        // Wheel zoom disabled flag prevents barSpacing changes on wheel scroll.
        final prevSpacing = controller.barSpacing;
        tester.binding.handlePointerEvent(
          const PointerScrollEvent(
            position: Offset(300, 200),
            scrollDelta: Offset(0, -120),
          ),
        );
        await tester.pump();
        expect(controller.barSpacing, prevSpacing);

        indicatorCtrl.dispose();
        controller.dispose();
      },
    );
  });
}
