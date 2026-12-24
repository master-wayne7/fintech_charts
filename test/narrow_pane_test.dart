import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('legend and zoom pill stay usable in a narrow pane', (
    WidgetTester tester,
  ) async {
    final chart = CandleChartController(
      initialCandles: List<Candle>.generate(
        60,
        (int i) => Candle(
          timestampMs: 1700000100000 + i * Timeframe.m5.durationMs,
          open: 25000,
          high: 25010,
          low: 24990,
          close: 25005,
        ),
      ),
    );
    final indicators = IndicatorController(chartController: chart);
    addTearDown(chart.dispose);
    addTearDown(indicators.dispose);
    final ema = indicators.addIndicator(IndicatorType.ema);
    final hide = find.byKey(ValueKey<String>('legend_hide_${ema.id}'));
    final remove = find.byKey(ValueKey<String>('legend_remove_${ema.id}'));

    Future<void> pump(double width) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              height: 300,
              child: FintechCandleChart(
                controller: chart,
                indicatorController: indicators,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(790, 590));
    addTearDown(mouse.removePointer);

    // Wide: the title and the hover controls share one line.
    await pump(700);
    await mouse.moveTo(const Offset(20, 16));
    await tester.pump();
    final title = find.descendant(
      of: find.byType(IndicatorLegendOverlay),
      matching: find.byType(Text),
    );
    expect(
      tester.getCenter(remove).dy,
      closeTo(tester.getCenter(title.first).dy, 2),
    );

    // Narrow: everything wraps inside the plot, and nothing overflows.
    await mouse.moveTo(const Offset(790, 590));
    await pump(150);
    await mouse.moveTo(const Offset(20, 16));
    await tester.pump();
    await tester.pump();
    final plotRight = 150 - chart.config.yAxisWidth;
    for (final f in <Finder>[hide, remove]) {
      expect(tester.getRect(f).right, lessThanOrEqualTo(plotRight));
    }
    await tester.tap(remove);
    await tester.pump();
    expect(indicators.configs, isEmpty);

    // The zoom pill appears while the pointer is over the plot.
    await mouse.moveTo(const Offset(20, 150));
    await tester.pump();
    await tester.pump();
    final pill = tester.getRect(
      find.byKey(const ValueKey<String>('nav_scroll_right')),
    );
    expect(pill.right, lessThanOrEqualTo(plotRight));
    final spacing = chart.barSpacing;
    await tester.tap(find.byKey(const ValueKey<String>('nav_zoom_in')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(chart.barSpacing, greaterThan(spacing));
  });

  testWidgets('sub-charts leave room for the main chart in a short pane', (
    WidgetTester tester,
  ) async {
    final chart = CandleChartController(
      initialCandles: List<Candle>.generate(
        60,
        (int i) => Candle(
          timestampMs: 1700000100000 + i * Timeframe.m5.durationMs,
          open: 25000,
          high: 25010,
          low: 24990,
          close: 25005,
        ),
      ),
    );
    final indicators = IndicatorController(chartController: chart);
    addTearDown(chart.dispose);
    addTearDown(indicators.dispose);

    // Heights of the main chart and the first sub-chart.
    Future<(double, double)> heights(double pane) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 360,
              height: pane,
              child: FintechMultiPaneChart(
                controller: chart,
                indicatorController: indicators,
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      return (
        tester.getSize(find.byType(FintechCandleChart)).height,
        tester.getSize(find.byType(SubChartIndicatorPane).first).height,
      );
    }

    indicators
      ..addIndicator(IndicatorType.rsi)
      ..addIndicator(IndicatorType.macd);
    // Enough room: the heights that were asked for.
    expect(await heights(600), (360.0, 110.0));
    final (main, sub) = await heights(300);
    expect(main, closeTo(135, 0.01));
    expect(sub, inInclusiveRange(60, 110));

    // Used to overflow.
    for (var i = 0; i < 8; i++) {
      indicators.addIndicator(IndicatorType.rsi);
    }
    expect((await heights(300)).$1, closeTo(135, 0.01));
  });
}
