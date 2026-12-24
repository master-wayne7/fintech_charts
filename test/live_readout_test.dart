import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Candle _bar(int i, double close) => Candle(
  timestampMs: 1767225600000 + i * 60000,
  open: 100,
  high: 200,
  low: 50,
  close: close,
  volume: 1,
);

CandleChartController _chart() => CandleChartController(
  initialCandles: <Candle>[for (var i = 0; i < 50; i++) _bar(i, 100)],
  timeframe: Timeframe.m1,
);

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 700, height: 500, child: child),
  ),
);

Finder _shows(String text) => find.textContaining(text, findRichText: true);

void main() {
  const frame = Duration(milliseconds: 10);

  testWidgets('OHLC text follows live ticks ten times a second', (
    WidgetTester tester,
  ) async {
    final chart = _chart();
    final cross = CrossHairController();
    addTearDown(chart.dispose);
    addTearDown(cross.dispose);
    await tester.pumpWidget(
      _host(
        ChartInlineOhlc(
          chartController: chart,
          crossHairController: cross,
          theme: FintechChartTheme.dark(),
        ),
      ),
    );

    // The first change shows at once, and later ones wait.
    chart.appendOrUpdateLiveCandle(_bar(49, 101));
    await tester.pump();
    expect(_shows('C:101.00'), findsOneWidget);
    chart.appendOrUpdateLiveCandle(_bar(49, 102));
    await tester.pump(frame);
    chart.appendOrUpdateLiveCandle(_bar(49, 103));
    await tester.pump(frame);
    expect(_shows('C:101.00'), findsOneWidget);

    // The last value is shown even though no further tick arrives.
    await tester.pump(const Duration(milliseconds: 100));
    expect(_shows('C:103.00'), findsOneWidget);

    // A new bar does not wait.
    chart.appendOrUpdateLiveCandle(_bar(49, 104));
    await tester.pump(frame);
    chart.appendOrUpdateLiveCandle(_bar(50, 105));
    await tester.pump(frame);
    expect(_shows('C:105.00'), findsOneWidget);

    var rebuilds = 0;
    debugOnRebuildDirtyWidget = (Element e, _) {
      if (e.widget is ChartInlineOhlc) rebuilds++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    for (var i = 0; i < 100; i++) {
      chart.appendOrUpdateLiveCandle(_bar(50, 110.0 + i % 7));
      await tester.pump(frame);
    }
    debugOnRebuildDirtyWidget = null;
    expect(rebuilds, inInclusiveRange(8, 11));
  });

  testWidgets('OHLC text follows the crosshair without delay', (
    WidgetTester tester,
  ) async {
    final chart = CandleChartController(
      initialCandles: <Candle>[for (var i = 0; i < 50; i++) _bar(i, 100.0 + i)],
      timeframe: Timeframe.m1,
    );
    final cross = CrossHairController();
    addTearDown(chart.dispose);
    addTearDown(cross.dispose);
    await tester.pumpWidget(
      _host(
        FintechCandleChart(
          controller: chart,
          crossHairController: cross,
          showInlineOhlc: true,
        ),
      ),
    );
    final box = tester.getRect(find.byType(FintechCandleChart));
    final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer(location: box.topLeft);
    addTearDown(mouse.removePointer);

    final seen = <double>{};
    for (var x = 200.0; x < 500; x += 40) {
      chart.appendOrUpdateLiveCandle(_bar(49, 150 + x / 100));
      await mouse.moveTo(box.topLeft + Offset(x, 200));
      await tester.pump(frame);
      final hovered = cross.state.snappedCandle!.close;
      expect(_shows('C:${hovered.toStringAsFixed(2)}'), findsOneWidget);
      seen.add(hovered);
    }
    expect(seen.length, greaterThan(3));
  });

  testWidgets('legend values wait, but legend changes do not', (
    WidgetTester tester,
  ) async {
    final chart = _chart();
    final indicators = IndicatorController(chartController: chart);
    addTearDown(chart.dispose);
    addTearDown(indicators.dispose);
    final ema = indicators.addIndicator(IndicatorType.ema);
    final rsi = indicators.addIndicator(IndicatorType.rsi);
    await tester.pumpWidget(
      _host(
        FintechMultiPaneChart(
          controller: chart,
          indicatorController: indicators,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    String value(String id) {
      final v = indicators
          .outputFor(id)!
          .series
          .first
          .values
          .lastWhere((v) => v != null)!;
      return v.toStringAsFixed(2);
    }

    chart.appendOrUpdateLiveCandle(_bar(49, 130));
    await tester.pump(frame);
    final emaBefore = value(ema.id);
    final rsiBefore = value(rsi.id);
    expect(find.text(emaBefore), findsOneWidget);
    expect(find.text(rsiBefore), findsOneWidget);

    chart.appendOrUpdateLiveCandle(_bar(49, 60));
    await tester.pump(frame);
    expect(value(ema.id), isNot(emaBefore));
    expect(value(rsi.id), isNot(rsiBefore));
    expect(find.text(emaBefore), findsOneWidget);
    expect(find.text(rsiBefore), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(value(ema.id)), findsOneWidget);
    expect(find.text(value(rsi.id)), findsOneWidget);

    // Adding and removing indicators right after a tick shows at once.
    chart.appendOrUpdateLiveCandle(_bar(49, 90));
    await tester.pump(frame);
    chart.appendOrUpdateLiveCandle(_bar(49, 91));
    final vwap = indicators.addIndicator(IndicatorType.vwap);
    await tester.pump(frame);
    final pill = find.byKey(ValueKey<String>('legend_pill_${vwap.id}'));
    expect(pill, findsOneWidget);
    indicators.removeIndicator(vwap.id);
    await tester.pump(frame);
    expect(pill, findsNothing);
  });

  group('band shading', () {
    const plot = Rect.fromLTWH(0, 0, 200, 100);
    const fill = Color(0x80FF0000);
    const viewport = ChartViewport(
      plotRect: plot,
      rightBarIndex: 19,
      barSpacing: 10,
      minPrice: 0,
      maxPrice: 100,
    );

    IndicatorOutput band(List<double?> upper, List<double?> lower) =>
        IndicatorOutput(
          instanceId: 'band',
          type: IndicatorType.bollingerBands,
          title: 'Band',
          placement: IndicatorPlacement.overlay,
          series: <IndicatorPlotSeries>[
            for (final (id, values) in <(String, List<double?>)>[
              ('upper', upper),
              ('lower', lower),
            ])
              IndicatorPlotSeries(
                id: id,
                label: id,
                values: values,
                color: const Color(0x00000000),
              ),
          ],
          bands: const <IndicatorCloudBand>[
            IndicatorCloudBand(
              upperSeriesIndex: 0,
              lowerSeriesIndex: 1,
              fillColor: fill,
            ),
          ],
        );

    /// Opacity of each pixel after painting [output].
    Future<int Function(double x, double y)> paint(
      WidgetTester tester,
      IndicatorOutput output,
    ) async {
      final cache = ChartTextPainterCache();
      final recorder = ui.PictureRecorder();
      IndicatorSeriesRenderer.paint(
        canvas: Canvas(recorder),
        plotRect: plot,
        viewport: viewport,
        candles: <Candle>[for (var i = 0; i < 20; i++) _bar(i, 100)],
        visibleRange: const VisibleBarRange(0, 19),
        output: output,
        layout: CandlePixelGrid.computeLayout(
          barSpacing: 10,
          devicePixelRatio: 1,
        ),
        theme: FintechChartTheme.dark(),
        textCache: cache,
      );
      final picture = recorder.endRecording();
      final data = await tester.runAsync<ByteData?>(() async {
        final image = await picture.toImage(200, 100);
        final bytes = await image.toByteData();
        image.dispose();
        return bytes;
      });
      picture.dispose();
      return (double x, double y) =>
          data!.getUint8((y.floor() * 200 + x.floor()) * 4 + 3);
    }

    testWidgets('fills between the lines and leaves gaps empty', (
      WidgetTester tester,
    ) async {
      final alpha = await paint(
        tester,
        band(
          <double?>[for (var i = 0; i < 20; i++) i == 10 ? null : 60.0 + i],
          <double?>[for (var i = 0; i < 20; i++) i == 10 ? null : 40.0 - i],
        ),
      );
      double x(num bar) => viewport.xForBarIndex(bar.toDouble());
      double y(double price) => viewport.yForPrice(price);
      for (final bar in <num>[3, 4.5, 7, 12.5, 16]) {
        for (final price in <double>[39, 50, 61]) {
          expect(alpha(x(bar), y(price)), closeTo(128, 1));
        }
        expect(alpha(x(bar), y(90)), 0);
        expect(alpha(x(bar), y(10)), 0);
      }
      expect(alpha(x(10), y(50)), 0);
    });

    testWidgets('shades crossing lines once', (WidgetTester tester) async {
      final alpha = await paint(
        tester,
        band(
          <double?>[for (var i = 0; i < 20; i++) i.isEven ? 90.0 : 10.0],
          <double?>[for (var i = 0; i < 20; i++) i.isEven ? 10.0 : 90.0],
        ),
      );
      final levels = <int>{
        for (var x = 20.0; x < 180; x++)
          for (var y = 5.0; y < 95; y++) alpha(x, y),
      };
      expect(levels.reduce((a, b) => a > b ? a : b), lessThanOrEqualTo(130));
      expect(levels, contains(128));
    });
  });
}
