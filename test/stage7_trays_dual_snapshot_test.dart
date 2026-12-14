import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _makeMinuteCandles({int count = 30}) {
  // 09:15 IST = 03:45 UTC
  final startMs = DateTime.utc(2025, 1, 2, 3, 45).millisecondsSinceEpoch;
  return List<Candle>.generate(count, (int i) {
    final open = 200.0 + i * 0.5;
    return Candle(
      timestampMs: startMs + i * Timeframe.m1.durationMs,
      open: open,
      high: open + 2.0,
      low: open - 1.5,
      close: open + (i.isEven ? 1.0 : -0.5),
      volume: 100.0 + i * 10.0,
    );
  });
}

void main() {
  group('Custom Timeframes & CandleResampler', () {
    test('Timeframe.tryParse parses standard & custom intervals', () {
      expect(
        Timeframe.tryParse('7m'),
        const Timeframe(7, TimeframeUnit.minute),
      );
      expect(Timeframe.tryParse('2h'), const Timeframe(2, TimeframeUnit.hour));
      expect(
        Timeframe.tryParse('15s'),
        const Timeframe(15, TimeframeUnit.second),
      );
      expect(Timeframe.tryParse('1D'), Timeframe.d1);
      expect(Timeframe.tryParse('3W'), const Timeframe(3, TimeframeUnit.week));
      expect(Timeframe.tryParse('1M'), const Timeframe(1, TimeframeUnit.month));

      expect(Timeframe.tryParse(''), isNull);
      expect(Timeframe.tryParse('0m'), isNull);
      expect(Timeframe.tryParse('abc'), isNull);
    });

    test(
      'CandleResampler aggregates 1m bars into custom 7m NSE session buckets',
      () {
        final source = _makeMinuteCandles(count: 14);
        final resampled = CandleResampler.resample(
          source,
          const Timeframe(7, TimeframeUnit.minute),
          marketHours: const MarketHours(),
        );

        expect(resampled.length, 2);
        // First 7m bar covers source[0..6]
        expect(resampled[0].timestampMs, source[0].timestampMs);
        expect(resampled[0].open, closeTo(source[0].open, 1e-9));
        expect(resampled[0].close, closeTo(source[6].close, 1e-9));
        expect(
          resampled[0].volume,
          closeTo(
            source
                .sublist(0, 7)
                .fold<double>(0, (double s, Candle c) => s + c.volume),
            1e-9,
          ),
        );
        // Second 7m bar covers source[7..13]
        expect(resampled[1].timestampMs, source[7].timestampMs);
        expect(resampled[1].open, closeTo(source[7].open, 1e-9));
        expect(resampled[1].close, closeTo(source[13].close, 1e-9));
      },
    );
  });

  group('CanvasSettingsPanel, Watermark & Trays', () {
    testWidgets(
      'CanvasSettingsPanel toggles watermark, grid, scale, chart style, and whitespace',
      (WidgetTester tester) async {
        final ctrl = CandleChartController(
          initialCandles: _makeMinuteCandles(count: 30),
          timeframe: Timeframe.m5,
        );

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 900,
              height: 540,
              child: Row(
                children: <Widget>[
                  CanvasSettingsPanel(
                    controller: ctrl,
                    defaultWatermarkText: 'NIFTY 50',
                  ),
                  Expanded(
                    child: FintechCandleChart(
                      controller: ctrl,
                      symbolLabel: 'NIFTY 50',
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(
          find.byKey(const ValueKey<String>('chart_type_hollowCandle')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('toggle_log_scale')),
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('toggle_h_grid')),
        );
        await tester.tap(find.byKey(const ValueKey<String>('toggle_h_grid')));
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('toggle_watermark')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('toggle_watermark')),
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('whitespace_inc')),
        );
        await tester.tap(find.byKey(const ValueKey<String>('whitespace_inc')));
        await tester.pump();

        expect(ctrl.chartType, CandleChartType.hollowCandle);
        expect(ctrl.isLogScale, isTrue);
        expect(ctrl.config.showHorizontalGrid, isFalse);
        expect(ctrl.config.showWatermark, isTrue);
        expect(ctrl.config.watermarkText, 'NIFTY 50');
        expect(ctrl.config.defaultRightWhitespaceBars, closeTo(6.0, 1e-9));

        ctrl.dispose();
      },
    );

    testWidgets(
      'ChartTopTray creates custom timeframe and ChartBottomTray navigates viewport',
      (WidgetTester tester) async {
        final ctrl = CandleChartController(
          initialCandles: _makeMinuteCandles(count: 40),
          timeframe: Timeframe.m5,
        );
        Timeframe? notifiedTf;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 900,
              height: 560,
              child: Column(
                children: <Widget>[
                  ChartTopTray(
                    controller: ctrl,
                    symbolLabel: 'RELIANCE',
                    onTimeframeSelected: (Timeframe tf) => notifiedTf = tf,
                  ),
                  Expanded(child: FintechCandleChart(controller: ctrl)),
                  ChartBottomTray(controller: ctrl),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        // Open custom TF creator and bump 7 -> 8 minutes, then Apply.
        await tester.tap(
          find.byKey(const ValueKey<String>('tf_custom_toggle')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey<String>('custom_tf_inc')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey<String>('custom_tf_apply')));
        await tester.pump();

        expect(ctrl.timeframe, const Timeframe(8, TimeframeUnit.minute));
        expect(notifiedTf, const Timeframe(8, TimeframeUnit.minute));

        // Bottom tray Zoom + increases barSpacing.
        final initialSpacing = ctrl.barSpacing;
        await tester.tap(find.byKey(const ValueKey<String>('bottom_zoom_in')));
        await tester.pump();
        expect(ctrl.barSpacing, greaterThan(initialSpacing));

        // Scroll away then tap Latest.
        ctrl.scrollByPixels(80, plotWidth: 600);
        final scrolledRight = ctrl.rightBarIndex;
        await tester.tap(find.byKey(const ValueKey<String>('bottom_latest')));
        await tester.pump();
        expect(ctrl.rightBarIndex, greaterThan(scrolledRight));

        ctrl.dispose();
      },
    );
  });

  group('FintechDualChart & ChartSnapshotExporter', () {
    testWidgets(
      'FintechDualChart synchronizes zoom & scroll across both panes',
      (WidgetTester tester) async {
        final primary = CandleChartController(
          initialCandles: _makeMinuteCandles(count: 50),
          timeframe: Timeframe.m1,
        );
        final secondary = CandleChartController(
          initialCandles: _makeMinuteCandles(count: 50),
          timeframe: Timeframe.m1,
        );

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 1000,
              height: 520,
              child: FintechDualChart(
                primaryController: primary,
                secondaryController: secondary,
                primarySymbolLabel: 'NIFTY (1m)',
                secondarySymbolLabel: 'BANKNIFTY (1m)',
                orientation: DualChartOrientation.sideBySide,
                syncMode: DualChartSyncMode.fullViewport,
              ),
            ),
          ),
        );
        await tester.pump();

        primary.zoomX(1.3, plotRect: const Rect.fromLTWH(0, 0, 450, 480));
        primary.scrollByPixels(40, plotWidth: 450);
        await tester.pump();

        expect(secondary.barSpacing, closeTo(primary.barSpacing, 1e-4));
        expect(secondary.rightBarIndex, closeTo(primary.rightBarIndex, 1e-4));

        primary.dispose();
        secondary.dispose();
      },
    );

    testWidgets(
      'ChartSnapshotExporter exports valid PNG bytes offscreen and from boundary',
      (WidgetTester tester) async {
        final candles = _makeMinuteCandles(count: 30);
        final drawings = <ChartDrawingData>[
          ChartDrawingData(
            id: 'trend-snap',
            type: DrawingType.trendline,
            anchors: <DrawingAnchorPoint>[
              DrawingAnchorPoint(
                timestampMs: candles[5].timestampMs,
                price: candles[5].close,
              ),
              DrawingAnchorPoint(
                timestampMs: candles[25].timestampMs,
                price: candles[25].close,
              ),
            ],
            style: const DrawingStyle(color: Color(0xFF38BDF8)),
          ),
        ];

        final boundaryKey = GlobalKey();
        final chartCtrl = CandleChartController(
          initialCandles: candles,
          timeframe: Timeframe.m1,
          config: const CandleChartConfig(
            showWatermark: true,
            watermarkText: 'SNAPSHOT',
          ),
        );
        final indCtrl = IndicatorController(chartController: chartCtrl)
          ..addIndicator(IndicatorType.sma);

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 640,
                height: 360,
                child: RepaintBoundary(
                  key: boundaryKey,
                  child: FintechCandleChart(
                    controller: chartCtrl,
                    enableGestures: false,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.runAsync(() async {
          final boundaryBytes = await ChartSnapshotExporter.captureBoundaryPng(
            boundaryKey,
            pixelRatio: 1.0,
          );
          expect(boundaryBytes, isNotNull);
          expect(boundaryBytes!.length, greaterThan(100));
          // PNG magic bytes: 89 50 4E 47
          expect(boundaryBytes.sublist(0, 4), <int>[0x89, 0x50, 0x4E, 0x47]);

          final offscreenBytes = await ChartSnapshotExporter.renderOffscreenPng(
            candles: candles,
            timeframe: Timeframe.m1,
            config: const CandleChartConfig(
              showWatermark: true,
              watermarkText: 'NIFTY',
              watermarkSecondaryText: '1m',
            ),
            size: const Size(640, 360),
            pixelRatio: 1.0,
            indicatorController: indCtrl,
            drawings: drawings,
          );
          expect(offscreenBytes.length, greaterThan(100));
          expect(offscreenBytes.sublist(0, 4), <int>[0x89, 0x50, 0x4E, 0x47]);
        });

        indCtrl.dispose();
        chartCtrl.dispose();
      },
    );
  });
}
