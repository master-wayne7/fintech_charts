import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('toolbar ignores indicator ticks but follows indicator count', (
    WidgetTester tester,
  ) async {
    final draw = ChartDrawController();
    final builder = ChartDrawingBuilderController(drawController: draw);
    final chart = CandleChartController();
    final indicators = IndicatorController(chartController: chart);
    Candle bar(int i, double close) => Candle(
      timestampMs: 1767225600000 + i * 60000,
      open: 100,
      high: 120,
      low: 80,
      close: close,
      volume: 1,
    );
    final candles = <Candle>[
      for (var i = 0; i < 50; i++) bar(i, 100.0 + i % 5),
    ];
    chart.setCandles(candles);
    indicators.addIndicator(IndicatorType.ema);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Overlay(
          initialEntries: <OverlayEntry>[
            OverlayEntry(
              builder: (_) => Align(
                alignment: Alignment.topLeft,
                child: ChartDrawingToolbar(
                  drawController: draw,
                  builderController: builder,
                  indicatorController: indicators,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('toolbar_clear')));
    await tester.pumpAndSettle();
    expect(find.text('Remove indicators (1)'), findsOneWidget);

    final names = <String>[];
    var rebuilds = 0;
    var notifications = 0;
    indicators.addListener(() => notifications++);
    debugOnRebuildDirtyWidget = (Element e, _) {
      rebuilds++;
      names.add('${e.widget.runtimeType}');
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    for (var i = 0; i < 5; i++) {
      chart.appendOrUpdateLiveCandle(bar(49, 101.0 + i));
      await tester.pump();
    }
    debugOnRebuildDirtyWidget = null;
    expect(notifications, greaterThan(0));
    expect(rebuilds, 0, reason: names.join(', '));

    indicators.addIndicator(IndicatorType.sma);
    await tester.pump();
    await tester.pump();
    expect(find.text('Remove indicators (2)'), findsOneWidget);
  });

  testWidgets('multi-pane chart rebuilds for sub-chart changes, not ticks', (
    WidgetTester tester,
  ) async {
    final chart = CandleChartController();
    final indicators = IndicatorController(chartController: chart);
    Candle bar(int i, double close) => Candle(
      timestampMs: 1767225600000 + i * 60000,
      open: 100,
      high: 120,
      low: 80,
      close: close,
      volume: 1,
    );
    chart.setCandles(<Candle>[for (var i = 0; i < 50; i++) bar(i, 100)]);
    final rsi = indicators.addIndicator(IndicatorType.rsi);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FintechMultiPaneChart(
          controller: chart,
          indicatorController: indicators,
        ),
      ),
    );
    await tester.pump();

    final rebuilt = <Type>[];
    debugOnRebuildDirtyWidget = (Element e, _) =>
        rebuilt.add(e.widget.runtimeType);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    for (var i = 0; i < 5; i++) {
      chart.appendOrUpdateLiveCandle(bar(49, 101.0 + i));
      await tester.pump();
    }
    debugOnRebuildDirtyWidget = null;
    expect(rebuilt, isNotEmpty);
    expect(rebuilt, isNot(contains(FintechCandleChart)));

    Finder pane(String id) => find.byKey(ValueKey<String>('subpane_$id'));
    indicators.resizeSubChart(rsi.id, 150);
    await tester.pump();
    expect(tester.getSize(pane(rsi.id)).height, 150);
    final macd = indicators.addIndicator(IndicatorType.macd);
    await tester.pump();
    expect(pane(macd.id), findsOneWidget);
    indicators.removeIndicator(rsi.id);
    await tester.pump();
    expect(pane(rsi.id), findsNothing);
  });

  testWidgets('builder slots and axis sizes stay current without indicators', (
    WidgetTester tester,
  ) async {
    final chart = CandleChartController();
    Candle bar(int i) => Candle(
      timestampMs: 1767225600000 + i * 60000,
      open: 100,
      high: 120,
      low: 80,
      close: 100,
      volume: 1,
    );
    chart.setCandles(<Candle>[for (var i = 0; i < 50; i++) bar(i)]);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FintechCandleChart(
          controller: chart,
          showInlineOhlc: true,
          inlineOhlcBuilder: (_, controller, _, _) =>
              Text('ohlc ${controller.candleCount}'),
          overlayBuilder: (_, info) => Align(
            alignment: Alignment.bottomRight,
            child: Text('bars ${info.controller.candleCount}'),
          ),
        ),
      ),
    );
    chart.appendOrUpdateLiveCandle(bar(50));
    await tester.pump();
    expect(find.text('ohlc 51'), findsOneWidget);
    expect(find.text('bars 51'), findsOneWidget);

    final before = tester.getRect(find.text('bars 51')).right;
    chart.updateConfig(
      chart.config.copyWith(yAxisWidth: chart.config.yAxisWidth + 30),
    );
    await tester.pump();
    expect(tester.getRect(find.text('bars 51')).right, before - 30);
  });
}
