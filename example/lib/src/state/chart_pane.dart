import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';

import '../data/market_catalog.dart';
import '../data/symbol_feed.dart';

/// One chart of the layout, with everything that belongs to it.
class ChartPane {
  ChartPane({
    required this.id,
    required this.symbol,
    required SymbolFeed feed,
    required CandleChartConfig config,
    required this.trades,
    List<ChartDrawingData> drawings = const <ChartDrawingData>[],
  }) : _feed = feed,
       chart = CandleChartController(
         timeframe: Timeframe.m5,
         marketHours: const MarketHours(),
         config: config,
       ),
       drawings = ChartDrawController(initialDrawings: drawings) {
    replay.addListener(_onReplayChanged);
    load(feed);
  }

  final String id;
  String symbol;
  String range = chartRanges.first;

  final CandleChartController chart;
  final ChartDrawController drawings;
  final TradeOverlayController trades;
  late final IndicatorController indicators = IndicatorController(
    chartController: chart,
  );
  late final ChartDrawingBuilderController drawingBuilder =
      ChartDrawingBuilderController(drawController: drawings);
  late final ScriptController script = ScriptController(
    chartController: chart,
    indicatorController: indicators,
    tradeOverlayController: trades,
  );
  late final BarReplayController replay = BarReplayController(
    chartController: chart,
  );
  final CrossHairController crosshair = CrossHairController();
  final CompareSymbolController compare = CompareSymbolController();

  SymbolFeed _feed;
  bool _replaying = false;

  /// The bar being built, and its volume before the current minute.
  late Candle _bar;
  double _closedVolume = 0;

  /// Minute that [_bar] was last updated with.
  int _minuteMs = 0;

  double get lastPrice => chart.latestCandle?.close ?? 100.0;

  /// Shows [feed] in the current interval.
  void load(SymbolFeed feed) {
    _feed = feed;
    final bars = CandleResampler.resample(
      feed.minutes,
      chart.timeframe,
      marketHours: const MarketHours(),
    );
    _bar = bars.last;
    _closedVolume = _bar.volume - feed.latest.volume;
    _minuteMs = feed.latest.timestampMs;
    chart
      ..setCandles(bars)
      ..updateConfig(
        chart.config.copyWith(
          watermarkText: symbol,
          watermarkSecondaryText: '${chart.timeframe.label} • NSE',
        ),
      );
  }

  /// Adds the feed's latest minute to the live bar.
  void update() {
    if (replay.isActive) return;
    final minute = _feed.latest;
    if (minute.timestampMs != _minuteMs) {
      _minuteMs = minute.timestampMs;
      final start = CandleResampler.resample(
        <Candle>[minute],
        chart.timeframe,
        marketHours: const MarketHours(),
      ).single;
      if (start.timestampMs != _bar.timestampMs) {
        _bar = start;
        _closedVolume = 0;
        chart.enqueueLiveCandle(_bar);
        return;
      }
      _closedVolume = _bar.volume;
    }
    _bar = Candle(
      timestampMs: _bar.timestampMs,
      open: _bar.open,
      high: math.max(_bar.high, minute.high),
      low: math.min(_bar.low, minute.low),
      close: minute.close,
      volume: _closedVolume + minute.volume,
    );
    chart.enqueueLiveCandle(_bar);
  }

  /// Shows what the feed did while this chart was hidden or replaying.
  void catchUp() {
    if (replay.isActive) return;
    _feed.latest.timestampMs == _minuteMs ? update() : load(_feed);
  }

  /// Replay ends on the bars it started with; live ones came in since.
  void _onReplayChanged() {
    final ended = _replaying && !replay.isActive;
    _replaying = replay.isActive;
    if (ended) catchUp();
  }

  void dispose() {
    replay
      ..removeListener(_onReplayChanged)
      ..dispose();
    compare.dispose();
    script.dispose();
    trades.dispose();
    crosshair.dispose();
    drawingBuilder.dispose();
    drawings.dispose();
    indicators.dispose();
    chart.dispose();
  }
}
