import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _sampleCandles(int count) {
  const start = 1700000000000;
  return List<Candle>.generate(count, (i) {
    final open = 100.0 + i * 0.5;
    final close = open + (i.isEven ? 2.0 : -1.0);
    return Candle(
      timestampMs: start + i * Timeframe.m5.durationMs,
      open: open,
      high: (open > close ? open : close) + 2.0,
      low: (open < close ? open : close) - 2.0,
      close: close,
      volume: 1000.0 + i * 100.0,
    );
  });
}

void main() {
  group('Stage 4 Drawing Math Engines', () {
    test('FibonacciMath computes retracement and 3-point extension prices', () {
      final ret = FibonacciMath.computeRetracement(
        startPrice: 100.0,
        endPrice: 200.0,
      );
      final lvl50 = ret.firstWhere((l) => (l.ratio - 0.5).abs() < 1e-6);
      final lvl618 = ret.firstWhere((l) => (l.ratio - 0.618).abs() < 1e-6);
      expect(lvl50.price, closeTo(150.0, 1e-6));
      expect(lvl618.price, closeTo(138.2, 1e-6));

      final ext = FibonacciMath.computeExtension(
        p0: 100.0,
        p1: 150.0,
        p2: 125.0,
      );
      final ext100 = ext.firstWhere((l) => (l.ratio - 1.0).abs() < 1e-6);
      final ext1618 = ext.firstWhere((l) => (l.ratio - 1.618).abs() < 1e-6);
      expect(ext100.price, closeTo(175.0, 1e-6));
      expect(ext1618.price, closeTo(205.9, 1e-6));
    });

    test('ElliotWaveMath formats wave labels per degree', () {
      final inter = ElliotWaveMath.labelsFor(
        toolName: DrawingType.elliotImpulse.name,
        degree: ElliotWaveDegree.intermediate,
      );
      expect(inter, <String>['', '(1)', '(2)', '(3)', '(4)', '(5)']);

      final sub = ElliotWaveMath.labelsFor(
        toolName: DrawingType.elliotCorrection.name,
        degree: ElliotWaveDegree.subminuette,
      );
      expect(sub, <String>['', 'a', 'b', 'c']);
    });

    test('RangeMetrics & LongShortMetrics compute bars, volume, and R:R', () {
      final candles = _sampleCandles(20);
      final range = RangeMetrics.compute(
        t1Ms: candles[2].timestampMs,
        p1: 100.0,
        t2Ms: candles[5].timestampMs,
        p2: 120.0,
        candles: candles,
        timeframeMs: Timeframe.m5.durationMs,
      );
      expect(range.priceDelta, closeTo(20.0, 1e-6));
      expect(range.percentChange, closeTo(20.0, 1e-6));
      expect(range.barCount, 3);
      expect(range.volumeSum, closeTo(1200 + 1300 + 1400 + 1500, 1e-6));
      expect(range.formatDuration(), '15m');

      final longPos = LongShortMetrics.compute(
        isLong: true,
        entryPrice: 100.0,
        endPrice: 120.0,
        explicitStopPrice: 90.0,
      );
      expect(longPos.riskRewardRatio, closeTo(2.0, 1e-6));
      expect(longPos.targetPercent, closeTo(20.0, 1e-6));
      expect(longPos.stopPercent, closeTo(10.0, 1e-6));

      final shortPos = LongShortMetrics.compute(
        isLong: false,
        entryPrice: 100.0,
        endPrice: 80.0,
        explicitStopPrice: 105.0,
      );
      expect(shortPos.riskRewardRatio, closeTo(4.0, 1e-6));
    });

    test(
      'AnchoredVwapMath computes cumulative VWAP and standard deviation bands',
      () {
        const c1 = Candle(
          timestampMs: 1000,
          open: 10,
          high: 12,
          low: 9,
          close: 12,
          volume: 100,
        ); // hlc3 = 11.0
        const c2 = Candle(
          timestampMs: 2000,
          open: 12,
          high: 16,
          low: 11,
          close: 15,
          volume: 300,
        ); // hlc3 = 14.0

        final res = AnchoredVwapMath.compute(
          candles: const <Candle>[c1, c2],
          anchorTimestampMs: 1000,
        );
        expect(res.length, 2);
        expect(res[0].vwap, closeTo(11.0, 1e-6));
        expect(res[0].stdDev, closeTo(0.0, 1e-6));

        // (11*100 + 14*300) / 400 = 5300 / 400 = 13.25
        expect(res[1].vwap, closeTo(13.25, 1e-6));
        expect(res[1].stdDev, greaterThan(0.0));
        expect(res[1].upper1, greaterThan(res[1].vwap));
        expect(res[1].lower1, lessThan(res[1].vwap));
      },
    );
  });

  group('All 37 DrawingTypes Paint & Settings Panel', () {
    testWidgets(
      'renders all 37 drawing tools and updates via DrawingSettingsPanel',
      (WidgetTester tester) async {
        final candles = _sampleCandles(40);
        final chartCtrl = CandleChartController(initialCandles: candles);
        final drawCtrl = ChartDrawController();

        DrawingAnchorPoint anchorAt(int idx, double offsetPrice) {
          final c = candles[idx.clamp(0, candles.length - 1)];
          return DrawingAnchorPoint(
            timestampMs: c.timestampMs,
            price: c.close + offsetPrice,
          );
        }

        for (final type in DrawingType.values) {
          if (type.isCursorTool) continue;
          final strategy = DrawingStepStrategyRegistry.strategyFor(type)!;
          final count = strategy.requiredPointCount ?? 4;
          final anchors = List<DrawingAnchorPoint>.generate(
            count,
            (i) => anchorAt(10 + i * 3, (i.isEven ? 2.0 : -2.0) * (i + 1)),
          );
          drawCtrl.addDrawing(
            ChartDrawingData(
              id: 'tool_${type.name}',
              type: type,
              anchors: anchors,
              text: type == DrawingType.text ? 'Support' : '',
              properties: type == DrawingType.trendline
                  ? const <String, dynamic>{'showStats': true}
                  : const <String, dynamic>{},
            ),
            select: false,
          );
        }

        // Select the trendline to exercise DrawingSettingsPanel.
        drawCtrl.selectDrawing('tool_trendline');

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 600,
                height: 420,
                child: Column(
                  children: <Widget>[
                    DrawingSettingsPanel(drawController: drawCtrl),
                    Expanded(
                      child: FintechCandleChart(
                        controller: chartCtrl,
                        drawController: drawCtrl,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(drawCtrl.length, 35); // 37 tools minus 2 cursors
        expect(find.text('Trendline'), findsOneWidget);

        // Change stroke width to 3.5px and line style to dashed via panel.
        await tester.tap(find.byKey(const ValueKey<String>('stroke_3.5')));
        await tester.pump();
        expect(drawCtrl.selectedDrawing!.style.strokeWidth, 3.5);

        await tester.tap(find.byKey(const ValueKey<String>('style_dashed')));
        await tester.pump();
        expect(
          drawCtrl.selectedDrawing!.style.lineStyle,
          ChartDrawLineStyle.dashed,
        );

        // Duplicate selected drawing via panel.
        await tester.tap(
          find.byKey(const ValueKey<String>('drawing_duplicate')),
        );
        await tester.pump();
        expect(drawCtrl.length, 36);

        // Delete duplicated drawing via panel.
        await tester.tap(find.byKey(const ValueKey<String>('drawing_delete')));
        await tester.pump();
        expect(drawCtrl.length, 35);

        drawCtrl.dispose();
        chartCtrl.dispose();
      },
    );

    testWidgets(
      'ChartDrawingToolbar works safely even without an Overlay ancestor',
      (WidgetTester tester) async {
        final drawCtrl = ChartDrawController();
        final builderCtrl = ChartDrawingBuilderController(
          drawController: drawCtrl,
        );

        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            builder: (BuildContext context, _) => Center(
              child: ChartDrawingToolbar(
                drawController: drawCtrl,
                builderController: builderCtrl,
              ),
            ),
          ),
        );

        await tester.tap(find.bySemanticsLabel(DrawingToolGroup.lines.label));
        await tester.pump();
        expect(builderCtrl.activeTool.group, DrawingToolGroup.lines);

        await tester.tap(find.byKey(const ValueKey<String>('toolbar_magnet')));
        await tester.pump();
        expect(builderCtrl.magnetMode, isNot(ChartMagnetMode.off));

        builderCtrl.dispose();
        drawCtrl.dispose();
      },
    );
  });
}
