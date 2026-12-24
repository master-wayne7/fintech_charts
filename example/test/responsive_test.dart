import 'package:fintech_charts/fintech_charts.dart';
import 'package:fintech_charts_example/main.dart';
import 'package:fintech_charts_example/src/sidebar/sidebar_panel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

Future<void> _open(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const FintechChartsDemoApp());
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pump();
  await tester.tap(_key(key));
  await tester.pump();
}

/// Opens a panel, then closes it with its backdrop.
Future<void> _openAndClose(
  WidgetTester tester,
  String button, {
  String? expected,
}) async {
  await _tap(tester, button);
  expect(_key('modal_backdrop'), findsOneWidget, reason: button);
  if (expected != null) expect(_key(expected), findsOneWidget);
  expect(tester.takeException(), isNull, reason: '$button at this size');
  final backdrop = tester.getRect(_key('modal_backdrop'));
  // Sheets cover the bottom, or the left on a phone held sideways.
  await tester.tapAt(backdrop.topRight + const Offset(-2, 2));
  await tester.pump();
  expect(_key('modal_backdrop'), findsNothing, reason: 'closing $button');
}

void main() {
  // Any overflow or layout error fails these tests.
  for (final size in const <Size>[
    Size(320, 568), // small phone
    Size(390, 844), // phone
    Size(430, 932), // large phone
    Size(844, 390), // phone, sideways
    Size(568, 320), // small phone, sideways
    Size(600, 960), // small tablet
  ]) {
    testWidgets('mobile layout fits ${size.width}x${size.height}', (
      WidgetTester tester,
    ) async {
      await _open(tester, size);
      final sideways = size.width > size.height;
      expect(_key('mob_tab_chart'), sideways ? findsNothing : findsOneWidget);
      expect(_key('layout_menu_btn'), findsNothing);

      for (final panel in <String, String>{
        if (!sideways) 'mob_card_range': 'mob_sheet_range',
        'mob_card_interval': 'mob_sheet_interval',
        'mob_card_indicator': 'indicators_modal',
        'mob_card_drawing': 'mob_sheet_drawing',
        'mob_card_layout': 'mob_sheet_layout',
        'mob_more_btn': 'mob_sheet_more',
        'lab_menu_btn': 'lab_popover',
        'tray_symbol_search': 'symbol_search_modal',
      }.entries) {
        await _openAndClose(tester, panel.key, expected: panel.value);
      }
      await _openAndClose(tester, 'mob_card_settings');

      for (final tab in <String>[
        'option_chain',
        'watchlist',
        'scanners',
        'layers',
        'data',
        if (!sideways) 'chart',
      ]) {
        if (sideways) {
          await _tap(tester, 'mob_more_btn');
          await _tap(tester, 'more_tab_$tab');
          // Beside the chart if there is room, instead of it if not.
          expect(find.byType(SidebarPanel), findsOneWidget);
          expect(
            find.byType(FintechCandleChart),
            size.width > 700 ? findsOneWidget : findsNothing,
          );
        } else {
          await _tap(tester, 'mob_tab_$tab');
        }
        expect(tester.takeException(), isNull, reason: tab);
      }

      if (sideways) await _tap(tester, 'mob_back_btn');
      expect(find.byType(SidebarPanel), findsNothing);

      for (final (layout, panes) in <(String, int)>[
        ('layout_2', 2),
        ('layout_4', 4),
        ('layout_1', 1),
      ]) {
        await _tap(tester, 'mob_card_layout');
        await _tap(tester, layout);
        final charts = find.byType(FintechCandleChart);
        expect(charts, findsNWidgets(panes));
        expect(tester.takeException(), isNull, reason: layout);
        if (panes == 2) {
          final first = tester.getRect(charts.first);
          final second = tester.getRect(charts.last);
          if (sideways) {
            expect(second.left, greaterThanOrEqualTo(first.right));
          } else {
            expect(second.top, greaterThanOrEqualTo(first.bottom));
          }
          expect(second.size.shortestSide, greaterThan(100));
        }
      }

      await _tap(tester, 'mob_fullscreen_btn');
      expect(_key('mob_tab_chart'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in const <Size>[
    Size(768, 1024), // tablet
    Size(1024, 600), // small laptop
    Size(1440, 900), // desktop
    Size(2560, 1440), // large monitor
  ]) {
    testWidgets('desktop layout fits ${size.width}x${size.height}', (
      WidgetTester tester,
    ) async {
      await _open(tester, size);
      expect(_key('layout_menu_btn'), findsOneWidget);
      expect(_key('mob_tab_chart'), findsNothing);

      expect(
        tester.getSize(find.byType(FintechCandleChart)).width,
        greaterThan(size.width / 2),
      );

      await _openAndClose(tester, 'lab_menu_btn', expected: 'lab_popover');
      await _openAndClose(tester, 'tray_symbol_search');
      await _openAndClose(tester, 'tray_compare');
      await _openAndClose(tester, 'tray_indicators');
      await _openAndClose(tester, 'tray_canvas_settings');
      await _tap(tester, 'tf_custom_toggle');

      for (final tab in <String>[
        'watchlist',
        'scanners',
        'option_chain',
        'layers',
        'data_window',
      ]) {
        await _tap(tester, 'rail_$tab');
        expect(tester.takeException(), isNull, reason: tab);
      }

      for (final (layout, panes) in <(String, int)>[
        ('layout_2', 2),
        ('layout_4', 4),
        ('layout_1', 1),
      ]) {
        await _tap(tester, 'layout_menu_btn');
        await _tap(tester, layout);
        expect(find.byType(FintechCandleChart), findsNWidgets(panes));
        expect(tester.takeException(), isNull, reason: layout);
      }
    });
  }

  testWidgets('the layout choice survives resizing and rotating', (
    WidgetTester tester,
  ) async {
    await _open(tester, const Size(1440, 900));
    await _tap(tester, 'layout_menu_btn');
    await _tap(tester, 'layout_4');
    for (final size in const <Size>[
      Size(390, 844),
      Size(844, 390),
      Size(390, 844),
      Size(1440, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pump();
      expect(find.byType(FintechCandleChart), findsNWidgets(4));
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });

  testWidgets('four charts on a phone show a useful number of candles', (
    WidgetTester tester,
  ) async {
    await _open(tester, const Size(390, 844));
    await _tap(tester, 'mob_card_layout');
    await _tap(tester, 'layout_4');
    for (final chart in tester.widgetList<FintechCandleChart>(
      find.byType(FintechCandleChart),
    )) {
      final c = chart.controller;
      final plot = 390 / 2 - c.config.yAxisWidth;
      final margin = c.rightBarIndex - (c.displayCandles.length - 1);
      expect(plot / c.barSpacing - margin, greaterThan(20));
    }
    // This is their normal view, so no pill offers to reset it.
    expect(_key('floating_nav_pill'), findsNothing);
  });

  testWidgets('phone charts scroll together only when linked', (
    WidgetTester tester,
  ) async {
    await _open(tester, const Size(390, 844));
    await _tap(tester, 'mob_card_layout');
    expect(_key('layout_link_time'), findsNothing);
    await _tap(tester, 'layout_2');
    bool linked() => tester
        .widget<FintechMultiChartGrid>(find.byType(FintechMultiChartGrid))
        .syncViewport;
    expect(linked(), isFalse);
    await _tap(tester, 'mob_card_layout');
    await _tap(tester, 'layout_link_time');
    expect(linked(), isTrue);
  });
}
