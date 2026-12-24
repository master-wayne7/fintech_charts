import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final int _startMs = DateTime.utc(2025, 1, 3, 9, 15).millisecondsSinceEpoch;

/// Candle `i` opens at 100+i and closes at 101+i.
List<Candle> _candles(int count, {int offset = 0}) =>
    List<Candle>.generate(count, (int n) {
      final i = n + offset;
      return Candle(
        timestampMs: _startMs + i * Timeframe.m5.durationMs,
        open: 100.0 + i,
        high: 102.0 + i,
        low: 99.0 + i,
        close: 101.0 + i,
        volume: 1000.0 + i,
      );
    });

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(child: SizedBox(width: 800, height: 450, child: child)),
);

final SemanticsFinder _chart = find.semantics.byLabel(
  RegExp("price chart", caseSensitive: false),
);

SemanticsData _data(FinderBase<SemanticsNode> finder) =>
    finder.evaluate().single.getSemanticsData();

String _closeOf(String value) =>
    RegExp(r'close ([\d.]+)').firstMatch(value)!.group(1)!;

void main() {
  late CandleChartController chart;
  late CrossHairController cross;

  setUp(() {
    chart = CandleChartController(initialCandles: _candles(300));
    cross = CrossHairController();
  });
  tearDown(() {
    chart.dispose();
    cross.dispose();
  });

  Future<void> pumpChart(
    WidgetTester tester, {
    TradeOverlayController? trades,
    bool enableGestures = true,
    bool tapAndTrade = false,
    QuickOrderRequestCallback? onQuickOrder,
  }) async {
    await tester.pumpWidget(
      _host(
        FintechCandleChart(
          controller: chart,
          crossHairController: cross,
          tradeOverlayController: trades,
          symbolLabel: 'NIFTY',
          enableGestures: enableGestures,
          enableTapAndTrade: tapAndTrade,
          onQuickOrderRequested: onQuickOrder,
        ),
      ),
    );
    await tester.pump();
  }

  group('chart node', () {
    testWidgets('summarizes the series and reads the latest candle', (
      WidgetTester tester,
    ) async {
      await pumpChart(tester);
      final data = _data(_chart);
      expect(
        data.label,
        'NIFTY price chart, 5 minute timeframe, last price 400.00, '
        'up 1.00, 0.25 percent',
      );
      expect(
        data.value,
        'Jan 4 2025 10:10, open 399.00, high 401.00, low 398.00, '
        'close 400.00, volume 1299',
      );
      expect(data.hasAction(SemanticsAction.increase), isFalse);
      expect(data.hasAction(SemanticsAction.decrease), isTrue);
    });

    testWidgets('has no value or stepping without data', (
      WidgetTester tester,
    ) async {
      chart.setCandles(const <Candle>[]);
      await pumpChart(tester);
      final data = _data(_chart);
      expect(data.label, 'NIFTY price chart, 5 minute timeframe, no data');
      expect(data.value, isEmpty);
      expect(data.hasAction(SemanticsAction.decrease), isFalse);
    });

    testWidgets('live ticks refresh the node at most once per second', (
      WidgetTester tester,
    ) async {
      await pumpChart(tester);
      final last = chart.latestCandle!;
      chart.appendOrUpdateLiveCandle(last.copyWith(close: 400.5));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_closeOf(_data(_chart).value), '400.00');
      chart.appendOrUpdateLiveCandle(last.copyWith(close: 400.75));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(_closeOf(_data(_chart).value), '400.75');
    });
  });

  group('candle stepping', () {
    testWidgets('decrease and increase move the crosshair one candle', (
      WidgetTester tester,
    ) async {
      await pumpChart(tester);
      final promised = _data(_chart).decreasedValue;
      tester.semantics.performAction(_chart, SemanticsAction.decrease);
      await tester.pump();
      expect(cross.state.snappedCandleIndex, 298);
      expect(cross.state.isStepped, isTrue);
      expect(chart.isUserInteracting, isTrue);
      // Android speaks decreasedValue, so it must match where we land.
      expect(_data(_chart).value, promised);
      expect(_closeOf(promised), '399.00');

      tester.semantics.performAction(_chart, SemanticsAction.increase);
      await tester.pump();
      expect(cross.state.snappedCandleIndex, 299);
      expect(_data(_chart).hasAction(SemanticsAction.increase), isFalse);
    });

    testWidgets('scrolls stepped candles into view and stops at both ends', (
      WidgetTester tester,
    ) async {
      await pumpChart(tester);
      final plotWidth = 800 - chart.config.yAxisWidth;
      for (var i = 0; i < 299; i++) {
        expect(cross.stepCandle(-1), isTrue, reason: 'step $i');
        await tester.pump();
        final x = cross.state.position.dx;
        expect(x, inExclusiveRange(0, plotWidth), reason: 'step $i');
        final vp = chart.buildViewport(
          Rect.fromLTWH(0, 0, plotWidth, 450 - chart.config.xAxisHeight),
        );
        expect(
          vp.xForBarIndex(cross.state.snappedCandleIndex.toDouble()),
          closeTo(x, 1e-6),
          reason: 'crosshair is on its candle at step $i',
        );
      }
      expect(cross.state.snappedCandleIndex, 0);
      expect(cross.stepCandle(-1), isFalse);
      expect(_data(_chart).hasAction(SemanticsAction.decrease), isFalse);
      expect(cross.stepCandle(1000), isTrue);
      expect(cross.state.snappedCandleIndex, 299);
    });

    testWidgets('keeps its candle when older history is prepended', (
      WidgetTester tester,
    ) async {
      await pumpChart(tester);
      cross.stepCandle(-10);
      await tester.pump();
      final before = _data(_chart).value;
      chart.prependHistoricalCandles(_candles(50, offset: -50));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(_data(_chart).value, before);
      cross.stepCandle(-1);
      expect(cross.state.snappedCandle!.close, 389.0);
    });

    testWidgets('keeps its candle when stepping itself loads older history', (
      WidgetTester tester,
    ) async {
      var loaded = false;
      chart.onLoadMoreHistory = () {
        if (loaded) return;
        loaded = true;
        chart.prependHistoricalCandles(_candles(50, offset: -50));
      };
      await pumpChart(tester);
      cross.stepCandle(-298);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(loaded, isTrue);
      expect(_closeOf(_data(_chart).value), '102.00');
      cross.stepCandle(-1);
      expect(cross.state.snappedCandle!.close, 101.0);
      expect(cross.state.snappedCandleIndex, 50);
    });

    testWidgets('return action resumes the live view', (
      WidgetTester tester,
    ) async {
      await pumpChart(tester);
      cross.stepCandle(-200);
      await tester.pump();
      expect(chart.isViewportModified, isTrue);
      final id = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Return to latest candle'),
      );
      expect(_data(_chart).customSemanticsActionIds, contains(id));
      tester.semantics.customAction(
        _chart,
        const CustomSemanticsAction(label: 'Return to latest candle'),
      );
      await tester.pump();
      expect(cross.isActive, isFalse);
      expect(chart.isUserInteracting, isFalse);
      expect(chart.isViewportModified, isFalse);
      expect(_closeOf(_data(_chart).value), '400.00');
    });

    testWidgets('is unavailable when gestures or the crosshair are disabled', (
      WidgetTester tester,
    ) async {
      await pumpChart(tester, enableGestures: false);
      expect(_data(_chart).hasAction(SemanticsAction.decrease), isFalse);
      expect(cross.stepCandle(-1), isFalse);

      cross.setTrackingMode(CrossHairTrackingMode.none);
      await pumpChart(tester);
      expect(_data(_chart).hasAction(SemanticsAction.decrease), isFalse);
      expect(cross.stepCandle(-1), isFalse);
    });

    testWidgets('Shift+arrows step and announce, Escape dismisses', (
      WidgetTester tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(supportsAnnounce: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final draw = ChartDrawController();
      final builder = ChartDrawingBuilderController(drawController: draw);
      addTearDown(draw.dispose);
      addTearDown(builder.dispose);
      await tester.pumpWidget(
        _host(
          ChartDrawingShortcuts(
            drawController: draw,
            builderController: builder,
            chartController: chart,
            crossHairController: cross,
            child: FintechCandleChart(
              controller: chart,
              crossHairController: cross,
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(cross.state.snappedCandleIndex, 298);
      expect(
        tester.takeAnnouncements().map((a) => _closeOf(a.message)),
        <String>['399.00', '398.00', '399.00'],
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(cross.isActive, isFalse);
      expect(chart.isUserInteracting, isFalse);
    });
  });

  group('trade overlays', () {
    TradeOverlayController makeTrades({TradeIdCallback? onCancelled}) {
      final trades = TradeOverlayController(
        onOrderCancelled: onCancelled,
        orders: const <ChartTradeOrder>[
          ChartTradeOrder(
            id: 'o1',
            side: TradeSide.buy,
            quantity: 0.05,
            price: 390,
          ),
          // Far outside the visible price range.
          ChartTradeOrder(
            id: 'o2',
            side: TradeSide.sell,
            quantity: 2,
            price: 9000,
          ),
        ],
        positions: const <ChartTradePosition>[
          ChartTradePosition(
            id: 'p1',
            side: TradeSide.buy,
            quantity: 10,
            averagePrice: 395,
            stopLossPrice: 380,
            takeProfitPrice: 420,
          ),
        ],
        alerts: const <ChartPriceAlert>[
          ChartPriceAlert(id: 'a1', price: 398, message: 'Breakout'),
        ],
      );
      addTearDown(trades.dispose);
      return trades;
    }

    testWidgets('exposes orders, positions, and alerts', (
      WidgetTester tester,
    ) async {
      final trades = makeTrades();
      await pumpChart(tester, trades: trades);
      for (final label in <String>[
        'Buy LIMIT order, 0.05 at 390.00',
        'Sell LIMIT order, 2 at 9000.00',
        'Long position POS, 10 at average 395.00, unrealized profit 50.00, '
            'stop loss 380.00, take profit 420.00',
        'Price alert Breakout, crossing 398.00',
      ]) {
        expect(find.semantics.byLabel(label), findsOne, reason: label);
      }

      trades
        ..showPositions = false
        ..setAlerts(const <ChartPriceAlert>[]);
      await tester.pump();
      expect(find.semantics.byLabel(RegExp('position|alert')), findsNothing);
    });

    testWidgets('cancel button cancels only its own order', (
      WidgetTester tester,
    ) async {
      final cancelled = <String>[];
      final trades = makeTrades(onCancelled: cancelled.add);
      await pumpChart(tester, trades: trades);
      final keep = find.semantics
          .byLabel('Sell LIMIT order, 2 at 9000.00')
          .evaluate()
          .single
          .id;
      final cancel = find.semantics.byLabel(
        'Cancel Buy LIMIT order, 0.05 at 390.00',
      );
      expect(_data(cancel).flagsCollection.isButton, isTrue);
      tester.semantics.tap(cancel);
      await tester.pump();
      expect(cancelled, <String>['o1']);
      expect(find.semantics.byLabel(RegExp('^Buy LIMIT')), findsNothing);
      // Remaining nodes keep their identity, so screen reader focus is stable.
      expect(
        find.semantics
            .byLabel('Sell LIMIT order, 2 at 9000.00')
            .evaluate()
            .single
            .id,
        keep,
      );
    });

    testWidgets('offers no cancel button on a read-only chart', (
      WidgetTester tester,
    ) async {
      await pumpChart(tester, trades: makeTrades(), enableGestures: false);
      expect(find.semantics.byLabel(RegExp('^Buy LIMIT')), findsOne);
      expect(find.semantics.byLabel(RegExp('^Cancel')), findsNothing);
    });

    testWidgets('no semantic tap can trigger a Tap & Trade order', (
      WidgetTester tester,
    ) async {
      var requests = 0;
      await pumpChart(
        tester,
        tapAndTrade: true,
        onQuickOrder: (_, _) => requests++,
      );
      final tappable = find.semantics.byAction(SemanticsAction.tap);
      for (final node in tappable.evaluate().toList()) {
        node.owner!.performAction(node.id, SemanticsAction.tap);
      }
      await tester.pump(const Duration(milliseconds: 400));
      expect(requests, 0);

      // Pointer taps still trade.
      await tester.tapAt(tester.getCenter(find.byType(FintechCandleChart)));
      await tester.pump(const Duration(milliseconds: 400));
      expect(requests, 1);
    });
  });
}
