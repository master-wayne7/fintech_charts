import 'package:fintech_charts/fintech_charts.dart';
import 'package:fintech_charts_example/main.dart';
import 'package:fintech_charts_example/src/panels/panel_layer.dart';
import 'package:fintech_charts_example/src/state/workspace.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

void main() {
  Future<Workspace> open(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FintechChartsDemoApp());
    await tester.pump();
    return Workspace.of(tester.element(find.byType(PanelLayer)));
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(_key(key));
    await tester.pump();
    await tester.tap(_key(key));
    await tester.pump(const Duration(milliseconds: 250));
  }

  for (final (size, button) in const <(Size, String)>[
    (Size(390, 844), 'mob_card_indicator'),
    (Size(320, 568), 'mob_card_indicator'),
    (Size(844, 390), 'mob_card_indicator'),
    (Size(1440, 900), 'tray_indicators'),
  ]) {
    testWidgets('find, add, edit and remove at ${size.width.toInt()}px', (
      WidgetTester tester,
    ) async {
      final indicators = (await open(tester, size)).session.indicators
        ..clearAll();
      await tap(tester, button);
      final all = IndicatorType.values.length;
      expect(find.text('All · $all'), findsOneWidget);

      // Search and add.
      await tester.enterText(_key('ind_search'), 'keltner');
      await tester.pump();
      await tap(tester, 'add_ind_keltnerChannel');
      expect(indicators.configs.single.type, IndicatorType.keltnerChannel);
      expect(find.text('Added'), findsOneWidget);

      // Edit: changes show at once, Cancel undoes them.
      await tap(tester, 'ind_show_added');
      final before = indicators.configs.single;
      await tap(tester, 'edit_ind_${before.id}');
      await tap(tester, 'param_period_plus');
      await tap(tester, 'param_multiplier_plus');
      expect(indicators.configs.single.params, <String, num>{
        'period': 21,
        'multiplier': 1.6,
      });
      await tap(tester, 'ind_edit_cancel');
      expect(indicators.configs.single.params, before.params);

      // Done keeps them, Defaults resets them.
      await tap(tester, 'edit_ind_${before.id}');
      await tap(tester, 'param_period_minus');
      await tap(tester, 'ind_edit_style');
      await tap(tester, 'color_0_3');
      await tap(tester, 'ind_edit_done');
      final changed = indicators.configs.single;
      expect(changed.params['period'], 19);
      expect(changed.colors.first, isNot(before.colors.first));
      await tap(tester, 'edit_ind_${before.id}');
      await tap(tester, 'ind_edit_defaults');
      expect(indicators.configs.single.params, before.params);
      expect(indicators.configs.single.colors, before.colors);
      await tap(tester, 'ind_edit_done');

      await tap(tester, 'toggle_ind_${before.id}');
      expect(indicators.configs.single.visible, isFalse);
      await tap(tester, 'remove_ind_${before.id}');
      expect(indicators.configs, isEmpty);
      await tap(tester, 'ind_done');
      expect(_key('indicators_modal'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('tabs filter, and favourites are remembered', (
    WidgetTester tester,
  ) async {
    await open(tester, const Size(390, 844));
    await tap(tester, 'mob_card_indicator');
    expect(find.text('Favourites · 0'), findsOneWidget);
    await tester.enterText(_key('ind_search'), 'rsi');
    await tester.pump();
    await tap(tester, 'star_ind_rsi');
    await tap(tester, 'ind_tab_main');
    expect(_key('add_ind_rsi'), findsNothing);
    await tap(tester, 'ind_tab_sub');
    expect(_key('add_ind_rsi'), findsOneWidget);

    await tap(tester, 'ind_close');
    await tap(tester, 'mob_card_indicator');
    await tap(tester, 'ind_tab_favorites');
    expect(_key('add_ind_rsi'), findsOneWidget);
    expect(_key('add_ind_macd'), findsNothing);
  });

  testWidgets('a split adds to the selected chart', (
    WidgetTester tester,
  ) async {
    final session = (await open(tester, const Size(390, 844))).session;
    final [first, second, ...] = session.panes;
    final before = first.indicators.configs.length;
    final beforeSecond = second.indicators.configs.length;
    await tap(tester, 'mob_card_layout');
    await tap(tester, 'layout_2');
    await tester.tap(find.byType(FintechCandleChart).last);
    await tester.pump(const Duration(milliseconds: 400));
    await tap(tester, 'mob_card_indicator');
    expect(tester.widget<Text>(_key('ind_chart_symbol')).data, second.symbol);
    await tester.enterText(_key('ind_search'), 'vortex');
    await tester.pump();
    await tap(tester, 'add_ind_vortex');
    expect(first.indicators.configs, hasLength(before));
    expect(second.indicators.configs, hasLength(beforeSecond + 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('holding a step button keeps stepping', (
    WidgetTester tester,
  ) async {
    final indicators = (await open(
      tester,
      const Size(390, 844),
    )).session.indicators;
    final id = indicators.configs.first.id;
    await tap(tester, 'mob_card_indicator');
    await tap(tester, 'ind_show_added');
    await tap(tester, 'edit_ind_$id');
    final hold = await tester.startGesture(
      tester.getCenter(_key('param_period_plus')),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await hold.up();
    await tester.pump();
    final held = indicators.configs.first.params['period']!;
    expect(held, greaterThan(30));
    await tester.pump(const Duration(seconds: 1));
    expect(indicators.configs.first.params['period'], held);
  });
}
