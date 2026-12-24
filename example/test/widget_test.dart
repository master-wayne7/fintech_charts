import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fintech_charts_example/main.dart';

void main() {
  testWidgets(
    'FintechChartsDemoApp renders terminal, Symbol Search, Style dropdown, Watchlist/Scanners, Option Chain, and Drawing Toolbar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const FintechChartsDemoApp());
      await tester.pump();

      expect(find.textContaining('fintech_charts Studio'), findsOneWidget);
      expect(find.text('NIFTY50 Option Chain'), findsOneWidget);
      // Clean initial chart with NO forced ATR/RSI sub-pane line charts
      expect(find.byType(SubChartIndicatorPane), findsNothing);

      // Quick Buy button places order cleanly
      await tester.tap(find.byKey(const ValueKey<String>('btn_quick_buy')));
      await tester.pump();
      expect(find.textContaining('Placed BUY LMT'), findsOneWidget);

      // Test interactive Option Chain controls: sort, expiry switch, call focus
      await tester.tap(find.byKey(const ValueKey<String>('opt_strike_sort')));
      await tester.pump();
      expect(find.text('STRIKE ↓'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('opt_strike_sort')));
      await tester.pump();
      expect(find.text('STRIKE ↑'), findsOneWidget);

      // Open Chart Style dropdown and pick Heikin Ashi
      await tester.tap(
        find.byKey(const ValueKey<String>('tray_cycle_chart_type')),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('chart_style_dropdown')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('chart_style_heikinAshi')),
      );
      await tester.pump();

      // Open Symbol Search modal, pick BANKNIFTY, then re-open & dismiss with Escape
      await tester.tap(
        find.byKey(const ValueKey<String>('tray_symbol_search')),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('symbol_search_modal')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('sym_pick_BANKNIFTY')),
      );
      await tester.pump();
      expect(find.textContaining('BANKNIFTY'), findsAtLeastNWidgets(1));

      await tester.tap(
        find.byKey(const ValueKey<String>('tray_symbol_search')),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('symbol_search_modal')),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('symbol_search_modal')),
        findsNothing,
      );

      // Switch right sidebar rail tabs: Watchlist & Scanners & back to Option Chain
      await tester.tap(find.byKey(const ValueKey<String>('rail_watchlist')));
      await tester.pump();
      expect(find.text('Watchlist (Shift+W)'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('rail_scanners')));
      await tester.pump();
      expect(find.text('Intraday Scanners (Shift+C)'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('rail_option_chain')));
      await tester.pump();

      // Hover Put 25850 (94.50) and click Graph icon -> loads NIFTY 15 Dec 25850 Put
      final put25850 = find.byKey(const ValueKey<String>('opt_put_25850'));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(put25850));
      addTearDown(mouse.removePointer);
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey<String>('put_25850_graph')));
      await tester.pump();
      expect(
        find.textContaining('NIFTY 15 Dec 25850 Put'),
        findsAtLeastNWidgets(1),
      );

      // Open Trend Line Tools flyout on ChartDrawingToolbar (requires Overlay ancestor) and pick Trendline.
      await tester.tap(find.bySemanticsLabel('Trend Line Tools'));
      await tester.pump();
      expect(find.text('Trendline'), findsAtLeastNWidgets(1));
      await tester.tap(find.text('Trendline').last);
      await tester.pump();

      // Place 2 points of a Trendline, test Undo/Redo & Delete popup
      final chartBox = tester.getRect(find.byType(FintechCandleChart).first);
      await tester.tapAt(chartBox.center + const Offset(-60, 20));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tapAt(chartBox.center + const Offset(40, -20));
      await tester.pump(const Duration(milliseconds: 350));

      // Toolbar Undo removes the Trendline, Redo brings it back
      await tester.tap(find.byKey(const ValueKey<String>('toolbar_undo')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('toolbar_redo')));
      await tester.pump();

      // Trash icon opens Delete popup with Drawings & Indicators options, and Escape dismisses it
      await tester.tap(find.byKey(const ValueKey<String>('toolbar_clear')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('trash_popup_menu')),
        findsOneWidget,
      );
      expect(find.textContaining('Remove drawings'), findsOneWidget);
      expect(find.textContaining('Remove indicators'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('trash_popup_menu')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey<String>('toolbar_clear')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('trash_popup_menu')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('trash_remove_drawings')),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('trash_popup_menu')),
        findsNothing,
      );

      // Toggle Favorites Quick Bar & Magnet flyout
      await tester.tap(find.byKey(const ValueKey<String>('toolbar_favorites')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('favorites_quick_bar')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('toolbar_favorites')));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey<String>('toolbar_magnet')));
      await tester.pump();
      expect(find.text('Strong Magnet'), findsOneWidget);
      await tester.tap(find.text('Strong Magnet'));
      await tester.pump();

      // Switch to 2-Split and 4-Grid via Layout Menu
      await tester.tap(find.byKey(const ValueKey<String>('layout_menu_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('layout_2')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('layout_menu_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('layout_4')));
      await tester.pump();

      // Panes pan independently until Link time is switched on.
      FintechMultiChartGrid grid() => tester.widget<FintechMultiChartGrid>(
        find.byType(FintechMultiChartGrid),
      );
      expect(grid().syncViewport, isFalse);
      await tester.tap(find.byKey(const ValueKey<String>('layout_menu_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('layout_link_time')));
      await tester.pump();
      expect(grid().syncViewport, isTrue);
      await tester.tap(find.byKey(const ValueKey<String>('layout_menu_btn')));
      await tester.pump();

      // Inject faulty data via Lab Menu
      await tester.tap(find.byKey(const ValueKey<String>('lab_menu_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('btn_inject_fault')));
      await tester.pump();
      expect(
        find.textContaining('Fault injection test: NaN/Infinity dropped'),
        findsOneWidget,
      );

      // Toggle VPVR & % Scale & Bar Replay & Compare & Object Tree / Data Window
      await tester.tap(find.byKey(const ValueKey<String>('tray_vpvr')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('tray_scale_pct')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('tray_compare')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('compare_symbol_modal')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('cmp_row_BANKNIFTY')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey<String>('tray_replay')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('bar_replay_toolbar')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('replay_step_forward')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('replay_exit')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('bar_replay_toolbar')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey<String>('rail_layers')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('object_tree_panel')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey<String>('rail_data_window')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('data_window_panel')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FintechChartsDemoApp adapts cleanly to mobile portrait (390x844) without overflows',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const FintechChartsDemoApp());
      await tester.pump();

      // Mobile portrait starts on Chart tab with Range/Interval/Indicator/Drawing/Settings tiles
      expect(find.text('NIFTY50 Option Chain'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('mob_tab_chart')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('mob_card_drawing')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Open Drawing Tools bottom sheet, toggle toolbar, open Trash popup, close
      await tester.tap(find.byKey(const ValueKey<String>('mob_card_drawing')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('mob_sheet_drawing')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('mob_toggle_drawing_toolbar')),
      );
      await tester.pump();
      await tester.tapAt(const Offset(195, 100));
      await tester.pump();
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('toolbar_clear')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('toolbar_clear')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('trash_popup_menu')),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      // Open Range and Interval sheets cleanly without overflow
      await tester.tap(find.byKey(const ValueKey<String>('mob_card_range')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('mob_sheet_range')),
        findsOneWidget,
      );
      await tester.tap(find.text('5Y'));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey<String>('mob_card_interval')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('mob_sheet_interval')),
        findsOneWidget,
      );
      await tester.tap(find.text('15m'));
      await tester.pump();

      // Switch to Option Chain tab cleanly & verify Max Pain badge
      await tester.tap(
        find.byKey(const ValueKey<String>('mob_tab_option_chain')),
      );
      await tester.pump();
      expect(find.text('NIFTY50 Option Chain'), findsOneWidget);
      expect(find.text('Max Pain'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify mobile Layers (ObjectTree) & Data Window tabs
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('mob_tab_layers')),
      );
      await tester.tap(find.byKey(const ValueKey<String>('mob_tab_layers')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('object_tree_panel')),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('mob_tab_data')),
      );
      await tester.tap(find.byKey(const ValueKey<String>('mob_tab_data')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('data_window_panel')),
        findsOneWidget,
      );

      // Switch back to Chart tab and toggle Full screen
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('mob_tab_chart')),
      );
      await tester.tap(find.byKey(const ValueKey<String>('mob_tab_chart')));
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('mob_fullscreen_btn')),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey<String>('mob_tab_chart')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Range presets update header percentage change', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const FintechChartsDemoApp());
    await tester.pump();

    final pct1d = tester
        .widget<Text>(find.byKey(const ValueKey<String>('chart_header_pct')))
        .data!;
    await tester.tap(find.byKey(const ValueKey<String>('range_5D')));
    await tester.pump();
    final pct5d = tester
        .widget<Text>(find.byKey(const ValueKey<String>('chart_header_pct')))
        .data!;

    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey<String>('range_5D')),
              matching: find.text('5D'),
            ),
          )
          .style
          ?.fontWeight,
      FontWeight.w700,
    );
    expect(pct5d, isNot(equals(pct1d)));

    await tester.tap(find.byKey(const ValueKey<String>('range_All')));
    await tester.pump();
    final pctAll = tester
        .widget<Text>(find.byKey(const ValueKey<String>('chart_header_pct')))
        .data!;
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey<String>('range_All')),
              matching: find.text('All'),
            ),
          )
          .style
          ?.fontWeight,
      FontWeight.w700,
    );
    expect(pctAll, equals(pct5d));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Timeframe resampling preserves simulated live ticks', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const FintechChartsDemoApp());
    await tester.pump();

    final ltpBefore = tester
        .widget<Text>(find.byKey(const ValueKey<String>('chart_header_ltp')))
        .data!;

    // Start 500 Hz simulator, pump several timer frames, then turn stream off.
    await tester.tap(find.byKey(const ValueKey<String>('lab_menu_btn')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('stream_hz500')));
    await tester.pump(const Duration(milliseconds: 240));
    await tester.tap(find.byKey(const ValueKey<String>('stream_paused')));
    await tester.pump();
    // Dismiss Lab popover before interacting with timeframe chips.
    await tester.tap(find.byKey(const ValueKey<String>('lab_menu_btn')));
    await tester.pump();

    final ltpSimulated = tester
        .widget<Text>(find.byKey(const ValueKey<String>('chart_header_ltp')))
        .data!;
    expect(ltpSimulated, isNot(equals(ltpBefore)));

    // Switch 5m -> 15m and verify timeframe switched & simulated LTP preserved.
    await tester.tap(find.byKey(const ValueKey<String>('tf_15m')));
    await tester.pump();
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey<String>('tf_15m')),
              matching: find.text('15m'),
            ),
          )
          .style
          ?.fontWeight,
      FontWeight.w700,
    );
    final ltpAfter15m = tester
        .widget<Text>(find.byKey(const ValueKey<String>('chart_header_ltp')))
        .data!;
    expect(ltpAfter15m, equals(ltpSimulated));

    // Switch back 15m -> 5m and verify latest LTP remains intact.
    await tester.tap(find.byKey(const ValueKey<String>('tf_5m')));
    await tester.pump();
    final ltpAfter5m = tester
        .widget<Text>(find.byKey(const ValueKey<String>('chart_header_ltp')))
        .data!;
    expect(ltpAfter5m, equals(ltpSimulated));
    expect(tester.takeException(), isNull);
  });

  for (final width in <double>[760, 800, 1000]) {
    testWidgets('split layouts fit a ${width.toInt()}px wide window', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const FintechChartsDemoApp());
      await tester.pump();
      // Any overflow fails the test.
      for (final layout in <String>['layout_2', 'layout_4']) {
        await tester.tap(find.byKey(const ValueKey<String>('layout_menu_btn')));
        await tester.pump();
        await tester.tap(find.byKey(ValueKey<String>(layout)));
        await tester.pump();
      }
      expect(find.byType(FintechCandleChart), findsNWidgets(4));
    });
  }
}
