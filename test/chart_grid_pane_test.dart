import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('grid panes pass their options to both kinds of chart', (
    WidgetTester tester,
  ) async {
    final ordered = <String>[];
    final activated = <String>[];
    final panes = <ChartGridPaneData>[];
    for (final id in <String>['plain', 'multi']) {
      final chart = CandleChartController(
        initialCandles: <Candle>[
          for (var i = 0; i < 100; i++)
            Candle(
              timestampMs: 1700000100000 + i * 300000,
              open: 100,
              high: 102,
              low: 99,
              close: 101,
            ),
        ],
      );
      final crosshair = CrossHairController();
      final compare = CompareSymbolController();
      final indicators = id == 'multi'
          ? IndicatorController(chartController: chart)
          : null;
      addTearDown(() {
        indicators?.dispose();
        crosshair.dispose();
        compare.dispose();
        chart.dispose();
      });
      panes.add(
        ChartGridPaneData(
          id: id,
          controller: chart,
          symbolLabel: id,
          indicatorController: indicators,
          crossHairController: crosshair,
          compareController: compare,
          enableTapAndTrade: true,
          onQuickOrderRequested: (double price, TradeSide side) =>
              ordered.add(id),
          onCreateAlertAtPrice: (double price) {},
        ),
      );
    }
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FintechMultiChartGrid(
          preset: ChartGridPreset.cols2,
          panes: panes,
          showDrawingStepBanner: false,
          onActivePaneChanged: activated.add,
        ),
      ),
    );

    final charts = find.byType(FintechCandleChart);
    expect(charts, findsNWidgets(2));
    for (final (i, pane) in panes.indexed) {
      final chart = tester.widget<FintechCandleChart>(charts.at(i));
      expect(chart.crossHairController, same(pane.crossHairController));
      expect(chart.compareController, same(pane.compareController));
      expect(chart.enableTapAndTrade, isTrue);
      expect(chart.onCreateAlertAtPrice, isNotNull);
      expect(chart.showDrawingStepBanner, isFalse);
      expect(
        tester.getRect(find.byType(ChartInlineOhlc).at(i)).right,
        lessThanOrEqualTo(
          tester
              .getRect(find.byKey(ValueKey<String>('grid_max_${pane.id}')))
              .left,
        ),
      );
      await tester.tap(charts.at(i));
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(ordered, <String>['plain', 'multi']);
    // The first pane is active from the start.
    expect(activated.last, 'multi');
  });
}
