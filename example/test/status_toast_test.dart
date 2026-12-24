import 'package:fintech_charts/fintech_charts.dart';
import 'package:fintech_charts_example/main.dart';
import 'package:fintech_charts_example/src/state/market_session.dart';
import 'package:fintech_charts_example/src/state/workspace.dart';
import 'package:fintech_charts_example/src/workspace/status_toast.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<MarketSession> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FintechChartsDemoApp());
    await tester.pump();
    return Workspace.of(tester.element(find.byType(StatusToast))).session;
  }

  testWidgets('a message hides itself, and a new one gets its full time', (
    WidgetTester tester,
  ) async {
    final session = await open(tester);
    session.showStatus('first');
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('first'), findsOneWidget);

    session.showStatus('second');
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('second'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('second'), findsNothing);
  });

  testWidgets('only a dragged stop shows a message, not a trailing one', (
    WidgetTester tester,
  ) async {
    final session = await open(tester);
    expect(session.status.value, isNull);
    final trades = session.trades;
    final position = trades.positions.first;

    final before = position.stopLossPrice!;
    trades.applyLivePriceTick(before + 100);
    expect(trades.positions.first.stopLossPrice, greaterThan(before));
    expect(session.status.value, isNull);

    trades.dragTargetToPrice(
      TradeOverlayTargetKind.positionStopLoss,
      position.id,
      before,
    );
    expect(session.status.value, contains('SL -> '));
  });
}
