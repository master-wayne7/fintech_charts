import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _trendCandles() {
  const start = 1700000000000;
  final closes = <double>[
    100,
    102,
    105,
    108,
    111,
    106,
    103,
    99,
    101,
    104,
  ];
  return List<Candle>.generate(closes.length, (i) {
    final open = i == 0 ? 99.0 : closes[i - 1];
    final close = closes[i];
    return Candle(
      timestampMs: start + i * Timeframe.m5.durationMs,
      open: open,
      high: (open > close ? open : close) + 1.0,
      low: (open < close ? open : close) - 1.0,
      close: close,
      volume: 1000.0 + i * 50,
    );
  });
}

void main() {
  group('CandleSeriesTransform', () {
    test('computes Heikin-Ashi candles accurately', () {
      final raw = _trendCandles();
      final ha = CandleSeriesTransform.toHeikinAshi(raw);
      expect(ha.length, raw.length);

      expect(ha[0].close, closeTo(raw[0].ohlc4, 1e-9));
      expect(ha[0].open, closeTo((raw[0].open + raw[0].close) * 0.5, 1e-9));

      for (var i = 1; i < raw.length; i++) {
        expect(ha[i].close, closeTo(raw[i].ohlc4, 1e-9));
        expect(
          ha[i].open,
          closeTo((ha[i - 1].open + ha[i - 1].close) * 0.5, 1e-9),
        );
        expect(ha[i].high, greaterThanOrEqualTo(ha[i].bodyHigh));
        expect(ha[i].low, lessThanOrEqualTo(ha[i].bodyLow));
      }

      expect(CandleSeriesTransform.toHeikinAshi(const <Candle>[]), isEmpty);
    });

    test('computes Renko bricks with 2-brick reversal and auto brick size', () {
      final raw = _trendCandles();
      final renko = CandleSeriesTransform.toRenko(raw, brickSize: 2.0);
      expect(renko, isNotEmpty);

      // Every Renko brick has body height == brickSize and no wicks.
      for (final b in renko) {
        expect((b.close - b.open).abs(), closeTo(2.0, 1e-6));
        expect(b.high, closeTo(b.bodyHigh, 1e-6));
        expect(b.low, closeTo(b.bodyLow, 1e-6));
      }

      // Should include both bullish rise (up to 111) and bearish reversal (down to 99).
      expect(renko.any((b) => b.isBullish), isTrue);
      expect(renko.any((b) => !b.isBullish), isTrue);

      final autoBrick = CandleSeriesTransform.estimateAutoBrickSize(raw);
      expect(autoBrick, greaterThan(0));
    });
  });

  group('All 7 CandleChartType rendering', () {
    testWidgets('switches and paints every chart type cleanly',
        (WidgetTester tester) async {
      final controller = CandleChartController(initialCandles: _trendCandles());

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 480,
              height: 300,
              child: FintechCandleChart(
                controller: controller,
                theme: FintechChartTheme.light(),
              ),
            ),
          ),
        ),
      );

      for (final type in CandleChartType.values) {
        controller.setChartType(type);
        await tester.pump();
        expect(controller.chartType, type);
        expect(controller.displayCandles, isNotEmpty);
      }

      controller.dispose();
    });
  });
}
