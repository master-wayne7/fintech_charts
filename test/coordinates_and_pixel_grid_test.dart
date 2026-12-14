import 'dart:ui';

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _generateCandles(
  int count, {
  int startUtcMs = 1700000000000,
  int stepMs = 5 * 60 * 1000,
}) {
  return List<Candle>.generate(count, (i) {
    final base = 100.0 + i * 0.5;
    return Candle(
      timestampMs: startUtcMs + i * stepMs,
      open: base,
      high: base + 2.0,
      low: base - 1.5,
      close: base + (i.isEven ? 1.0 : -0.8),
      volume: 1000.0 + i * 10,
    );
  });
}

void main() {
  group('Candle & Timeframe', () {
    test('JSON round-trip and derived properties', () {
      const c = Candle(
        timestampMs: 1700000000000,
        open: 100,
        high: 110,
        low: 95,
        close: 105,
        volume: 5000,
      );
      expect(c.isBullish, isTrue);
      expect(c.bodyHigh, 105);
      expect(c.bodyLow, 100);
      expect(Candle.fromJson(c.toJson()), c);
      expect(Timeframe.m5.label, '5m');
      expect(Timeframe.d1.durationMs, Duration.millisecondsPerDay);
    });
  });

  group('MarketHours', () {
    test('steps across overnight and weekend closures for intraday bars', () {
      // NSE 09:15 - 15:30 IST (UTC+05:30).
      // Friday 2026-12-11 15:25 IST = 09:55 UTC
      const mh = MarketHours();
      final friLastBarUtc = DateTime.utc(
        2026,
        12,
        11,
        9,
        55,
      ).millisecondsSinceEpoch;
      final nextBarUtc = mh.timestampAfterTradingBars(
        anchorTimestampMs: friLastBarUtc,
        barDelta: 1,
        timeframe: Timeframe.m5,
      );

      // Next 5m trading bar should be Monday 2026-12-14 09:15 IST = 03:45 UTC.
      final expectedMonOpenUtc = DateTime.utc(
        2026,
        12,
        14,
        3,
        45,
      ).millisecondsSinceEpoch;
      expect(nextBarUtc, expectedMonOpenUtc);

      final counted = mh.tradingBarsBetween(
        fromMs: friLastBarUtc,
        toMs: expectedMonOpenUtc,
        timeframe: Timeframe.m5,
      );
      expect(counted, closeTo(1.0, 1e-6));
    });
  });

  group('CandlePixelGrid', () {
    test('aligns coordinates and body widths to physical pixel grid', () {
      const dpr = 3.0;
      final layout = CandlePixelGrid.computeLayout(
        barSpacing: 10.0,
        devicePixelRatio: dpr,
      );
      expect(layout.candleWidth + layout.gapWidth, closeTo(10.0, 1e-6));
      expect((layout.candleWidth * dpr) % 1.0, closeTo(0.0, 1e-6));
      expect((layout.wickWidth * dpr) % 1.0, closeTo(0.0, 1e-6));

      final snapped = CandlePixelGrid.snapToPixel(12.37, 2.0);
      expect(snapped, 12.5);
    });
  });

  group('ChartViewport & ChartCoordinateMapper', () {
    test('round-trips bar index <-> x and price <-> y (linear & log)', () {
      const vp = ChartViewport(
        plotRect: Rect.fromLTWH(0, 0, 400, 200),
        rightBarIndex: 99,
        barSpacing: 10,
        minPrice: 100,
        maxPrice: 200,
      );

      final x = vp.xForBarIndex(95);
      expect(vp.barIndexForX(x), closeTo(95, 1e-9));

      final y = vp.yForPrice(150);
      expect(y, closeTo(100, 1e-9));
      expect(vp.priceForY(y), closeTo(150, 1e-9));

      const logVp = ChartViewport(
        plotRect: Rect.fromLTWH(0, 0, 400, 200),
        rightBarIndex: 99,
        barSpacing: 10,
        minPrice: 10,
        maxPrice: 1000,
        isLogScale: true,
      );
      expect(logVp.yForPrice(100), closeTo(100, 1e-9));
      expect(logVp.priceForY(100), closeTo(100, 1e-6));
    });

    test('computes visible range, high/low, interpolation & extrapolation', () {
      final candles = _generateCandles(50);
      const vp = ChartViewport(
        plotRect: Rect.fromLTWH(0, 0, 200, 100),
        rightBarIndex: 52, // 3 bars of right whitespace
        barSpacing: 10, // 20 visible bar slots
        minPrice: 0,
        maxPrice: 200,
      );
      final mapper = ChartCoordinateMapper(
        candles: candles,
        viewport: vp,
        timeframe: Timeframe.m5,
      );

      final range = mapper.visibleBarRange()!;
      expect(range.lastIndex, 49);
      expect(range.firstIndex, lessThanOrEqualTo(33));

      final (minLow, maxHigh) = mapper.computeVisibleHighLow(
        paddingFraction: 0.0,
      );
      expect(minLow, closeTo(candles[range.firstIndex].low, 1e-6));
      expect(maxHigh, closeTo(candles[range.lastIndex].high, 1e-6));

      // Exact candle lookup
      final x25 = mapper.xOffsetByTime(candles[25].timestampMs);
      expect(x25, closeTo(vp.xForBarIndex(25), 1e-6));
      expect(mapper.timeByXOffset(x25), candles[25].timestampMs);

      // Future extrapolation (2 bars past last candle)
      final futureTs = candles.last.timestampMs + 2 * Timeframe.m5.durationMs;
      final futureX = mapper.xOffsetByTime(futureTs);
      expect(futureX, closeTo(vp.xForBarIndex(51), 1e-6));
      expect(mapper.timeByXOffset(futureX), futureTs);

      // Past extrapolation (3 bars before first candle)
      final pastTs = candles.first.timestampMs - 3 * Timeframe.m5.durationMs;
      final pastX = mapper.xOffsetByTime(pastTs);
      expect(pastX, closeTo(vp.xForBarIndex(-3), 1e-6));
      expect(mapper.timeByXOffset(pastX), pastTs);
    });
  });

  group('AxisTickCalculator', () {
    test('produces nice steps and non-overlapping ticks', () {
      expect(AxisTickCalculator.niceStep(2.3), 2.5);
      expect(AxisTickCalculator.niceStep(4.1), 5.0);
      expect(AxisTickCalculator.niceStep(7.8), 10.0);

      final candles = _generateCandles(60);
      const vp = ChartViewport(
        plotRect: Rect.fromLTWH(0, 0, 420, 240),
        rightBarIndex: 62,
        barSpacing: 10,
        minPrice: 100,
        maxPrice: 150,
      );
      final yTicks = AxisTickCalculator.computeYTicks(viewport: vp);
      expect(yTicks.length, inInclusiveRange(3, 10));

      const tallVp = ChartViewport(
        plotRect: Rect.fromLTWH(0, 0, 900, 700),
        rightBarIndex: 62,
        barSpacing: 10,
        minPrice: 40050,
        maxPrice: 40215,
      );
      final tallYTicks = AxisTickCalculator.computeYTicks(viewport: tallVp);
      expect(tallYTicks.length, inInclusiveRange(8, 22));
      for (var i = 1; i < tallYTicks.length; i++) {
        expect(
          (tallYTicks[i].y - tallYTicks[i - 1].y).abs(),
          greaterThanOrEqualTo(30.0),
        );
      }

      final mapper = ChartCoordinateMapper(
        candles: candles,
        viewport: vp,
        timeframe: Timeframe.m5,
      );
      final xTicks = AxisTickCalculator.computeXTicks(mapper: mapper);
      expect(xTicks, isNotEmpty);
      for (var i = 1; i < xTicks.length; i++) {
        expect(xTicks[i].x - xTicks[i - 1].x, greaterThanOrEqualTo(70.0));
      }
    });
  });
}
