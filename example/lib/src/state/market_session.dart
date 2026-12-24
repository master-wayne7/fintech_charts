import 'dart:async';
import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Color, Size;

import '../data/candle_history.dart';
import '../data/market_catalog.dart';
import '../data/market_models.dart';
import '../data/range_stats.dart';
import '../data/symbol_feed.dart';
import '../data/tick_simulator.dart';
import 'chart_pane.dart';

/// Owns the charts and the simulated market data behind them.
///
/// One chart is selected at a time, and [chart], [indicators], [drawings] and
/// so on are the ones of that chart.
///
/// Notifies when the selected chart, a symbol, range or stream rate changes.
/// Prices change far more often, so they are exposed separately ([spot],
/// [tickCount]).
class MarketSession extends ChangeNotifier {
  MarketSession() {
    final nifty = _feedFor(niftySymbol);
    spot.value = nifty.latest.close;
    sampledSpot.value = spot.value;
    final bars = CandleResampler.resample(
      nifty.minutes,
      Timeframe.m5,
      marketHours: const MarketHours(),
    );

    const config = CandleChartConfig(
      minBarSpacing: 0.25,
      defaultBarSpacing: 10.5,
      defaultRightWhitespaceBars: 10.0,
      showHighLowLabels: true,
      showVolumeOverlay: true,
      showSessionBreaks: true,
      showBarCountdown: true,
      useDirectionalLtpColor: true,
      showWatermark: true,
    );
    for (final (i, symbol) in _initialSymbols.indexed) {
      panes.add(
        ChartPane(
          id: 'chart_${i + 1}',
          symbol: symbol,
          feed: _feedFor(symbol),
          config: config,
          trades: _createTrades(demoPrice: i == 0 ? bars.last.close : null),
          drawings: <ChartDrawingData>[
            if (i == 0)
              ChartDrawingData(
                id: 'demo_trendline',
                type: DrawingType.trendline,
                anchors: <DrawingAnchorPoint>[
                  for (final (bar, high) in <(Candle, bool)>[
                    (bars[bars.length - 30], false),
                    (bars[bars.length - 6], true),
                  ])
                    DrawingAnchorPoint(
                      timestampMs: bar.timestampMs,
                      price: high ? bar.high : bar.low,
                    ),
                ],
                style: const DrawingStyle(
                  color: Color(0xFF38BDF8),
                  strokeWidth: 1.8,
                ),
              ),
          ],
        ),
      );
    }
    for (final pane in panes.take(2)) {
      pane.indicators.addIndicator(IndicatorType.ema);
    }
    _active = panes.first;
    _visible = <ChartPane>[_active];

    // Repaints the bar-close countdown while no ticks arrive.
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (streamRate != StreamRate.paused) return;
      for (final ChartPane(:chart) in _visible) {
        if (chart.config.showBarCountdown) chart.updateConfig(chart.config);
      }
    });
  }

  static const List<String> _initialSymbols = <String>[
    niftySymbol,
    'NIFTY 15 Dec 25850 Put',
    'BANKNIFTY',
    'SENSEX',
  ];

  /// All charts, in layout order. Smaller layouts show the first ones.
  final List<ChartPane> panes = <ChartPane>[];
  late ChartPane _active;
  late List<ChartPane> _visible;

  /// The selected chart, which the buttons and panels act on.
  ChartPane get active => _active;

  /// The charts on screen.
  List<ChartPane> get visible => _visible;

  CandleChartController get chart => _active.chart;
  IndicatorController get indicators => _active.indicators;
  ChartDrawController get drawings => _active.drawings;
  ChartDrawingBuilderController get drawingBuilder => _active.drawingBuilder;
  TradeOverlayController get trades => _active.trades;
  ScriptController get script => _active.script;
  BarReplayController get replay => _active.replay;
  CrossHairController get crosshair => _active.crosshair;
  CompareSymbolController get compare => _active.compare;
  String get activeSymbol => _active.symbol;
  String get range => _active.range;

  /// NIFTY spot price, updated once per batch of ticks.
  final ValueNotifier<double> spot = ValueNotifier<double>(niftyInitialSpot);

  /// [spot] at a readable pace, for tables with many prices.
  final ValueNotifier<double> sampledSpot = ValueNotifier<double>(
    niftyInitialSpot,
  );
  final ValueNotifier<int> tickCount = ValueNotifier<int>(0);
  final ValueNotifier<String?> status = ValueNotifier<String?>(null);

  StreamRate streamRate = StreamRate.paused;
  Uint8List? snapshot;

  static const int _ticksPerMinute = 30;
  static const Duration _batchInterval = Duration(milliseconds: 20);
  static const int _batchesPerSample = 12;
  static const Duration _statusDuration = Duration(seconds: 4);

  final math.Random _rng = math.Random(42);
  late final CandleHistory _history = CandleHistory(_rng);
  int _ticks = 0;
  final Map<String, SymbolFeed> _feeds = <String, SymbolFeed>{};
  final Map<String, String> _drawingsJson = <String, String>{};
  late final Timer _countdownTimer;
  Timer? _streamTimer;
  Timer? _statusTimer;
  int _nextId = 0;
  bool _disposed = false;

  // --- Charts --------------------------------------------------------------

  /// Selects [pane], which must be on screen. A drawing tool that was picked
  /// but not used yet moves along.
  void select(ChartPane pane) {
    if (identical(pane, _active)) return;
    final from = drawingBuilder;
    _active = pane;
    drawingBuilder.setMagnetMode(from.magnetMode);
    if (from.isBuilding && from.draftAnchors.isEmpty) {
      drawingBuilder.selectTool(from.activeTool);
      from.cancel();
    }
    notifyListeners();
  }

  /// Puts [count] charts on screen. A single one is the selected chart.
  void showCharts(int count) {
    _visible = count == 1
        ? <ChartPane>[_active]
        : panes.take(count).toList(growable: false);
    for (final pane in _visible) {
      pane.catchUp();
    }
    _visible.contains(_active) ? notifyListeners() : select(_visible.first);
  }

  /// Shows [message] for [_statusDuration], or hides the current one if null.
  void showStatus(String? message) {
    _statusTimer?.cancel();
    _statusTimer = message == null
        ? null
        : Timer(_statusDuration, () => status.value = null);
    status.value = message;
  }

  // --- Live stream -------------------------------------------------------

  void setStreamRate(StreamRate rate) {
    _streamTimer?.cancel();
    streamRate = rate;
    sampledSpot.value = spot.value;
    notifyListeners();
    if (rate == StreamRate.paused) return;

    final ticksPerBatch = math.max(
      1,
      rate.ticksPerSec * _batchInterval.inMilliseconds ~/ 1000,
    );
    var batch = 0;
    _streamTimer = Timer.periodic(_batchInterval, (_) {
      _emitTicks(ticksPerBatch);
      if (++batch % _batchesPerSample == 0) sampledSpot.value = spot.value;
    });
  }

  /// Moves every charted symbol [count] times, and NIFTY always, as the option
  /// chain needs it.
  void _emitTicks(int count) {
    final nifty = _feedFor(niftySymbol);
    final feeds = <SymbolFeed>{
      nifty,
      for (final pane in panes) _feedFor(pane.symbol),
    };
    var minuteMs = nifty.latest.timestampMs;
    for (var i = 0; i < count; i++) {
      if (++_ticks % _ticksPerMinute == 0) {
        minuteMs = const MarketHours().timestampAfterTradingBars(
          anchorTimestampMs: minuteMs,
          barDelta: 1.0,
          timeframe: Timeframe.m1,
        );
      }
      for (final feed in feeds) {
        feed.tick(minuteMs);
      }
      for (final pane in _visible) {
        pane.update();
      }
    }
    spot.value = nifty.latest.close;
    tickCount.value = _ticks;
  }

  void injectFaultyData() {
    final latest = chart.latestCandle!;
    // 1. NaN candle (must be dropped)
    chart.enqueueLiveCandle(
      Candle(
        timestampMs: latest.timestampMs,
        open: latest.open,
        high: double.nan,
        low: latest.low,
        close: double.infinity,
      ),
    );
    // 2. Inverted high/low + slightly earlier out-of-order timestamp
    chart.enqueueLiveCandle(
      Candle(
        timestampMs: latest.timestampMs - chart.timeframe.durationMs * 2,
        open: latest.close,
        high: latest.close - 5.0,
        low: latest.close + 8.0,
        close: latest.close + 1.0,
        volume: 500,
      ),
    );
    showStatus(
      'Fault injection test: NaN/Infinity dropped & inverted/out-of-order bar sanitized',
    );
  }

  // --- Symbols, ranges and timeframes --------------------------------------

  /// The feed of [symbol], started at [price] or its catalog price.
  SymbolFeed _feedFor(String symbol, [double? price]) {
    if (_feeds[symbol] case final feed?) return feed;
    final base =
        price ??
        symbolCatalog
            .firstWhere((SymbolQuote quote) => quote.symbol == symbol)
            .ltp;
    final isCall = symbol.contains('Call');
    final isOption = isCall || symbol.contains('Put');
    final nifty = _feeds[niftySymbol];
    final feed = SymbolFeed(
      List<Candle>.of(
        _history.generate(
          count: _historyMinutes,
          targetEndPrice: base,
          volatility: base * (isOption ? 0.01 : 0.00016),
          reference: nifty == null
              ? const <Candle>[]
              : nifty.minutes.take(_historyMinutes).toList(growable: false),
          // How strongly the symbol follows NIFTY.
          correlation: nifty == null
              ? 0.0
              : (isCall ? 0.6 : (isOption ? -0.6 : 0.075)),
        ),
      ),
      TickSimulator(math.Random(_rng.nextInt(1 << 30))),
      tickScale: isOption ? 0.0015 : 0.00006,
    );
    if (nifty != null) feed.catchUp(nifty);
    return _feeds[symbol] = feed;
  }

  static const int _historyMinutes = 600;

  /// Minute bars of [symbol] so far.
  List<Candle> minutesOf(String symbol) => _feedFor(symbol).minutes;

  /// Shows [symbol] in the selected chart.
  void loadSymbol(String symbol, double basePrice) {
    final pane = _active;
    if (replay.isActive) replay.exitReplay();
    if (symbol != pane.symbol) {
      _drawingsJson[pane.symbol] = drawings.exportJson();
      drawings.clearDrawings(includeLocked: true, recordHistory: false);
      final saved = _drawingsJson[symbol];
      if (saved != null && saved != '[]') drawings.importJson(saved);
      drawings.clearHistory();
      trades
        ..setOrders(const <ChartTradeOrder>[])
        ..setPositions(const <ChartTradePosition>[]);
    }
    pane.symbol = symbol;
    // Feeds that no chart uses stand still, so they may be behind.
    final feed = _feedFor(symbol, basePrice)..catchUp(_feedFor(niftySymbol));
    pane.load(feed);
    showStatus('Loaded $symbol @ ${feed.latest.close.toStringAsFixed(2)}');
    notifyListeners();
  }

  /// Change over the selected [range], from the bars currently loaded.
  RangeStats get rangeStats =>
      RangeStats.of(chart.displayCandles, chart.timeframe, range);

  void applyRange(String value, {required double viewportWidth}) {
    _active.range = value;
    notifyListeners();
    final total = chart.displayCandles.length;
    if (total == 0) return;
    final bars = math.min(
      rangeStats.targetBars,
      math.max(25.0, total.toDouble()),
    );
    final plotWidth = viewportWidth < 760
        ? math.max(100.0, viewportWidth - 80.0)
        : 900.0;
    chart.setViewportPosition(
      rightBarIndex: (total - 1) + chart.config.defaultRightWhitespaceBars,
      barSpacing: (plotWidth / bars).clamp(chart.config.minBarSpacing, 22.0),
    );
  }

  void setTimeframe(Timeframe timeframe, {required double viewportWidth}) {
    if (replay.isActive) replay.exitReplay();
    chart.setTimeframe(timeframe);
    _active.load(_feedFor(activeSymbol));
    applyRange(range, viewportWidth: viewportWidth);
  }

  // --- Chart options -------------------------------------------------------

  void toggleReplay() =>
      replay.isActive ? replay.exitReplay() : replay.startReplay();

  void toggleVolumeProfile() => chart.updateConfig(
    chart.config.copyWith(showVolumeProfile: !chart.config.showVolumeProfile),
  );

  void togglePercentScale() => chart.setPriceScaleMode(
    chart.priceScaleMode == PriceScaleMode.percentage
        ? PriceScaleMode.linear
        : PriceScaleMode.percentage,
  );

  /// Adds a comparison overlay for the catalog symbol at [index], or removes it.
  void toggleCompare(int index, Color color) {
    final quote = symbolCatalog[index];
    final id = compareId(quote);
    if (isCompared(quote)) {
      compare.removeSeries(id);
      return;
    }
    compare.addOrUpdateSeries(
      CompareSymbolSeries(
        id: id,
        symbol: quote.symbol,
        candles: _history.generate(
          count: math.max(60, chart.displayCandles.length),
          targetEndPrice: quote.ltp,
          volatility: math.max(0.8, quote.ltp * 0.008),
          timeframe: chart.timeframe,
          reference: chart.displayCandles,
          correlation: index.isEven ? 0.65 : -0.45,
        ),
        color: color,
      ),
    );
  }

  static String compareId(SymbolQuote quote) => 'cmp_${quote.symbol}';

  bool isCompared(SymbolQuote quote) =>
      compare.series.any((CompareSymbolSeries s) => s.id == compareId(quote));

  // --- Orders and alerts -----------------------------------------------------

  void placeQuickOrder(TradeSide side) {
    final order = _addOrder(side, _active.lastPrice);
    showStatus('Placed ${order.label} 50 @ ${order.price.toStringAsFixed(2)}');
  }

  void placeTapOrder(double price, TradeSide side) {
    final order = _addOrder(side, price);
    showStatus(
      'Tap & Trade placed ${order.label} @ ${price.toStringAsFixed(2)}',
    );
  }

  ChartTradeOrder _addOrder(TradeSide side, double price) {
    final order = ChartTradeOrder(
      id: 'ord_${_nextId++}',
      side: side,
      quantity: 50,
      price: price,
      label: side == TradeSide.buy ? 'BUY LMT' : 'SELL LMT',
    );
    trades.setOrders(<ChartTradeOrder>[...trades.orders, order]);
    return order;
  }

  void createQuickAlert() => createAlert(_active.lastPrice);

  void createAlert(double price) {
    final alert = ChartPriceAlert(
      id: 'alt_${_nextId++}',
      price: price,
      message: 'Price Alert @ ${price.toStringAsFixed(2)}',
    );
    trades.setAlerts(<ChartPriceAlert>[...trades.alerts, alert]);
    showStatus('Super Alert created @ ${price.toStringAsFixed(2)}');
  }

  /// Orders, positions and alerts of a chart, with samples at [demoPrice].
  TradeOverlayController _createTrades({double? demoPrice}) {
    void moved(String what, double p) =>
        showStatus('$what -> ${p.toStringAsFixed(2)}');
    final price = demoPrice ?? 0;
    return TradeOverlayController(
      orders: <ChartTradeOrder>[
        if (demoPrice != null)
          ChartTradeOrder(
            id: 'ord_limit_1',
            side: TradeSide.buy,
            quantity: 50,
            price: price - 18.0,
            label: 'LMT BUY',
          ),
      ],
      positions: <ChartTradePosition>[
        if (demoPrice != null)
          ChartTradePosition(
            id: 'pos_1',
            side: TradeSide.buy,
            quantity: 50,
            averagePrice: price - 8.0,
            stopLossPrice: price - 24.0,
            takeProfitPrice: price + 32.0,
            trailingStopDistance: 20.0,
            trailingStopStep: 1.0,
            label: 'NIFTY FUT',
          ),
      ],
      alerts: <ChartPriceAlert>[
        if (demoPrice != null)
          ChartPriceAlert(
            id: 'alt_breakout',
            price: price + 16.0,
            message: 'Breakout Alert',
          ),
      ],
      onOrderPriceChanged: (String id, double p) =>
          moved('Order $id dragged', p),
      onOrderCancelled: (String id) => showStatus('Order $id cancelled'),
      // Not onPositionSlChanged, which also reports every trailing stop move.
      onDragUpdate: (TradeOverlayTargetKind kind, String id, double p) {
        if (kind == TradeOverlayTargetKind.positionStopLoss) {
          moved('Position $id SL', p);
        }
      },
      onPositionTpChanged: (String id, double p) => moved('Position $id TP', p),
      onAlertPriceChanged: (String id, double p) => moved('Alert $id', p),
    );
  }

  // --- Snapshot --------------------------------------------------------------

  /// Renders the chart to a PNG. Returns false if disposed meanwhile.
  Future<bool> captureSnapshot(FintechChartTheme theme) async {
    final bytes = await ChartSnapshotExporter.renderOffscreenPng(
      candles: chart.displayCandles,
      timeframe: chart.timeframe,
      chartType: chart.chartType,
      theme: theme,
      config: chart.config,
      drawings: drawings.drawings,
      indicatorController: indicators,
      size: const Size(960, 520),
      pixelRatio: 1.5,
    );
    if (_disposed) return false;
    snapshot = bytes;
    showStatus(
      'Exported PNG snapshot (${(bytes.length / 1024).toStringAsFixed(1)} KB)',
    );
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    _streamTimer?.cancel();
    _countdownTimer.cancel();
    _statusTimer?.cancel();
    spot.dispose();
    sampledSpot.dispose();
    tickCount.dispose();
    status.dispose();
    for (final pane in panes) {
      pane.dispose();
    }
    super.dispose();
  }
}
