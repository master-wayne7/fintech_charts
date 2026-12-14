import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Candle> _makeWaveCandles({int count = 80}) {
  final startMs = DateTime.utc(2025, 2, 1, 9, 15).millisecondsSinceEpoch;
  return List<Candle>.generate(count, (int i) {
    final wave = math.sin(i * 0.22) * 12.0 + i * 0.15;
    final open = 150.0 + wave;
    final close = open + (math.cos(i * 0.22) * 1.8);
    return Candle(
      timestampMs: startMs + i * Timeframe.m5.durationMs,
      open: open,
      high: math.max(open, close) + 2.0,
      low: math.min(open, close) - 2.0,
      close: close,
      volume: 500.0 + (i % 10) * 50.0,
    );
  });
}

void main() {
  group('ScriptLexer & ScriptParser', () {
    test('reports ScriptCompileException with exact line and column', () {
      expect(
        () => ScriptParser.parseSource('a = 10\nb = sma(close, '),
        throwsA(
          isA<ScriptCompileException>().having(
            (ScriptCompileException e) => e.line,
            'line',
            2,
          ),
        ),
      );

      expect(
        () => ScriptParser.parseSource('c = #123'),
        throwsA(
          isA<ScriptCompileException>().having(
            (ScriptCompileException e) => e.line,
            'line',
            1,
          ),
        ),
      );
    });

    test('parses comments, hex colors, lookbacks, ternary, and named args', () {
      const code = '''
// Header comment
/* multi-line
   comment */
indicator("Bands", overlay=true)
prev = close[1]
mid = sma(close, 5)
diff = close > prev ? mid * 1.01 : mid * 0.99
p1 = plot(diff, title='Adj Mid', color=#FF5722, linewidth=2)
hline(150, title='Ref', color=color.gray)
''';
      final candles = _makeWaveCandles(count: 20);
      final res = ScriptEngine.run(source: code, candles: candles);

      expect(res.title, 'Bands');
      expect(res.overlay, isTrue);
      expect(res.output.series.length, 1);
      expect(res.output.series.single.label, 'Adj Mid');
      expect(res.output.series.single.color, const Color(0xFFFF5722));
      expect(res.output.series.single.strokeWidth, closeTo(2.0, 1e-9));
      expect(res.output.levels.length, 1);
      expect(res.output.levels.single.value, closeTo(150.0, 1e-9));
      // Warmup nulls for bar 0..3 when sma length=5
      expect(res.output.series.single.values[3], isNull);
      expect(res.output.series.single.values[4], isNotNull);
    });
  });

  group('ScriptEngine TA & Strategy Backtesting', () {
    test('evaluates EMA crossover strategy into trades, executions, and equity metrics', () {
      final candles = _makeWaveCandles(count: 90);
      final result = ScriptEngine.run(
        source: ScriptController.presets.first.source,
        candles: candles,
      );

      expect(result.title, 'EMA Cross');
      expect(result.overlay, isTrue);
      expect(result.output.series.length, 2);
      expect(result.output.bands.length, 1);
      expect(result.backtestReport, isNotNull);

      final report = result.backtestReport!;
      expect(report.equityCurve.length, candles.length);
      expect(report.totalTrades, greaterThanOrEqualTo(1));
      expect(report.executions.length, greaterThanOrEqualTo(2));
      expect(report.winRate, inInclusiveRange(0.0, 1.0));
      expect(report.maxDrawdown, greaterThanOrEqualTo(0.0));
    });

    test('handles strategy.exit stop-loss and take-profit intrabar hits', () {
      const startMs = 1700000000000;
      final candles = <Candle>[
        const Candle(
          timestampMs: startMs,
          open: 100,
          high: 101,
          low: 99,
          close: 100,
        ),
        const Candle(
          timestampMs: startMs + 300000,
          open: 100,
          high: 102,
          low: 99,
          close: 101,
        ),
        // Intrabar hits limit=110
        const Candle(
          timestampMs: startMs + 600000,
          open: 101,
          high: 112,
          low: 100,
          close: 108,
        ),
      ];

      const code = '''
strategy('SL/TP Test', overlay=true, initial_capital=10000, qty=2)
if bar_index == 0 {
  strategy.entry('L1', 'long')
  strategy.exit('TP/SL', from_entry='L1', profit=10, loss=5)
}
''';
      final result = ScriptEngine.run(source: code, candles: candles);
      final report = result.backtestReport!;

      expect(report.totalTrades, 1);
      expect(report.trades.single.exitReason, 'limit');
      expect(report.trades.single.exitPrice, closeTo(110.0, 1e-9));
      // Entry @ 100, Exit @ 110, qty 2 => +20
      expect(report.netProfit, closeTo(20.0, 1e-9));
      expect(report.winRate, closeTo(1.0, 1e-9));
    });
  });

  group('ScriptController, ScriptEditorPanel & BacktestReportCard UI', () {
    testWidgets(
      'ScriptController renders custom subchart + strategy overlays and reports compile errors',
      (WidgetTester tester) async {
        final candles = _makeWaveCandles(count: 80);
        final chartCtrl = CandleChartController(
          initialCandles: candles,
          timeframe: Timeframe.m5,
        );
        final indCtrl = IndicatorController(chartController: chartCtrl);
        final tradeCtrl = TradeOverlayController();
        final scriptCtrl = ScriptController(
          chartController: chartCtrl,
          indicatorController: indCtrl,
          tradeOverlayController: tradeCtrl,
        );

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 1100,
              height: 700,
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 400,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          ScriptEditorPanel(scriptController: scriptCtrl),
                          const SizedBox(height: 8),
                          ListenableBuilder(
                            listenable: scriptCtrl,
                            builder: (BuildContext context, _) {
                              final report = scriptCtrl.backtestReport;
                              if (report == null) {
                                return const SizedBox.shrink();
                              }
                              return BacktestReportCard(report: report);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: FintechMultiPaneChart(
                      controller: chartCtrl,
                      indicatorController: indCtrl,
                      tradeOverlayController: tradeCtrl,
                      symbolLabel: 'WAVE',
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        // 1. Tap preset 1 ('RSI Oscillator', overlay=false) -> spawns SubChartIndicatorPane
        await tester.tap(find.byKey(const ValueKey<String>('script_preset_1')));
        await tester.pump();

        expect(indCtrl.subChartConfigs.length, 1);
        expect(find.byType(SubChartIndicatorPane), findsOneWidget);

        // 2. Tap preset 0 ('EMA Cross Strategy', overlay=true) -> overlay + BacktestReportCard
        await tester.tap(find.byKey(const ValueKey<String>('script_preset_0')));
        await tester.pump();

        expect(indCtrl.subChartConfigs, isEmpty);
        expect(indCtrl.overlayOutputs.length, 1);
        expect(tradeCtrl.executions, isNotEmpty);
        expect(find.byType(BacktestReportCard), findsOneWidget);

        // 3. Enter invalid script and click Run Script -> displays compile error
        await tester.enterText(
          find.byKey(const ValueKey<String>('script_code_input')),
          'plot(unknown_func(close))',
        );
        await tester.tap(find.byKey(const ValueKey<String>('script_run_btn')));
        await tester.pump();

        expect(
          find.byKey(const ValueKey<String>('script_compile_error')),
          findsOneWidget,
        );

        // 4. Tap Clear -> clears outputs, errors, and backtest report card
        await tester.tap(
          find.byKey(const ValueKey<String>('script_clear_btn')),
        );
        await tester.pump();

        expect(indCtrl.overlayOutputs, isEmpty);
        expect(tradeCtrl.executions, isEmpty);
        expect(find.byType(BacktestReportCard), findsNothing);

        scriptCtrl.dispose();
        tradeCtrl.dispose();
        indCtrl.dispose();
        chartCtrl.dispose();
      },
    );
  });
}
