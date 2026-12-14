import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _makeSampleCandles({int count = 40}) {
  const stepMs = 60 * 1000;
  final startMs = DateTime.utc(2025, 1, 1, 9, 15).millisecondsSinceEpoch;
  return List<Candle>.generate(count, (int i) {
    final base = 100.0 + (i % 8) * 1.5;
    return Candle(
      timestampMs: startMs + i * stepMs,
      open: base,
      high: base + 3.0,
      low: base - 2.5,
      close: base + (i.isEven ? 1.5 : -1.0),
      volume: 1000 + i * 25.0,
    );
  });
}

void main() {
  group('Trade models & execution grouping', () {
    test('unrealizedPnl computes long and short P&L accurately', () {
      const longPos = ChartTradePosition(
        id: 'pos-long',
        side: TradeSide.buy,
        quantity: 10,
        averagePrice: 100.0,
      );
      const shortPos = ChartTradePosition(
        id: 'pos-short',
        side: TradeSide.sell,
        quantity: 5,
        averagePrice: 110.0,
      );

      expect(longPos.unrealizedPnl(105.5), closeTo(55.0, 1e-9));
      expect(longPos.unrealizedPnl(98.0), closeTo(-20.0, 1e-9));
      expect(shortPos.unrealizedPnl(102.0), closeTo(40.0, 1e-9));
      expect(shortPos.unrealizedPnl(114.0), closeTo(-20.0, 1e-9));
    });

    test('groupByBar clusters executions by bar bucket and side', () {
      final candles = _makeSampleCandles(count: 20);
      const tfMs = 60 * 1000;
      final t10 = candles[10].timestampMs;
      final t12 = candles[12].timestampMs;

      final executions = <ChartTradeExecution>[
        ChartTradeExecution(
          id: 'e1',
          timestampMs: t10 + 5000,
          price: 102.0,
          quantity: 10,
          side: TradeSide.buy,
          note: 'Entry 1',
        ),
        ChartTradeExecution(
          id: 'e2',
          timestampMs: t10 + 15000,
          price: 104.0,
          quantity: 30,
          side: TradeSide.buy,
          note: 'Scale in',
        ),
        ChartTradeExecution(
          id: 'e3',
          timestampMs: t10 + 25000,
          price: 105.0,
          quantity: 5,
          side: TradeSide.sell,
          note: 'Quick hedge',
        ),
        ChartTradeExecution(
          id: 'e4',
          timestampMs: t12 + 10000,
          price: 108.0,
          quantity: 40,
          side: TradeSide.sell,
        ),
      ];

      final groups = TradeExecutionGrouping.groupByBar(
        executions: executions,
        candles: candles,
        timeframeMs: tfMs,
      );

      expect(groups.length, 3);

      final bar10Buy = groups.firstWhere(
        (g) => g.barIndex == 10 && g.side == TradeSide.buy,
      );
      expect(bar10Buy.count, 2);
      expect(bar10Buy.showsCounter, isTrue);
      expect(bar10Buy.totalQuantity, closeTo(40.0, 1e-9));
      // Weighted avg: (102*10 + 104*30) / 40 = 4140 / 40 = 103.5
      expect(bar10Buy.averagePrice, closeTo(103.5, 1e-9));

      final bar10Sell = groups.firstWhere(
        (g) => g.barIndex == 10 && g.side == TradeSide.sell,
      );
      expect(bar10Sell.count, 1);
      expect(bar10Sell.showsCounter, isFalse);

      final bar12Sell = groups.firstWhere(
        (g) => g.barIndex == 12 && g.side == TradeSide.sell,
      );
      expect(bar12Sell.barIndex, 12);
      expect(bar12Sell.totalQuantity, closeTo(40.0, 1e-9));
    });
  });

  group('TradeOverlayController unit behavior', () {
    test('updates order, SL/TP, alert prices and cancels orders', () {
      String? updatedOrderId;
      double? updatedOrderPrice;
      String? cancelledOrderId;
      double? updatedSl;
      double? updatedTp;
      double? updatedAlert;

      final ctrl = TradeOverlayController(
        orders: const <ChartTradeOrder>[
          ChartTradeOrder(
            id: 'ord-1',
            side: TradeSide.buy,
            quantity: 2,
            price: 101.0,
          ),
        ],
        positions: const <ChartTradePosition>[
          ChartTradePosition(
            id: 'pos-1',
            side: TradeSide.buy,
            quantity: 2,
            averagePrice: 104.0,
            stopLossPrice: 99.0,
            takeProfitPrice: 112.0,
          ),
        ],
        alerts: const <ChartPriceAlert>[
          ChartPriceAlert(
            id: 'alt-1',
            price: 109.0,
            message: 'Breakout',
          ),
        ],
        onOrderPriceChanged: (String id, double price) {
          updatedOrderId = id;
          updatedOrderPrice = price;
        },
        onOrderCancelled: (String id) {
          cancelledOrderId = id;
        },
        onPositionSlChanged: (String id, double price) {
          updatedSl = price;
        },
        onPositionTpChanged: (String id, double price) {
          updatedTp = price;
        },
        onAlertPriceChanged: (String id, double price) {
          updatedAlert = price;
        },
      );

      ctrl.updateOrderPrice('ord-1', 102.5);
      expect(ctrl.orders.single.price, closeTo(102.5, 1e-9));
      expect(updatedOrderId, 'ord-1');
      expect(updatedOrderPrice, closeTo(102.5, 1e-9));

      ctrl.updatePositionStopLoss('pos-1', 98.25);
      ctrl.updatePositionTakeProfit('pos-1', 115.0);
      expect(ctrl.positions.single.stopLossPrice, closeTo(98.25, 1e-9));
      expect(ctrl.positions.single.takeProfitPrice, closeTo(115.0, 1e-9));
      expect(updatedSl, closeTo(98.25, 1e-9));
      expect(updatedTp, closeTo(115.0, 1e-9));

      ctrl.updateAlertPrice('alt-1', 110.5);
      expect(ctrl.alerts.single.price, closeTo(110.5, 1e-9));
      expect(updatedAlert, closeTo(110.5, 1e-9));

      ctrl.cancelOrder('ord-1');
      expect(ctrl.orders, isEmpty);
      expect(cancelledOrderId, 'ord-1');
    });
  });

  group('FintechCandleChart Stage 6 widget interactions', () {
    testWidgets(
      'renders trading overlays, drags order & SL lines, cancels order, and opens execution card',
      (WidgetTester tester) async {
        final candles = _makeSampleCandles(count: 40);
        final chartController = CandleChartController(
          initialCandles: candles,
          timeframe: Timeframe.m1,
        );

        final targetBar = candles[32];
        final tradeController = TradeOverlayController(
          orders: const <ChartTradeOrder>[
            ChartTradeOrder(
              id: 'ord-drag',
              side: TradeSide.buy,
              quantity: 5,
              price: 103.0,
              label: 'LMT',
            ),
          ],
          positions: const <ChartTradePosition>[
            ChartTradePosition(
              id: 'pos-main',
              side: TradeSide.buy,
              quantity: 10,
              averagePrice: 106.0,
              stopLossPrice: 99.0,
              takeProfitPrice: 113.0,
            ),
          ],
          alerts: const <ChartPriceAlert>[
            ChartPriceAlert(
              id: 'alt-1',
              price: 111.5,
              message: 'Target',
            ),
          ],
          basketLegs: const <ChartBasketLeg>[
            ChartBasketLeg(
              id: 'leg-1',
              label: '24000 CE',
              strikePrice: 109.0,
              side: TradeSide.buy,
              quantity: 1,
              isActive: true,
            ),
          ],
          executions: <ChartTradeExecution>[
            ChartTradeExecution(
              id: 'ex-1',
              timestampMs: targetBar.timestampMs + 1000,
              price: targetBar.low + 0.5,
              quantity: 5,
              side: TradeSide.buy,
              note: 'Open',
            ),
            ChartTradeExecution(
              id: 'ex-2',
              timestampMs: targetBar.timestampMs + 2000,
              price: targetBar.low + 1.0,
              quantity: 5,
              side: TradeSide.buy,
              note: 'Add',
            ),
          ],
        );

        CandleChartRenderDetails? latestDetails;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 900,
              height: 520,
              child: FintechCandleChart(
                controller: chartController,
                tradeOverlayController: tradeController,
                onRenderDetails: (CandleChartRenderDetails details) {
                  latestDetails = details;
                },
              ),
            ),
          ),
        );
        await tester.pump();

        expect(latestDetails, isNotNull);
        final details = latestDetails!;

        // 1. Drag the order line vertically to update order price.
        final orderStartY = details.viewport.yForPrice(103.0);
        final orderDragStart = Offset(details.plotRect.center.dx, orderStartY);
        const orderDragDelta = Offset(0, -35);

        await tester.dragFrom(orderDragStart, orderDragDelta);
        await tester.pump();

        expect(tradeController.orders.single.price, greaterThan(103.0));

        // 2. Drag the position stop-loss line vertically to update SL price.
        final slStartY = details.viewport.yForPrice(99.0);
        final slDragStart = Offset(details.plotRect.center.dx, slStartY);
        await tester.dragFrom(slDragStart, const Offset(0, 25));
        await tester.pump();

        expect(tradeController.positions.single.stopLossPrice!, lessThan(99.0));

        // 3. Tap the execution group marker on targetBar to open details card.
        final execX = details.viewport.xForBarIndex(32);
        final execY = details.viewport.yForPrice(targetBar.low) + 14.0;
        await tester.tapAt(Offset(execX, execY));
        await tester.pump(const Duration(milliseconds: 350));

        expect(tradeController.selectedExecutionGroup, isNotNull);
        expect(find.textContaining('BUY (2 fills)'), findsOneWidget);

        // Close the execution details card via its close button.
        await tester.tap(find.byKey(const ValueKey<String>('close_exec_details')));
        await tester.pump();
        expect(tradeController.selectedExecutionGroup, isNull);

        // 4. Tap the order cancel `×` button near the right edge of the order pill.
        final currentOrderY = latestDetails!.viewport.yForPrice(
          tradeController.orders.single.price,
        );
        final cancelTapPos = Offset(
          latestDetails!.plotRect.right - 19.0,
          currentOrderY,
        );
        await tester.tapAt(cancelTapPos);
        await tester.pump(const Duration(milliseconds: 350));

        expect(tradeController.orders, isEmpty);

        chartController.dispose();
        tradeController.dispose();
      },
    );

    test(
      'Auto-Trailing SL ratchets SL on favorable ticks without loosening on pullbacks',
      () {
        double? lastCallbackSl;
        final longOnly = TradeOverlayController(
          positions: const <ChartTradePosition>[
            ChartTradePosition(
              id: 'long-1',
              side: TradeSide.buy,
              quantity: 1,
              averagePrice: 100.0,
              stopLossPrice: 95.0,
              trailingStopDistance: 5.0,
              trailingStopStep: 1.0,
            ),
          ],
          onPositionSlChanged: (String id, double sl) => lastCallbackSl = sl,
        );

        // Long move +0.5 => candidate 95.5 (diff 0.5 < step 1.0) -> no update
        expect(longOnly.applyLivePriceTick(100.5), isFalse);
        expect(longOnly.positions.single.stopLossPrice, closeTo(95.0, 1e-9));

        // Long move +2.0 => candidate 97.0 (diff 2.0 >= step 1.0) -> ratchets up
        expect(longOnly.applyLivePriceTick(102.0), isTrue);
        expect(longOnly.positions.single.stopLossPrice, closeTo(97.0, 1e-9));
        expect(lastCallbackSl, closeTo(97.0, 1e-9));

        // Pullback to 99.0 must NOT loosen SL below 97.0
        expect(longOnly.applyLivePriceTick(99.0), isFalse);
        expect(longOnly.positions.single.stopLossPrice, closeTo(97.0, 1e-9));

        // Short position ratchets downward on falling price, holds on bounce
        final shortOnly = TradeOverlayController(
          positions: const <ChartTradePosition>[
            ChartTradePosition(
              id: 'short-1',
              side: TradeSide.sell,
              quantity: 1,
              averagePrice: 200.0,
              stopLossPrice: 210.0,
              trailingStopDistance: 8.0,
            ),
          ],
        );
        expect(shortOnly.applyLivePriceTick(198.0), isTrue);
        expect(shortOnly.positions.single.stopLossPrice, closeTo(206.0, 1e-9));
        expect(shortOnly.applyLivePriceTick(203.0), isFalse);
        expect(shortOnly.positions.single.stopLossPrice, closeTo(206.0, 1e-9));

        longOnly.dispose();
        shortOnly.dispose();
      },
    );

    testWidgets(
      'Crosshair + pill and Tap & Trade emit quick-order price & side, while Volume Overlay + High/Low callouts paint cleanly',
      (WidgetTester tester) async {
        final candles = _makeSampleCandles(count: 35);
        final chartCtrl = CandleChartController(
          initialCandles: candles,
          timeframe: Timeframe.m1,
          config: const CandleChartConfig(
            showHighLowLabels: true,
            showVolumeOverlay: true,
          ),
        );
        final crossCtrl = CrossHairController();
        final tradeCtrl = TradeOverlayController();

        double? orderedPrice;
        TradeSide? orderedSide;
        CandleChartRenderDetails? details;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 800,
              height: 480,
              child: FintechCandleChart(
                controller: chartCtrl,
                crossHairController: crossCtrl,
                tradeOverlayController: tradeCtrl,
                enableTapAndTrade: true,
                onQuickOrderRequested: (double price, TradeSide side) {
                  orderedPrice = price;
                  orderedSide = side;
                },
                onRenderDetails: (CandleChartRenderDetails d) => details = d,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(details, isNotNull);

        // 1. Direct Tap & Trade near top of plot (above LTP -> suggested Sell)
        await tester.tapAt(Offset(details!.plotRect.center.dx, 40.0));
        await tester.pump(const Duration(milliseconds: 350));

        expect(orderedPrice, isNotNull);
        expect(orderedSide, TradeSide.sell);

        // 2. Activate crosshair via two-finger/manual position & tap the Y-axis `+` pill
        orderedPrice = null;
        orderedSide = null;
        final targetY = details!.viewport.yForPrice(candles.last.close - 2.0);
        crossCtrl.updateFromLocalPosition(
          Offset(details!.plotRect.right - 10.0, targetY),
          details!,
        );
        await tester.pump();

        final btnRect = crossCtrl.quickOrderButtonRect;
        expect(btnRect, isNotNull);

        await tester.tapAt(btnRect!.center);
        await tester.pump(const Duration(milliseconds: 350));

        expect(orderedPrice, closeTo(candles.last.close - 2.0, 0.5));
        expect(orderedSide, TradeSide.buy);

        crossCtrl.dispose();
        tradeCtrl.dispose();
        chartCtrl.dispose();
      },
    );
  });
}
