import 'package:fintech_charts/fintech_charts.dart';
import 'package:fintech_charts_example/main.dart';
import 'package:fintech_charts_example/src/data/market_models.dart';
import 'package:fintech_charts_example/src/panels/panel_layer.dart';
import 'package:fintech_charts_example/src/state/chart_pane.dart';
import 'package:fintech_charts_example/src/state/market_session.dart';
import 'package:fintech_charts_example/src/state/workspace.dart';
import 'package:fintech_charts_example/src/state/workspace_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

const Size _phone = Size(390, 844);
const Size _desktop = Size(1440, 900);

Future<Workspace> _open(
  WidgetTester tester,
  Size size,
  WorkspaceLayout layout,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const FintechChartsDemoApp());
  await tester.pump();
  final ws = Workspace.of(tester.element(find.byType(PanelLayer)));
  ws.setLayout(layout);
  await tester.pump();
  return ws;
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pump();
  await tester.tap(_key(key));
  await tester.pump(const Duration(milliseconds: 400));
}

/// Taps the chart at [index], in layout order.
Future<void> _tapChart(WidgetTester tester, int index) async {
  await tester.tap(find.byType(FintechCandleChart).at(index));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _stream(
  WidgetTester tester,
  MarketSession session, {
  int frames = 100,
}) async {
  session.setStreamRate(StreamRate.hz500);
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
  session.setStreamRate(StreamRate.paused);
  await tester.pump(const Duration(milliseconds: 100));
}

/// The bars of [pane] are those of its symbol's minutes.
void _expectMatchesFeed(ChartPane pane, List<Candle> minutes) {
  final expected = CandleResampler.resample(
    minutes,
    pane.chart.timeframe,
    marketHours: const MarketHours(),
  );
  final bars = pane.chart.displayCandles;
  expect(bars, hasLength(expected.length));
  for (var i = bars.length - 5; i < bars.length; i++) {
    final (a, b) = (bars[i], expected[i]);
    expect(a.timestampMs, b.timestampMs);
    expect(a.open, b.open);
    expect(a.high, b.high);
    expect(a.low, b.low);
    expect(a.close, b.close);
    expect(a.volume, closeTo(b.volume, 1e-6 * b.volume));
  }
}

void main() {
  for (final (size, layout) in const <(Size, WorkspaceLayout)>[
    (_phone, WorkspaceLayout.dual),
    (_phone, WorkspaceLayout.grid4),
    (_desktop, WorkspaceLayout.dual),
    (_desktop, WorkspaceLayout.grid4),
  ]) {
    testWidgets('tap selects any of ${layout.chartCount} charts at '
        '${size.width.toInt()}px', (WidgetTester tester) async {
      final session = (await _open(tester, size, layout)).session;
      for (var i = layout.chartCount - 1; i >= 0; i--) {
        await _tapChart(tester, i);
        expect(session.active, same(session.panes[i]));
        final grid = tester.widget<FintechMultiChartGrid>(
          find.byType(FintechMultiChartGrid),
        );
        expect(grid.activePaneId, session.panes[i].id);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('search, interval and range apply to the selected chart', (
    WidgetTester tester,
  ) async {
    final session = (await _open(
      tester,
      _phone,
      WorkspaceLayout.grid4,
    )).session;
    final symbols = <String>[for (final p in session.panes) p.symbol];
    await _tapChart(tester, 2);

    await _tap(tester, 'tray_symbol_search');
    await _tap(tester, 'sym_pick_SENSEX');
    expect(session.panes[2].symbol, 'SENSEX');
    for (final i in <int>[0, 1, 3]) {
      expect(session.panes[i].symbol, symbols[i]);
    }

    session.setTimeframe(Timeframe.m15, viewportWidth: 195);
    session.applyRange('1W', viewportWidth: 195);
    await tester.pump();
    expect(
      <Timeframe>[for (final p in session.panes) p.chart.timeframe],
      <Timeframe>[Timeframe.m5, Timeframe.m5, Timeframe.m15, Timeframe.m5],
    );
    expect(
      <String>[for (final p in session.panes) p.range],
      <String>['1D', '1D', '1W', '1D'],
    );
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('one chart shows the selected one', (WidgetTester tester) async {
    final ws = await _open(tester, _phone, WorkspaceLayout.grid4);
    await _tapChart(tester, 3);
    ws.setLayout(WorkspaceLayout.single);
    await tester.pump();
    final chart = tester.widget<FintechCandleChart>(
      find.byType(FintechCandleChart),
    );
    expect(chart.controller, same(ws.session.panes[3].chart));

    // It is not part of a split of two, so the first one is selected there.
    ws.setLayout(WorkspaceLayout.dual);
    await tester.pump();
    expect(ws.session.active, same(ws.session.panes.first));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a picked drawing tool moves to the tapped chart', (
    WidgetTester tester,
  ) async {
    final session = (await _open(tester, _phone, WorkspaceLayout.dual)).session;
    final [first, second, ...] = session.panes;
    first.drawingBuilder.selectTool(DrawingType.horizontalLine);
    await tester.pump();
    session.select(second);
    await tester.pump();
    expect(first.drawingBuilder.isBuilding, isFalse);
    expect(second.drawingBuilder.activeTool, DrawingType.horizontalLine);
  });

  testWidgets('a tap with a picked tool draws on the tapped chart', (
    WidgetTester tester,
  ) async {
    final session = (await _open(tester, _phone, WorkspaceLayout.dual)).session;
    final [first, second, ...] = session.panes;
    final before = first.drawings.drawings.length;
    first.drawingBuilder.selectTool(DrawingType.horizontalLine);
    await tester.pump();
    await _tapChart(tester, 1);
    expect(second.drawings.drawings, hasLength(1));
    expect(first.drawings.drawings, hasLength(before));
  });

  testWidgets('all charts are live, and one symbol has one price', (
    WidgetTester tester,
  ) async {
    final session = (await _open(
      tester,
      _phone,
      WorkspaceLayout.grid4,
    )).session;
    session
      ..select(session.panes[1])
      ..loadSymbol(session.panes[0].symbol, 1)
      ..setTimeframe(Timeframe.m1, viewportWidth: 195);
    await tester.pump();
    final before = <double>[for (final p in session.panes) p.lastPrice];
    await _stream(tester, session, frames: 300);
    for (final (i, pane) in session.panes.indexed) {
      expect(pane.lastPrice, isNot(before[i]), reason: pane.symbol);
      _expectMatchesFeed(pane, session.minutesOf(pane.symbol));
    }
    expect(session.panes[1].lastPrice, session.panes[0].lastPrice);
    expect(session.panes[0].lastPrice, session.spot.value);
    await tester.pump(const Duration(seconds: 5));
  });

  for (final frames in const <int>[1, 200]) {
    testWidgets('hidden charts catch up after $frames frames', (
      WidgetTester tester,
    ) async {
      final ws = await _open(tester, _phone, WorkspaceLayout.single);
      final session = ws.session;
      await _stream(tester, session, frames: frames);
      ws.setLayout(WorkspaceLayout.grid4);
      await tester.pump(const Duration(milliseconds: 100));
      for (final pane in session.panes) {
        _expectMatchesFeed(pane, session.minutesOf(pane.symbol));
      }
    });
  }

  testWidgets('replay on one chart leaves the others live', (
    WidgetTester tester,
  ) async {
    final session = (await _open(tester, _phone, WorkspaceLayout.dual)).session;
    final [first, second, ...] = session.panes;
    session.toggleReplay();
    await tester.pump();
    final replayed = first.chart.displayCandles.length;
    final before = second.lastPrice;
    await _stream(tester, session);
    expect(first.replay.isActive, isTrue);
    expect(first.chart.displayCandles, hasLength(replayed));
    expect(second.lastPrice, isNot(before));

    session.toggleReplay();
    await tester.pump(const Duration(milliseconds: 100));
    _expectMatchesFeed(first, session.minutesOf(first.symbol));
  });
}
