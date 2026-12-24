import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const int _step = 300000;
const int _start = 1700000100000;

List<Candle> _bars(int from, int to, {int every = 1}) => <Candle>[
  for (var i = from; i < to; i += every)
    Candle(
      timestampMs: _start + i * _step,
      open: 100,
      high: 102,
      low: 99,
      close: 101,
    ),
];

/// Date of the candle at the right edge, in 5-minute steps from the start.
double _edge(CandleChartController c) {
  final i = c.rightBarIndex.floor();
  final t0 = c.displayCandles[i].timestampMs;
  final t1 = c.displayCandles[i + 1].timestampMs;
  return (t0 + (t1 - t0) * (c.rightBarIndex - i) - _start) / _step;
}

void main() {
  late CandleChartController a;
  late CandleChartController b;

  void create({int bFrom = 0, int bEvery = 1, Timeframe tf = Timeframe.m5}) {
    a = CandleChartController(initialCandles: _bars(0, 500));
    b = CandleChartController(
      initialCandles: _bars(bFrom, 500, every: bEvery),
      timeframe: tf,
    );
    addTearDown(a.dispose);
    addTearDown(b.dispose);
  }

  Future<void> pump(
    WidgetTester tester, {
    required bool dual,
    bool linked = true,
  }) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 800,
            height: 500,
            child: dual
                ? FintechDualChart(
                    primaryController: a,
                    secondaryController: b,
                    syncMode: linked
                        ? DualChartSyncMode.fullViewport
                        : DualChartSyncMode.crosshairOnly,
                  )
                : FintechMultiChartGrid(
                    preset: ChartGridPreset.cols2,
                    syncViewport: linked,
                    panes: <ChartGridPaneData>[
                      ChartGridPaneData(id: 'a', controller: a),
                      ChartGridPaneData(id: 'b', controller: b),
                    ],
                  ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  for (final dual in <bool>[false, true]) {
    group(dual ? 'FintechDualChart' : 'FintechMultiChartGrid', () {
      testWidgets('dragging aligns dates despite different history', (
        WidgetTester tester,
      ) async {
        create(bFrom: 200);
        await pump(tester, dual: dual);
        await tester.dragFrom(const Offset(100, 300), const Offset(200, 0));
        await tester.pump(const Duration(seconds: 3));
        expect(_edge(a), lessThan(499));
        expect(_edge(b), closeTo(_edge(a), 1e-3));

        // And in the other direction.
        b.scrollByPixels(300);
        await tester.pump();
        expect(_edge(a), closeTo(_edge(b), 1e-3));
      });

      testWidgets('aligns dates across timeframes', (
        WidgetTester tester,
      ) async {
        create(bEvery: 3, tf: Timeframe.m15);
        await pump(tester, dual: dual);
        a.scrollByPixels(1500);
        await tester.pump();
        expect(_edge(b), closeTo(_edge(a), 1e-3));
      });

      testWidgets('panes move independently until linked, then align', (
        WidgetTester tester,
      ) async {
        create(bFrom: 200);
        await pump(tester, dual: dual, linked: false);
        final before = b.rightBarIndex;
        a.scrollByPixels(1000);
        await tester.pump();
        expect(b.rightBarIndex, before);

        await pump(tester, dual: dual);
        expect(_edge(b), closeTo(_edge(a), 1e-3));
      });

      testWidgets('ticks and loaded history never steer other panes', (
        WidgetTester tester,
      ) async {
        create(bFrom: 400);
        await pump(tester, dual: dual);
        // Scroll to a date older than anything loaded in b.
        a.setViewportPosition(rightBarIndex: 100);
        await tester.pump();
        expect(b.rightBarIndex, 1.0);

        b.appendOrUpdateLiveCandle(b.latestCandle!.copyWith(close: 101.5));
        b.appendOrUpdateLiveCandle(_bars(500, 501).single);
        b.prependHistoricalCandles(_bars(350, 400));
        await tester.pump();
        expect(a.rightBarIndex, 100);
      });
    });
  }

  testWidgets('whitespace after the last bar carries over', (
    WidgetTester tester,
  ) async {
    create(bFrom: 200);
    a.updateMarketHours(const MarketHours());
    await pump(tester, dual: false);
    a.setViewportPosition(rightBarIndex: 506);
    await tester.pump();
    expect(b.rightBarIndex, closeTo(306, 1e-6));
  });
}
