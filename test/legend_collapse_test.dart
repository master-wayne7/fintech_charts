import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Rises for 40 bars, then falls hard, so a Supertrend changes side.
List<Candle> _candles() => <Candle>[
  for (var i = 0; i < 80; i++)
    () {
      final close = i < 40 ? 100.0 + i * 2 : 178.0 - (i - 40) * 4;
      return Candle(
        timestampMs: 1700000000000 + i * 60000,
        open: close,
        high: close + 1,
        low: close - 1,
        close: close,
        volume: 100,
      );
    }(),
];

void main() {
  late CandleChartController chart;
  late IndicatorController indicators;

  setUp(() {
    chart = CandleChartController(initialCandles: _candles());
    indicators = IndicatorController(chartController: chart);
  });
  tearDown(() {
    indicators.dispose();
    chart.dispose();
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: IndicatorLegendOverlay(
          indicatorController: indicators,
          theme: FintechChartTheme.dark(),
        ),
      ),
    ),
  );

  final toggle = find.byKey(const ValueKey<String>('legend_collapse'));

  testWidgets('two or more names fold into a count and back', (
    WidgetTester tester,
  ) async {
    final ema = indicators.addIndicator(IndicatorType.ema);
    await pump(tester);
    expect(toggle, findsNothing);

    final sma = indicators.addIndicator(IndicatorType.sma);
    await tester.pump();
    final pill = find.byKey(ValueKey<String>('legend_pill_${ema.id}'));
    expect(pill, findsOneWidget);

    await tester.tap(toggle);
    await tester.pump();
    expect(pill, findsNothing);
    expect(find.text('2'), findsOneWidget);

    // A single one left is shown by name again.
    indicators.removeIndicator(sma.id);
    await tester.pump();
    expect(pill, findsOneWidget);
    expect(toggle, findsNothing);

    indicators.addIndicator(IndicatorType.sma);
    await tester.pump();
    await tester.tap(toggle);
    await tester.pump();
    expect(pill, findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the legend starts folded in a short pane', (
    WidgetTester tester,
  ) async {
    indicators
      ..addIndicator(IndicatorType.ema)
      ..addIndicator(IndicatorType.sma)
      ..addIndicator(IndicatorType.wma);
    Future<void> pumpHeight(double height) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 300,
            height: height,
            child: Align(
              alignment: Alignment.topLeft,
              child: IndicatorLegendOverlay(
                indicatorController: indicators,
                theme: FintechChartTheme.dark(),
              ),
            ),
          ),
        ),
      ),
    );
    await pumpHeight(120);
    expect(find.text('3'), findsOneWidget);
    await pumpHeight(400);
    expect(find.text('3'), findsNothing);

    // A choice made by hand stays.
    await tester.tap(toggle);
    await tester.pump();
    expect(find.text('3'), findsOneWidget);
    await pumpHeight(500);
    expect(find.text('3'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the value shown is from the latest bar', (
    WidgetTester tester,
  ) async {
    final config = indicators.addIndicator(IndicatorType.supertrend);
    await pump(tester);
    final series = indicators.outputFor(config.id)!.series;
    // The rising side ended when the price fell.
    expect(series.first.values.any((v) => v != null), isTrue);
    expect(series.first.values.last, isNull);
    final falling = series[1].values.last!;
    expect(find.text(falling.toStringAsFixed(2)), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a split keeps its panes when it changes direction', (
    WidgetTester tester,
  ) async {
    final second = CandleChartController(initialCandles: _candles());
    addTearDown(second.dispose);
    Future<List<State>> panes(DualChartOrientation orientation) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: FintechDualChart(
            primaryController: chart,
            secondaryController: second,
            orientation: orientation,
          ),
        ),
      );
      return tester.stateList<State>(find.byType(FintechCandleChart)).toList();
    }

    final before = await panes(DualChartOrientation.sideBySide);
    final after = await panes(DualChartOrientation.stacked);
    expect(after, before);
    final charts = find.byType(FintechCandleChart);
    expect(
      tester.getTopLeft(charts.last).dy,
      greaterThan(tester.getTopLeft(charts.first).dy),
    );
    await tester.pumpWidget(const SizedBox());
  });
}
