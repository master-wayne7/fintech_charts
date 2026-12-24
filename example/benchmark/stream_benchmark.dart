// Measures chart performance while every pane receives 500 ticks per second.
//
//   flutter run --profile -d chrome -t benchmark/stream_benchmark.dart
//
// Runs each load with 1, 2 and 4 panes, first streaming only and then
// streaming while one pane is panned. Results appear on screen and in the
// console, one `BENCH` JSON line per case. Takes about 100 seconds. Add
// `?only=realistic1` to the URL to run one load and pane count, `stream` to
// skip panning, `indicators=ema,rsi` to choose the indicators and `ohlc=0` to
// hide the OHLC text.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:fintech_charts_example/src/data/candle_history.dart';
import 'package:fintech_charts_example/src/data/tick_simulator.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

const int _ticksPerSecond = 500;
const int _historyBars = 5000;

/// A new bar opens every two seconds, far more often than in a live market.
const int _ticksPerBar = 1000;
const Duration _warmUp = Duration(seconds: 1);
const Duration _measured = Duration(seconds: 4);

enum _Load { plain, drawings, realistic }

final Map<String, String> _options = Uri.base.queryParameters;

/// Indicators in the realistic load: four overlays and three sub-charts.
final List<IndicatorType> _indicators = <IndicatorType>[
  if (_options['indicators'] case final String names)
    for (final name in names.split(',').where((n) => n.isNotEmpty))
      IndicatorType.values.byName(name)
  else
    ..._defaultIndicators,
];

const List<IndicatorType> _defaultIndicators = <IndicatorType>[
  IndicatorType.ema,
  IndicatorType.sma,
  IndicatorType.vwap,
  IndicatorType.bollingerBands,
  IndicatorType.volume,
  IndicatorType.rsi,
  IndicatorType.macd,
];

void main() => runApp(const _BenchmarkApp());

class _BenchmarkApp extends StatelessWidget {
  const _BenchmarkApp();

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'fintech_charts benchmark',
    color: const Color(0xFF38BDF8),
    pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
        PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (BuildContext context, _, _) => builder(context),
        ),
    home: const _BenchmarkPage(),
  );
}

/// One chart with its own data, drawings, indicators and tick feed.
class _Pane {
  _Pane(int seed, _Load load) : _simulator = TickSimulator(math.Random(seed)) {
    final candles = CandleHistory(math.Random(seed))
        .generate(count: _historyBars, targetEndPrice: 25900, volatility: 12);
    chart.setCandles(candles);
    if (load != _Load.plain) _addDrawings(candles);
    if (load == _Load.realistic) _indicators.forEach(indicators.addIndicator);
  }

  final TickSimulator _simulator;
  final CandleChartController chart = CandleChartController();
  late final IndicatorController indicators = IndicatorController(
    chartController: chart,
  );
  final ChartDrawController drawings = ChartDrawController();
  int _ticks = 0;

  void tick() => chart.enqueueLiveCandle(
    _simulator.next(
      chart.latestCandle!,
      Timeframe.m1,
      newBar: ++_ticks % _ticksPerBar == 0,
    ),
  );

  /// Ten common drawings, all placed on the visible bars.
  void _addDrawings(List<Candle> candles) {
    DrawingAnchorPoint at(int barsAgo, [double offset = 0]) {
      final candle = candles[candles.length - 1 - barsAgo];
      return DrawingAnchorPoint(
        timestampMs: candle.timestampMs,
        price: candle.close + offset,
      );
    }

    final specs = <(DrawingType, List<DrawingAnchorPoint>)>[
      (DrawingType.trendline, <DrawingAnchorPoint>[at(50), at(5)]),
      (DrawingType.trendline, <DrawingAnchorPoint>[at(40, 15), at(12, 15)]),
      (DrawingType.horizontalLine, <DrawingAnchorPoint>[at(20)]),
      (DrawingType.horizontalLine, <DrawingAnchorPoint>[at(35)]),
      (DrawingType.ray, <DrawingAnchorPoint>[at(45), at(30)]),
      (DrawingType.fibonacciRetracement, <DrawingAnchorPoint>[at(42), at(18)]),
      (DrawingType.rectangle, <DrawingAnchorPoint>[at(30, 10), at(22, -10)]),
      (
        DrawingType.parallelChannel,
        <DrawingAnchorPoint>[at(48), at(25), at(25, 20)],
      ),
      (DrawingType.text, <DrawingAnchorPoint>[at(15, 20)]),
      (
        DrawingType.longPosition,
        <DrawingAnchorPoint>[at(10), at(3, 20), at(3, -12)],
      ),
    ];
    for (final (i, (type, anchors)) in specs.indexed) {
      drawings.addDrawing(
        ChartDrawingData(
          id: 'd$i',
          type: type,
          anchors: anchors,
          text: type == DrawingType.text ? 'Breakout retest' : '',
        ),
        select: false,
      );
    }
  }

  void dispose() {
    indicators.dispose();
    drawings.dispose();
    chart.dispose();
  }
}

class _BenchmarkPage extends StatefulWidget {
  const _BenchmarkPage();

  @override
  State<_BenchmarkPage> createState() => _BenchmarkPageState();
}

class _BenchmarkPageState extends State<_BenchmarkPage> {
  List<_Pane> _panes = <_Pane>[];
  final List<String> _report = <String>[];
  bool _done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_runAll()));
  }

  Future<void> _runAll() async {
    // Unreported first case, so that compilation is not measured.
    await _run(_Load.realistic, 1, panning: true);
    final only = _options['only'];
    for (final load in _Load.values) {
      for (final panes in const <int>[1, 2, 4]) {
        if (only != null && only != '${load.name}$panes') continue;
        for (final panning in const <bool>[false, true]) {
          if (panning && _options.containsKey('stream')) continue;
          final result = await _run(load, panes, panning: panning);
          debugPrint('BENCH ${jsonEncode(result)}');
          _report.add(result.values.join('  '));
        }
      }
    }
    if (!mounted) return;
    setState(() => _done = true);
    debugPrint('BENCH done');
  }

  Future<Map<String, Object>> _run(
    _Load load,
    int paneCount, {
    required bool panning,
  }) async {
    final old = _panes;
    setState(
      () => _panes = <_Pane>[
        for (var i = 0; i < paneCount; i++) _Pane(i + 1, load),
      ],
    );
    await WidgetsBinding.instance.endOfFrame;
    for (final pane in old) {
      pane.dispose();
    }

    final clock = Stopwatch()..start();
    final ingest = Stopwatch();
    final timings = <FrameTiming>[];
    final intervals = <double>[];
    var measuring = false;
    var sent = 0;
    var measuredTicks = 0;
    Duration? lastFrame;

    // Ticks owed are counted from the clock, so slow frames never lower the
    // rate: they arrive as a burst, as they would from a socket.
    final feed = Timer.periodic(const Duration(milliseconds: 2), (_) {
      final due = clock.elapsedMicroseconds * _ticksPerSecond ~/ 1000000;
      if (measuring) ingest.start();
      for (; sent < due; sent++) {
        for (final pane in _panes) {
          pane.tick();
        }
        if (measuring) measuredTicks += _panes.length;
      }
      ingest.stop();
    });

    void collect(List<FrameTiming> batch) {
      if (measuring) timings.addAll(batch);
    }

    final ticker = Ticker((Duration now) {
      if (measuring && lastFrame != null) {
        intervals.add((now - lastFrame!).inMicroseconds / 1000);
      }
      lastFrame = now;
      if (panning) {
        final speed = 14 * math.cos(now.inMilliseconds / 500);
        _panes.first.chart.scrollByPixels(speed);
      }
    })..start();
    SchedulerBinding.instance.addTimingsCallback(collect);

    await Future<void>.delayed(_warmUp);
    measuring = true;
    final start = clock.elapsedMicroseconds;
    await Future<void>.delayed(_measured);
    final wallMs = (clock.elapsedMicroseconds - start) / 1000;
    measuring = false;
    feed.cancel();
    ticker.dispose();
    SchedulerBinding.instance.removeTimingsCallback(collect);

    List<double> sorted(Duration Function(FrameTiming) pick) =>
        <double>[for (final t in timings) pick(t).inMicroseconds / 1000]
          ..sort();
    final build = sorted((t) => t.buildDuration);
    final raster = sorted((t) => t.rasterDuration);
    final work = sorted((t) => t.buildDuration + t.rasterDuration);
    intervals.sort();
    double round(double v) => (v * 100).roundToDouble() / 100;
    return <String, Object>{
      'load': load.name,
      'panes': paneCount,
      'mode': panning ? 'pan' : 'stream',
      'fps': round(intervals.length / wallMs * 1000),
      // Frames shown later than a 60 Hz screen allows, with some slack.
      'missed60%': round(_over(intervals, 20)),
      'worstGap': round(_at(intervals, 1)),
      'buildP50': round(_at(build, 0.5)),
      'rasterP50': round(_at(raster, 0.5)),
      'workP50': round(_at(work, 0.5)),
      'workP95': round(_at(work, 0.95)),
      'workP99': round(_at(work, 0.99)),
      'over8%': round(_over(work, 1000 / 120)),
      'over16%': round(_over(work, 1000 / 60)),
      'ingestUsPerTick': round(
        ingest.elapsedMicroseconds / math.max(1, measuredTicks),
      ),
      'ticksPerSec': (measuredTicks / wallMs * 1000).round(),
      'timings': timings.length,
    };
  }

  static double _at(List<double> sorted, double fraction) =>
      sorted.isEmpty ? 0 : sorted[((sorted.length - 1) * fraction).round()];

  static double _over(List<double> values, double limit) =>
      values.where((v) => v > limit).length * 100 / math.max(1, values.length);

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return ColoredBox(
        color: const Color(0xFF111111),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Text(
            _report.join('\n'),
            style: const TextStyle(color: Color(0xFFE5E5E5), fontSize: 12),
          ),
        ),
      );
    }
    return FintechMultiChartGrid(
      key: ObjectKey(_panes),
      preset: switch (_panes.length) {
        4 => ChartGridPreset.grid4,
        2 => ChartGridPreset.cols2,
        _ => ChartGridPreset.single1,
      },
      theme: _theme,
      showInlineOhlc: _options['ohlc'] != '0',
      panes: <ChartGridPaneData>[
        for (final (i, pane) in _panes.indexed)
          ChartGridPaneData(
            id: 'pane$i',
            controller: pane.chart,
            symbolLabel: 'PANE ${i + 1}',
            indicatorController: pane.indicators,
            drawController: pane.drawings,
          ),
      ],
    );
  }
}

final FintechChartTheme _theme = FintechChartTheme.dark();
