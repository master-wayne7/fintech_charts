import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _makeMultiDayCandles({int count = 40}) {
  // Start late afternoon Day 1 so bars cross midnight into Day 2 (NSE IST).
  final day1Start = DateTime.utc(2025, 3, 10, 9, 40).millisecondsSinceEpoch;
  return List<Candle>.generate(count, (int i) {
    final dayJump = i >= 15 ? const Duration(hours: 18).inMilliseconds : 0;
    final base = 250.0 + (i % 10) * 1.2;
    return Candle(
      timestampMs: day1Start + i * Timeframe.m5.durationMs + dayJump,
      open: base,
      high: base + 2.5,
      low: base - 2.0,
      close: base + (i.isEven ? 1.0 : -0.8),
      volume: 1000.0 + i * 25.0,
    );
  });
}

void main() {
  group('ScriptEngine & RenderCandleChart Visual Parity', () {
    test('ScriptEngine runs exact ta.* and input.* template cleanly', () {
      const scriptTemplate = '''
indicator("My Script", overlay=true)
len = input.int(20, "Length")
src = input.source(close, "Source")
emaValue = ta.ema(src, len)
plot(emaValue, "EMA", color.blue, 2)
''';
      final res = ScriptEngine.run(
        source: scriptTemplate,
        candles: _makeMultiDayCandles(count: 40),
      );
      expect(res.title, 'My Script');
      expect(res.overlay, isTrue);
      expect(res.output.series.length, 1);
      expect(res.output.series.single.label, 'EMA');
      expect(res.output.series.single.values[18], isNull);
      expect(res.output.series.single.values[19], isNotNull);
    });

    test('RenderCandleChart.formatBarCountdown formats MM:SS and HH:MM:SS', () {
      expect(RenderCandleChart.formatBarCountdown(125000), '02:05');
      expect(RenderCandleChart.formatBarCountdown(3665000), '01:01:05');
      expect(RenderCandleChart.formatBarCountdown(-500), '00:00');
    });
  });

  group('Dynamic Cursors, Context Menu, Hover Pill & Crosshair + Menu', () {
    testWidgets(
      'switches cursor per region, reveals floating nav pill, opens context menu and crosshair + menu',
      (WidgetTester tester) async {
        final candles = _makeMultiDayCandles(count: 40);
        final chartCtrl = CandleChartController(
          initialCandles: candles,
          timeframe: Timeframe.m5,
          config: const CandleChartConfig(
            showSessionBreaks: true,
            showBarCountdown: true,
            showHighLowLabels: true,
            showVolumeOverlay: true,
          ),
        );
        final drawCtrl = ChartDrawController(
          initialDrawings: <ChartDrawingData>[
            ChartDrawingData(
              id: 'hline-hover',
              type: DrawingType.horizontalLine,
              anchors: <DrawingAnchorPoint>[
                DrawingAnchorPoint(
                  timestampMs: candles[20].timestampMs,
                  price: candles[20].close,
                ),
              ],
            ),
          ],
        );
        final crossCtrl = CrossHairController();
        double? alertPrice;
        var openedSettings = false;
        var openedIndicators = false;
        CandleChartRenderDetails? details;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 900,
              height: 520,
              child: FintechCandleChart(
                controller: chartCtrl,
                crossHairController: crossCtrl,
                drawController: drawCtrl,
                onCreateAlertAtPrice: (double p) => alertPrice = p,
                onOpenChartSettings: () => openedSettings = true,
                onOpenIndicators: () => openedIndicators = true,
                onRenderDetails: (CandleChartRenderDetails d) => details = d,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(details, isNotNull);

        // 1. Mouse hover switches cursor cleanly and reveals floating nav pill
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(
          location: details!.plotRect.topCenter + const Offset(0, 20),
        );
        addTearDown(mouse.removePointer);
        await tester.pump();

        expect(
          RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
          SystemMouseCursors.precise,
        );
        expect(
          find.byKey(const ValueKey<String>('floating_nav_pill')),
          findsOneWidget,
        );

        // Hover over Y-axis -> resizeUpDown
        await mouse.moveTo(details!.yAxisRect.center);
        await tester.pump();
        expect(
          RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
          SystemMouseCursors.resizeUpDown,
        );

        // Hover over X-axis -> resizeLeftRight
        await mouse.moveTo(details!.xAxisRect.center);
        await tester.pump();
        expect(
          RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
          SystemMouseCursors.resizeLeftRight,
        );

        // Hover over placed horizontal line -> grab
        final lineY = details!.viewport.yForPrice(candles[20].close);
        await mouse.moveTo(Offset(details!.plotRect.center.dx, lineY));
        await tester.pump();
        expect(
          RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
          SystemMouseCursors.grab,
        );

        // 2. Floating nav pill zoom + reveals nav_reset, then Reset restores view
        await tester.tap(find.byKey(const ValueKey<String>('nav_zoom_in')));
        await tester.pump();
        expect(find.byKey(const ValueKey<String>('nav_reset')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey<String>('nav_reset')));
        await tester.pump();
        expect(chartCtrl.isViewportModified, isFalse);

        // 3. Click Crosshair `+` badge -> opens 2-item Crosshair Action Menu
        crossCtrl.updateFromLocalPosition(
          Offset(details!.plotRect.center.dx, details!.plotRect.top + 80),
          details!,
        );
        await tester.pump();
        final plusRect = crossCtrl.quickOrderButtonRect!;
        await tester.tapAt(plusRect.center);
        await tester.pump(const Duration(milliseconds: 350));

        expect(
          find.byKey(const ValueKey<String>('crosshair_action_menu')),
          findsOneWidget,
        );
        await tester.tap(find.textContaining('Create Alert @'));
        await tester.pump();
        expect(alertPrice, isNotNull);

        // 4. Secondary mouse click (right-click) opens chart context menu
        final rightMouse = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await rightMouse.down(details!.plotRect.center);
        await rightMouse.up();
        addTearDown(rightMouse.removePointer);
        await tester.pump();

        expect(
          find.byKey(const ValueKey<String>('chart_context_menu')),
          findsOneWidget,
        );
        await tester.tap(find.text('Chart Settings'));
        await tester.pump();
        expect(openedSettings, isTrue);

        // Trigger second right-click for Indicators
        await rightMouse.down(details!.plotRect.center);
        await rightMouse.up();
        await tester.pump();
        await tester.tap(find.text('Indicators'));
        await tester.pump();
        expect(openedIndicators, isTrue);

        crossCtrl.dispose();
        drawCtrl.dispose();
        chartCtrl.dispose();
      },
    );
  });

  group('Terminal Shortcuts & Multi-Chart 1-8 Grid', () {
    testWidgets(
      'ChartDrawingShortcuts handles Alt+T/H, Arrow nudge/pan, Ctrl+C/V, Ctrl+ArrowUp zoom, Alt+R reset, and /',
      (WidgetTester tester) async {
        final candles = _makeMultiDayCandles(count: 40);
        final chartCtrl = CandleChartController(
          initialCandles: candles,
          timeframe: Timeframe.m5,
        );
        final drawCtrl = ChartDrawController();
        final builderCtrl = ChartDrawingBuilderController(
          drawController: drawCtrl,
        );
        final crossCtrl = CrossHairController();
        var indicatorTriggered = false;
        CandleChartRenderDetails? details;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: ChartDrawingShortcuts(
              drawController: drawCtrl,
              builderController: builderCtrl,
              chartController: chartCtrl,
              crossHairController: crossCtrl,
              detailsProvider: () => details,
              onOpenIndicators: () => indicatorTriggered = true,
              child: SizedBox(
                width: 800,
                height: 450,
                child: FintechCandleChart(
                  controller: chartCtrl,
                  crossHairController: crossCtrl,
                  drawController: drawCtrl,
                  drawingBuilderController: builderCtrl,
                  onRenderDetails: (CandleChartRenderDetails d) => details = d,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Focus chart subtree by tapping it.
        await tester.tapAt(details!.plotRect.center);
        await tester.pump(const Duration(milliseconds: 350));

        // `/` triggers Indicators callback
        await tester.sendKeyEvent(LogicalKeyboardKey.slash);
        await tester.pump();
        expect(indicatorTriggered, isTrue);

        // Alt + T selects Trendline
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pump();
        expect(builderCtrl.activeTool, DrawingType.trendline);
        builderCtrl.cancel();

        // Alt + H with active crosshair drops Horizontal Line immediately
        crossCtrl.updateFromLocalPosition(details!.plotRect.center, details!);
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pump();
        expect(drawCtrl.length, 1);
        expect(drawCtrl.selectedDrawing!.type, DrawingType.horizontalLine);

        // ArrowUp nudges selected drawing higher
        final beforeY = drawCtrl.selectedDrawing!.anchors.single.price;
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pump();
        expect(
          drawCtrl.selectedDrawing!.anchors.single.price,
          greaterThan(beforeY),
        );

        // Ctrl + C & Ctrl + V duplicates selected drawing
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        expect(drawCtrl.length, 2);

        // Ctrl + ArrowUp zooms chart X
        final beforeSpacing = chartCtrl.barSpacing;
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        expect(chartCtrl.barSpacing, greaterThan(beforeSpacing));

        // Alt + R resets view
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pump();
        expect(
          chartCtrl.barSpacing,
          closeTo(chartCtrl.config.defaultBarSpacing, 1e-6),
        );

        crossCtrl.dispose();
        builderCtrl.dispose();
        drawCtrl.dispose();
        chartCtrl.dispose();
      },
    );

    testWidgets(
      'FintechMultiChartGrid renders 4 panes, syncs viewports, and maximizes/restores panes',
      (WidgetTester tester) async {
        final candles = _makeMultiDayCandles(count: 35);
        final c0 = CandleChartController(initialCandles: candles);
        final c1 = CandleChartController(initialCandles: candles);
        final c2 = CandleChartController(initialCandles: candles);
        final c3 = CandleChartController(initialCandles: candles);

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 1000,
              height: 600,
              child: FintechMultiChartGrid(
                preset: ChartGridPreset.grid4,
                syncViewport: true,
                panes: <ChartGridPaneData>[
                  ChartGridPaneData(
                    id: 'p0',
                    controller: c0,
                    symbolLabel: 'NIFTY',
                  ),
                  ChartGridPaneData(
                    id: 'p1',
                    controller: c1,
                    symbolLabel: 'SENSEX',
                  ),
                  ChartGridPaneData(
                    id: 'p2',
                    controller: c2,
                    symbolLabel: 'BANKNIFTY',
                  ),
                  ChartGridPaneData(
                    id: 'p3',
                    controller: c3,
                    symbolLabel: 'FINNIFTY',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(FintechCandleChart), findsNWidgets(4));

        c0.zoomX(1.25, plotRect: const Rect.fromLTWH(0, 0, 400, 260));
        await tester.pump();
        expect(c1.barSpacing, closeTo(c0.barSpacing, 1e-4));
        expect(c3.barSpacing, closeTo(c0.barSpacing, 1e-4));

        // Maximize pane p0 -> only 1 FintechCandleChart displayed
        await tester.tap(find.byKey(const ValueKey<String>('grid_max_p0')));
        await tester.pump();
        expect(find.byType(FintechCandleChart), findsOneWidget);

        // Restore -> all 4 back
        await tester.tap(find.byKey(const ValueKey<String>('grid_max_p0')));
        await tester.pump();
        expect(find.byType(FintechCandleChart), findsNWidgets(4));

        c0.dispose();
        c1.dispose();
        c2.dispose();
        c3.dispose();
      },
    );

    testWidgets(
      'CrossHair isSynced flag, ChartTopTray style dropdown, Favorites bar & OHLC V/Chg work',
      (WidgetTester tester) async {
        final candles = _makeMultiDayCandles(count: 30);
        final ctrl = CandleChartController(initialCandles: candles);
        final cross = CrossHairController();
        final drawCtrl = ChartDrawController();
        final builderCtrl = ChartDrawingBuilderController(
          drawController: drawCtrl,
        );
        CandleChartRenderDetails? details;

        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            pageRouteBuilder:
                <T>(RouteSettings settings, WidgetBuilder builder) {
                  return PageRouteBuilder<T>(
                    settings: settings,
                    pageBuilder: (BuildContext ctx, _, _) => builder(ctx),
                  );
                },
            home: Column(
              children: <Widget>[
                ChartTopTray(controller: ctrl, symbolLabel: 'NIFTY'),
                Expanded(
                  child: Row(
                    children: <Widget>[
                      ChartDrawingToolbar(
                        drawController: drawCtrl,
                        builderController: builderCtrl,
                      ),
                      Expanded(
                        child: FintechCandleChart(
                          controller: ctrl,
                          crossHairController: cross,
                          showInlineOhlc: true,
                          onRenderDetails: (CandleChartRenderDetails d) =>
                              details = d,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        // OHLCV HUD shows V and %chg tags
        expect(find.textContaining('V:', findRichText: true), findsOneWidget);
        expect(
          find.textContaining('%chg:', findRichText: true),
          findsOneWidget,
        );

        // Synced crosshair sets isSynced == true; local hover sets isSynced == false
        cross.updateFromSyncedTimestamp(
          timestampMs: candles[10].timestampMs,
          details: details!,
        );
        expect(cross.state.isActive, isTrue);
        expect(cross.state.isSynced, isTrue);

        cross.updateFromLocalPosition(details!.plotRect.center, details!);
        expect(cross.state.isActive, isTrue);
        expect(cross.state.isSynced, isFalse);

        // ChartTopTray style dropdown opens and switches to Area
        await tester.tap(
          find.byKey(const ValueKey<String>('tray_cycle_chart_type')),
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey<String>('chart_style_dropdown')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('chart_style_area')),
        );
        await tester.pump();
        expect(ctrl.chartType, CandleChartType.area);

        // Toggle Favorites Quick Bar & select favorite tool
        await tester.tap(
          find.byKey(const ValueKey<String>('toolbar_favorites')),
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey<String>('favorites_quick_bar')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('fav_tool_fibonacciRetracement')),
        );
        await tester.pump();
        expect(builderCtrl.activeTool, DrawingType.fibonacciRetracement);

        builderCtrl.dispose();
        drawCtrl.dispose();
        cross.dispose();
        ctrl.dispose();
      },
    );

    testWidgets(
      'Touch long-press pins crosshair, axis pills scrub X/Y independently, + opens alert/hline menu & touch drawing cursor glides smoothly',
      (WidgetTester tester) async {
        final candles = _makeMultiDayCandles(count: 40);
        final ctrl = CandleChartController(initialCandles: candles);
        final cross = CrossHairController();
        final drawCtrl = ChartDrawController();
        final builderCtrl = ChartDrawingBuilderController(
          drawController: drawCtrl,
        );
        CandleChartRenderDetails? details;
        double? alertedPrice;

        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            pageRouteBuilder:
                <T>(RouteSettings settings, WidgetBuilder builder) {
                  return PageRouteBuilder<T>(
                    settings: settings,
                    pageBuilder: (BuildContext ctx, _, _) => builder(ctx),
                  );
                },
            home: SizedBox(
              width: 390,
              height: 360,
              child: FintechCandleChart(
                controller: ctrl,
                crossHairController: cross,
                drawController: drawCtrl,
                drawingBuilderController: builderCtrl,
                onCreateAlertAtPrice: (double p) => alertedPrice = p,
                onRenderDetails: (CandleChartRenderDetails d) => details = d,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(details, isNotNull);

        // 1. Long-press pins crosshair and stays visible after finger lifts
        final center = details!.plotRect.center;
        final touchGesture = await tester.startGesture(
          center,
          kind: PointerDeviceKind.touch,
        );
        await tester.pump(const Duration(milliseconds: 350));
        await touchGesture.moveBy(const Offset(24, -18));
        await tester.pump();
        await touchGesture.up();
        await tester.pump();

        expect(cross.isActive, isTrue);
        expect(cross.xAxisPillRect, isNotNull);
        expect(cross.yAxisPillRect, isNotNull);
        final pinnedXBefore = cross.state.position.dx;
        final pinnedYBefore = cross.state.position.dy;
        final pinnedPriceBefore = cross.state.snappedPrice;

        // 2. Dragging X-axis pill moves only vertical bar/time, leaving Y price unchanged
        final xDrag = await tester.startGesture(
          cross.xAxisPillRect!.center,
          kind: PointerDeviceKind.touch,
        );
        await xDrag.moveBy(const Offset(-45, 0));
        await tester.pump();
        await xDrag.up();
        await tester.pump();
        expect(cross.state.position.dy, closeTo(pinnedYBefore, 0.5));
        expect(cross.state.snappedPrice, closeTo(pinnedPriceBefore, 1e-6));
        expect(cross.state.position.dx, lessThan(pinnedXBefore - 10));
        final xAfterXDrag = cross.state.position.dx;

        // 3. Dragging Y-axis pill moves only horizontal price, leaving X bar unchanged
        final yDrag = await tester.startGesture(
          cross.yAxisPillRect!.center,
          kind: PointerDeviceKind.touch,
        );
        await yDrag.moveBy(const Offset(0, -30));
        await tester.pump();
        await yDrag.up();
        await tester.pump();
        expect(cross.state.position.dx, closeTo(xAfterXDrag, 0.5));
        expect(cross.state.snappedPrice, greaterThan(pinnedPriceBefore));

        // 4. Tapping + badge opens Create Alert / Draw H-Line menu
        expect(cross.quickOrderButtonRect, isNotNull);
        await tester.tapAt(cross.quickOrderButtonRect!.center);
        await tester.pump();
        expect(
          find.byKey(const ValueKey<String>('crosshair_action_menu')),
          findsOneWidget,
        );
        await tester.tap(find.textContaining('Create Alert @'));
        await tester.pump();
        expect(alertedPrice, isNotNull);

        // 5. Multi-point touch drawing allows cursor drag without premature commit, then tap-tap-tap completes Fib Extension
        builderCtrl.selectTool(DrawingType.fibonacciExtension);
        await tester.pump();
        final drawDrag = await tester.startGesture(
          details!.plotRect.center,
          kind: PointerDeviceKind.touch,
        );
        await drawDrag.moveBy(const Offset(-50, 20));
        await tester.pump();
        await drawDrag.up();
        await tester.pump();
        expect(drawCtrl.length, 0);

        await tester.tapAt(details!.plotRect.center + const Offset(-60, 20));
        await tester.pump();
        expect(builderCtrl.draftAnchors.length, 1);

        await tester.tapAt(details!.plotRect.center + const Offset(0, -30));
        await tester.pump();
        expect(builderCtrl.draftAnchors.length, 2);

        await tester.tapAt(details!.plotRect.center + const Offset(50, 10));
        await tester.pump();
        expect(drawCtrl.length, 1);
        expect(drawCtrl.drawings.first.type, DrawingType.fibonacciExtension);

        builderCtrl.dispose();
        drawCtrl.dispose();
        cross.dispose();
        ctrl.dispose();
      },
    );
  });
}
