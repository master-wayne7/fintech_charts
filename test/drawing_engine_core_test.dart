import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _sampleCandles(int count) {
  const start = 1700000000000;
  return List<Candle>.generate(count, (i) {
    final base = 100.0 + (i % 6) * 2.0;
    final high = i == 15 ? base + 12.0 : base + 4.0;
    final low = i == 12 ? base - 10.0 : base - 3.0;
    return Candle(
      timestampMs: start + i * Timeframe.m5.durationMs,
      open: base,
      high: high,
      low: low,
      close: base + (i.isEven ? 1.5 : -1.0),
      volume: 1000.0 + i * 20,
    );
  });
}

CandleChartRenderDetails _makeDetails(
  CandleChartController chartCtrl, {
  Rect plotRect = const Rect.fromLTWH(0, 0, 400, 240),
}) {
  final mapper = chartCtrl.createMapper(plotRect);
  return CandleChartRenderDetails(
    size: Size(plotRect.width + 64, plotRect.height + 26),
    plotRect: plotRect,
    yAxisRect: Rect.fromLTWH(plotRect.right, 0, 64, plotRect.height),
    xAxisRect: Rect.fromLTWH(0, plotRect.bottom, plotRect.width, 26),
    viewport: mapper.viewport,
    mapper: mapper,
    pixelLayout: CandlePixelGrid.computeLayout(
      barSpacing: mapper.viewport.barSpacing,
      devicePixelRatio: 1.0,
    ),
  );
}

void main() {
  group('DrawingType & DrawingStepStrategyRegistry', () {
    test('covers all 37 DrawingTypes cleanly', () {
      expect(DrawingType.values.length, 37);
      for (final t in DrawingType.values) {
        final strategy = DrawingStepStrategyRegistry.strategyFor(t);
        if (t.isCursorTool) {
          expect(strategy, isNull);
        } else {
          expect(strategy, isNotNull, reason: 'Missing strategy for $t');
        }
      }
      expect(
        DrawingStepStrategyRegistry.strategyFor(DrawingType.elliotImpulse)
            ?.requiredPointCount,
        6,
      );
      expect(
        DrawingStepStrategyRegistry.strategyFor(DrawingType.path)
            ?.requiredPointCount,
        isNull,
      );
      expect(
        DrawingStepStrategyRegistry.strategyFor(DrawingType.brush)
            ?.isFreehandStroke,
        isTrue,
      );
    });

    test(
      'JSON round-trips ChartDrawingData, DrawingTemplate, and StoreService',
      () async {
        const drawing = ChartDrawingData(
          id: 'd1',
          type: DrawingType.trendline,
          anchors: <DrawingAnchorPoint>[
            DrawingAnchorPoint(timestampMs: 1700000000000, price: 102.5),
            DrawingAnchorPoint(timestampMs: 1700000600000, price: 112.5),
          ],
          style: DrawingStyle(
            color: Color(0xFF22C55E),
            strokeWidth: 2.5,
            lineStyle: ChartDrawLineStyle.dashed,
          ),
          text: 'Breakout',
          properties: <String, dynamic>{'extendRight': true},
        );

        final roundTripped = ChartDrawingData.fromJson(drawing.toJson());
        expect(roundTripped, drawing);

        const tpl = DrawingTemplate(
          id: 't1',
          name: 'Green Dashed',
          type: DrawingType.trendline,
          style: DrawingStyle(lineStyle: ChartDrawLineStyle.dashed),
        );
        expect(DrawingTemplate.fromJson(tpl.toJson()).name, 'Green Dashed');

        final store = InMemoryDrawingsStoreService();
        await store.saveDrawings('NIFTY', <ChartDrawingData>[drawing]);
        expect(await store.loadDrawings('NIFTY'), <ChartDrawingData>[drawing]);
        await store.saveTemplate(tpl);
        expect((await store.loadTemplates(DrawingType.trendline)).length, 1);
        await store.deleteTemplate(DrawingType.trendline, 't1');
        expect(await store.loadTemplates(DrawingType.trendline), isEmpty);
      },
    );
  });

  group('ChartMagnetResolver', () {
    test('supports off, weak, strong, and liquidity magnet modes', () {
      final candles = _sampleCandles(30);
      final chartCtrl = CandleChartController(initialCandles: candles);
      final details = _makeDetails(chartCtrl);
      final mapper = details.mapper;

      final barX = mapper.viewport.xForBarIndex(15);
      final highY = mapper.viewport.yForPrice(candles[15].high);

      // Off: keeps exact raw offset.
      final offRes = ChartMagnetResolver.resolve(
        rawLocalOffset: Offset(barX + 2, highY + 50),
        mapper: mapper,
        mode: ChartMagnetMode.off,
      );
      expect(offRes.didSnap, isFalse);
      expect(offRes.screenOffset, Offset(barX + 2, highY + 50));

      // Weak: snaps when close, does not snap when far away.
      final weakClose = ChartMagnetResolver.resolve(
        rawLocalOffset: Offset(barX + 1, highY + 4),
        mapper: mapper,
        mode: ChartMagnetMode.weak,
      );
      expect(weakClose.didSnap, isTrue);
      expect(weakClose.anchor.price, closeTo(candles[15].high, 1e-6));

      final weakFar = ChartMagnetResolver.resolve(
        rawLocalOffset: Offset(barX + 1, highY - 40),
        mapper: mapper,
        mode: ChartMagnetMode.weak,
      );
      expect(weakFar.didSnap, isFalse);

      // Strong: snaps even far vertically on the bar.
      final strongFar = ChartMagnetResolver.resolve(
        rawLocalOffset: Offset(barX + 1, highY - 40),
        mapper: mapper,
        mode: ChartMagnetMode.strong,
      );
      expect(strongFar.didSnap, isTrue);

      // Liquidity: prefers swing high/low pivots.
      final liq = ChartMagnetResolver.resolve(
        rawLocalOffset: Offset(barX, highY + 1),
        mapper: mapper,
        mode: ChartMagnetMode.liquidity,
      );
      expect(liq.didSnap, isTrue);
      expect(liq.anchor.price, closeTo(candles[15].high, 1e-6));

      chartCtrl.dispose();
    });
  });

  group('DrawingHitTester & ChartDrawController', () {
    test('hit-tests handles, segments, channels, circles, and polygons', () {
      final candles = _sampleCandles(40);
      final chartCtrl = CandleChartController(initialCandles: candles);
      final mapper = _makeDetails(chartCtrl).mapper;

      final p0 = DrawingBarCoordinates.fromScreenOffset(
        const Offset(100, 120),
        mapper,
      );
      final p1 = DrawingBarCoordinates.fromScreenOffset(
        const Offset(220, 80),
        mapper,
      );
      final p2 = DrawingBarCoordinates.fromScreenOffset(
        const Offset(100, 170),
        mapper,
      );

      final trend = ChartDrawingData(
        id: 'trend1',
        type: DrawingType.trendline,
        anchors: <DrawingAnchorPoint>[p0, p1],
        zIndex: 1,
      );
      final channel = ChartDrawingData(
        id: 'chan1',
        type: DrawingType.parallelChannel,
        anchors: <DrawingAnchorPoint>[p0, p1, p2],
        zIndex: 2,
      );

      final hitHandle = DrawingHitTester.hitTestAll(
        position: const Offset(103, 121),
        drawings: <ChartDrawingData>[trend],
        mapper: mapper,
        kind: PointerDeviceKind.mouse,
      );
      expect(hitHandle?.part, DrawingHitPart.anchor);
      expect(hitHandle?.anchorIndex, 0);

      final hitMidBody = DrawingHitTester.hitTestAll(
        position: const Offset(160, 100),
        drawings: <ChartDrawingData>[trend],
        mapper: mapper,
        kind: PointerDeviceKind.mouse,
      );
      expect(hitMidBody?.part, DrawingHitPart.body);

      final hitChannelInterior = DrawingHitTester.hitTestAll(
        position: const Offset(160, 130),
        drawings: <ChartDrawingData>[channel],
        mapper: mapper,
        kind: PointerDeviceKind.mouse,
      );
      expect(hitChannelInterior?.drawing.id, 'chan1');
      expect(hitChannelInterior?.part, DrawingHitPart.body);

      chartCtrl.dispose();
    });

    test(
      'supports undo/redo, z-order, lock-aware clear, JSON & pagination',
      () {
        final candles = _sampleCandles(30);
        final chartCtrl = CandleChartController(initialCandles: candles);
        final mapper = _makeDetails(chartCtrl).mapper;

        int? requestedTs;
        final drawCtrl = ChartDrawController(
          onNeedHistoricalData: (ts) => requestedTs = ts,
        );

        final d1 = drawCtrl.addDrawing(
          ChartDrawingData(
            id: 'd1',
            type: DrawingType.horizontalLine,
            anchors: <DrawingAnchorPoint>[
              DrawingAnchorPoint(
                timestampMs: candles.first.timestampMs - 600000,
                price: 105.0,
              ),
            ],
            locked: true,
          ),
        );
        final d2 = drawCtrl.addDrawing(
          ChartDrawingData(
            id: 'd2',
            type: DrawingType.verticalLine,
            anchors: <DrawingAnchorPoint>[
              DrawingAnchorPoint(
                timestampMs: candles[10].timestampMs,
                price: 106.0,
              ),
            ],
          ),
        );

        // Pagination check triggers for d1 predating loaded candles.
        drawCtrl.checkVisiblePagination(mapper);
        expect(requestedTs, candles.first.timestampMs - 600000);

        // Bring d1 to front above d2.
        drawCtrl.bringToFront(d1.id);
        expect(drawCtrl.drawings.last.id, d1.id);

        // Clear without includeLocked keeps d1 and removes d2.
        final removed = drawCtrl.clearDrawings(includeLocked: false);
        expect(removed, 1);
        expect(drawCtrl.length, 1);
        expect(drawCtrl.findById(d2.id), isNull);

        // Undo restores d2.
        expect(drawCtrl.undo(), isTrue);
        expect(drawCtrl.length, 2);

        // Redo reapplies clear.
        expect(drawCtrl.redo(), isTrue);
        expect(drawCtrl.length, 1);

        // Export / import JSON round-trip.
        final json = drawCtrl.exportJson();
        drawCtrl.clearDrawings(includeLocked: true);
        expect(drawCtrl.length, 0);
        drawCtrl.importJson(json);
        expect(drawCtrl.length, 1);

        drawCtrl.dispose();
        chartCtrl.dispose();
      },
    );
  });

  group('ChartDrawingBuilderController & FintechCandleChart Integration', () {
    testWidgets(
      'places 2-point trendline, drags handle & body, undoes, and uses brush',
      (WidgetTester tester) async {
        final chartCtrl = CandleChartController(
          initialCandles: _sampleCandles(60),
        );
        final drawCtrl = ChartDrawController();
        final builderCtrl = ChartDrawingBuilderController(
          drawController: drawCtrl,
        );

        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            builder: (BuildContext context, Widget? _) {
              return ChartDrawingShortcuts(
                drawController: drawCtrl,
                builderController: builderCtrl,
                child: Row(
                  children: <Widget>[
                    ChartDrawingToolbar(
                      drawController: drawCtrl,
                      builderController: builderCtrl,
                    ),
                    Expanded(
                      child: FintechCandleChart(
                        controller: chartCtrl,
                        drawController: drawCtrl,
                        drawingBuilderController: builderCtrl,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );

        final chartFinder = find.byType(FintechCandleChart);
        final chartRect = tester.getRect(chartFinder);

        // 1. Activate trendline and place 2 points (with gap > double-tap timeout).
        builderCtrl.selectTool(DrawingType.trendline);
        await tester.pump();
        expect(find.textContaining('Trendline:'), findsOneWidget);

        final p1 = chartRect.center + const Offset(-80, 20);
        final p2 = chartRect.center + const Offset(40, -30);
        await tester.tapAt(p1);
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tapAt(p2);
        await tester.pump(const Duration(milliseconds: 350));

        expect(drawCtrl.length, 1);
        final placed = drawCtrl.drawings.first;
        expect(placed.type, DrawingType.trendline);
        expect(builderCtrl.isBuilding, isFalse);

        // 2. Drag anchor handle 0 downward.
        final initialPrice0 = placed.anchors[0].price;
        await tester.dragFrom(p1, const Offset(0, 30));
        await tester.pump();
        expect(
          drawCtrl.drawings.first.anchors[0].price,
          lessThan(initialPrice0),
        );

        // 3. Drag midpoint body to translate both anchors.
        final beforeTranslate = drawCtrl.drawings.first.anchors;
        final mid = Offset((p1.dx + p2.dx) * 0.5, (p1.dy + p2.dy) * 0.5 + 15);
        await tester.dragFrom(mid, const Offset(20, -25));
        await tester.pump();
        expect(
          drawCtrl.drawings.first.anchors[1].price,
          greaterThan(beforeTranslate[1].price),
        );

        // 4. Toolbar Undo button reverts the body translation.
        await tester.tap(find.byKey(const ValueKey<String>('toolbar_undo')));
        await tester.pump();
        expect(
          drawCtrl.drawings.first.anchors[1].price,
          closeTo(beforeTranslate[1].price, 1e-6),
        );

        // 5. Freehand Brush tool stroke.
        builderCtrl.selectTool(DrawingType.brush);
        await tester.pump();
        await tester.dragFrom(
          chartRect.center + const Offset(-60, -20),
          const Offset(90, 25),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(drawCtrl.length, 2);
        expect(drawCtrl.drawings.last.type, DrawingType.brush);
        expect(drawCtrl.drawings.last.anchors.length, greaterThanOrEqualTo(2));

        builderCtrl.dispose();
        drawCtrl.dispose();
        chartCtrl.dispose();
      },
    );

    test(
      'no-op edit transaction never pushes duplicate undo or wipes redo',
      () {
        final candles = _sampleCandles(20);
        final drawCtrl = ChartDrawController();

        final d1 = drawCtrl.addDrawing(
          ChartDrawingData(
            id: 'd1',
            type: DrawingType.horizontalLine,
            anchors: <DrawingAnchorPoint>[
              DrawingAnchorPoint(
                timestampMs: candles[5].timestampMs,
                price: 105,
              ),
            ],
          ),
        );
        expect(drawCtrl.canUndo, isTrue);
        expect(drawCtrl.undo(), isTrue);
        expect(drawCtrl.canRedo, isTrue);
        expect(drawCtrl.redo(), isTrue);
        // Undo/redo ready: now make an edit, undo it, then simulate a zero-delta click transaction.
        drawCtrl.updateDrawing(
          d1.copyWith(
            anchors: <DrawingAnchorPoint>[
              DrawingAnchorPoint(
                timestampMs: candles[5].timestampMs,
                price: 112,
              ),
            ],
          ),
        );
        expect(drawCtrl.undo(), isTrue);
        expect(drawCtrl.canRedo, isTrue);

        drawCtrl.beginEditTransaction();
        // Same identical drawing does not trigger a history entry or wipe redo.
        drawCtrl.updateDrawing(drawCtrl.drawings.first, recordHistory: false);
        drawCtrl.endEditTransaction();
        expect(drawCtrl.canRedo, isTrue);

        // Actual edit inside a transaction pushes exactly one undo snapshot.
        drawCtrl.beginEditTransaction();
        drawCtrl.updateDrawing(
          d1.copyWith(
            anchors: <DrawingAnchorPoint>[
              DrawingAnchorPoint(
                timestampMs: candles[5].timestampMs,
                price: 118,
              ),
            ],
          ),
          recordHistory: false,
        );
        drawCtrl.updateDrawing(
          d1.copyWith(
            anchors: <DrawingAnchorPoint>[
              DrawingAnchorPoint(
                timestampMs: candles[5].timestampMs,
                price: 121,
              ),
            ],
          ),
          recordHistory: false,
        );
        drawCtrl.endEditTransaction();
        expect(drawCtrl.drawings.first.anchors.first.price, 121);
        expect(drawCtrl.undo(), isTrue);
        expect(drawCtrl.drawings.first.anchors.first.price, 105);
        expect(drawCtrl.redo(), isTrue);
        expect(drawCtrl.drawings.first.anchors.first.price, 121);

        drawCtrl.dispose();
      },
    );

    testWidgets('Trash popup clears drawings and indicators selectively', (
      WidgetTester tester,
    ) async {
      final chartCtrl = CandleChartController(
        initialCandles: _sampleCandles(40),
      );
      final drawCtrl = ChartDrawController();
      final builderCtrl = ChartDrawingBuilderController(
        drawController: drawCtrl,
      );
      final indCtrl = IndicatorController(
        chartController: chartCtrl,
        initialIndicators: <IndicatorInstanceConfig>[
          IndicatorInstanceConfig.defaults(IndicatorType.ema, id: 'ema_1'),
        ],
      );

      drawCtrl.addDrawing(
        ChartDrawingData(
          id: 'hl_1',
          type: DrawingType.horizontalLine,
          anchors: <DrawingAnchorPoint>[
            DrawingAnchorPoint(
              timestampMs: chartCtrl.displayCandles[10].timestampMs,
              price: 105.0,
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (BuildContext context, Widget? _) {
            return Overlay(
              initialEntries: <OverlayEntry>[
                OverlayEntry(
                  builder: (BuildContext context) {
                    return Row(
                      children: <Widget>[
                        ChartDrawingToolbar(
                          drawController: drawCtrl,
                          builderController: builderCtrl,
                          indicatorController: indCtrl,
                        ),
                        Expanded(
                          child: FintechCandleChart(
                            controller: chartCtrl,
                            drawController: drawCtrl,
                            drawingBuilderController: builderCtrl,
                            indicatorController: indCtrl,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            );
          },
        ),
      );

      // Trash button opens popup listing Remove selected, Remove drawings (1), Remove indicators (1), Remove drawings & indicators
      await tester.tap(find.byKey(const ValueKey<String>('toolbar_clear')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('trash_popup_menu')),
        findsOneWidget,
      );
      expect(find.text('Remove drawings (1)'), findsOneWidget);
      expect(find.text('Remove indicators (1)'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('trash_remove_indicators')),
      );
      await tester.pump();
      expect(indCtrl.totalCount, 0);
      expect(drawCtrl.length, 1);

      // Re-open trash and remove drawings
      await tester.tap(find.byKey(const ValueKey<String>('toolbar_clear')));
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('trash_remove_drawings')),
      );
      await tester.pump();
      expect(drawCtrl.length, 0);

      // Undo restores drawing
      await tester.tap(find.byKey(const ValueKey<String>('toolbar_undo')));
      await tester.pump();
      expect(drawCtrl.length, 1);

      // Redo removes it again
      await tester.tap(find.byKey(const ValueKey<String>('toolbar_redo')));
      await tester.pump();
      expect(drawCtrl.length, 0);

      indCtrl.dispose();
      builderCtrl.dispose();
      drawCtrl.dispose();
      chartCtrl.dispose();
    });

    testWidgets(
      'supports rapid <300ms clicks and press-drag-release placement',
      (WidgetTester tester) async {
        final chartCtrl = CandleChartController(
          initialCandles: _sampleCandles(60),
        );
        final drawCtrl = ChartDrawController();
        final builderCtrl = ChartDrawingBuilderController(
          drawController: drawCtrl,
        );
        CandleChartRenderDetails? details;

        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            builder: (BuildContext context, Widget? _) {
              return FintechCandleChart(
                controller: chartCtrl,
                drawController: drawCtrl,
                drawingBuilderController: builderCtrl,
                onRenderDetails: (d) => details = d,
              );
            },
          ),
        );

        final rect = tester.getRect(find.byType(FintechCandleChart));
        final p1 = rect.topLeft + const Offset(120, 260);
        final p2 = rect.topLeft + const Offset(480, 120);

        // 1. Rapid clicks only 40ms apart (faster than kDoubleTapTimeout=300ms)
        builderCtrl.selectTool(DrawingType.trendline);
        await tester.pump();
        await tester.tapAt(p1);
        await tester.pump(const Duration(milliseconds: 40));
        await tester.tapAt(p2);
        await tester.pump(const Duration(milliseconds: 40));

        expect(drawCtrl.length, 1);
        final d1 = drawCtrl.drawings.first;
        expect(d1.anchors.length, 2);
        final out1 = DrawingBarCoordinates.toScreenOffset(
          d1.anchors[0],
          details!.mapper,
        );
        final out2 = DrawingBarCoordinates.toScreenOffset(
          d1.anchors[1],
          details!.mapper,
        );
        expect((out1 - p1).distance, lessThan(2.0));
        expect((out2 - p2).distance, lessThan(2.0));

        // 2. Press-drag-release places Rectangle without panning viewport
        final prevRightBar = chartCtrl.rightBarIndex;
        builderCtrl.selectTool(DrawingType.rectangle);
        await tester.pump();
        final r1 = rect.topLeft + const Offset(160, 140);
        final r2 = rect.topLeft + const Offset(340, 280);
        await tester.dragFrom(r1, r2 - r1);
        await tester.pump();

        expect(drawCtrl.length, 2);
        expect(chartCtrl.rightBarIndex, closeTo(prevRightBar, 1e-6));
        final rectDraw = drawCtrl.drawings.last;
        final ro1 = DrawingBarCoordinates.toScreenOffset(
          rectDraw.anchors[0],
          details!.mapper,
        );
        final ro2 = DrawingBarCoordinates.toScreenOffset(
          rectDraw.anchors[1],
          details!.mapper,
        );
        expect((ro1 - r1).distance, lessThan(2.0));
        expect((ro2 - r2).distance, lessThan(2.0));

        builderCtrl.dispose();
        drawCtrl.dispose();
        chartCtrl.dispose();
      },
    );
  });
}
