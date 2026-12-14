import 'dart:async';
import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

void main() {
  runApp(const FintechChartsDemoApp());
}

/// Pure-`widgets.dart` showcase app demonstrating all capabilities of
/// `package:fintech_charts` on Web (Chrome) & Desktop.
class FintechChartsDemoApp extends StatelessWidget {
  const FintechChartsDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'Fintech Charts Studio',
      color: const Color(0xFF38BDF8),
      pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) {
        return PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (BuildContext ctx, _, _) => builder(ctx),
        );
      },
      home: const _TradingWorkspace(),
    );
  }
}

enum _StreamRate {
  paused('Paused', 0),
  hz10('10 Hz', 10),
  hz100('100 Hz', 100),
  hz500('500 Hz', 500);

  const _StreamRate(this.label, this.ticksPerSec);
  final String label;
  final int ticksPerSec;
}

enum _WorkspaceLayout { single, dual, grid4 }

enum _SidebarTab { optionChain, watchlist, scanners, objectTree, dataWindow }

enum _MobileTab {
  chart,
  optionChain,
  watchlist,
  scanners,
  objectTree,
  dataWindow,
}

class _SymbolItem {
  const _SymbolItem({
    required this.symbol,
    required this.exchange,
    required this.ltp,
    required this.chgPct,
    required this.volatility,
  });

  final String symbol;
  final String exchange;
  final double ltp;
  final double chgPct;
  final double volatility;
}

class _OptionStrikeRow {
  const _OptionStrikeRow({
    required this.strike,
    required this.callOiK,
    required this.callOiVal,
    required this.callLtp,
    required this.callChgPct,
    required this.putLtp,
    required this.putChgPct,
    required this.putOiK,
    required this.putOiVal,
  });

  final int strike;
  final String callOiK;
  final double callOiVal;
  final double callLtp;
  final double callChgPct;
  final double putLtp;
  final double putChgPct;
  final String putOiK;
  final double putOiVal;
}

class _TradingWorkspace extends StatefulWidget {
  const _TradingWorkspace();

  @override
  State<_TradingWorkspace> createState() => _TradingWorkspaceState();
}

class _TradingWorkspaceState extends State<_TradingWorkspace> {
  static const List<_SymbolItem> _symbolCatalog = <_SymbolItem>[
    _SymbolItem(
      symbol: 'NIFTY50 INDEX',
      exchange: 'NSE',
      ltp: 25921.80,
      chgPct: 0.79,
      volatility: 4.2,
    ),
    _SymbolItem(
      symbol: 'BANKNIFTY',
      exchange: 'NSE',
      ltp: 53647.10,
      chgPct: 0.46,
      volatility: 18.0,
    ),
    _SymbolItem(
      symbol: 'SENSEX',
      exchange: 'BSE',
      ltp: 85578.32,
      chgPct: 0.54,
      volatility: 25.0,
    ),
    _SymbolItem(
      symbol: 'NIFTY 15 Dec 25850 Put',
      exchange: 'NFO',
      ltp: 94.50,
      chgPct: -53.0,
      volatility: 2.3,
    ),
    _SymbolItem(
      symbol: 'NIFTY 15 Dec 25900 Put',
      exchange: 'NFO',
      ltp: 113.90,
      chgPct: -51.0,
      volatility: 2.8,
    ),
    _SymbolItem(
      symbol: 'RELIANCE',
      exchange: 'NSE',
      ltp: 1312.40,
      chgPct: 1.42,
      volatility: 3.1,
    ),
    _SymbolItem(
      symbol: 'HDFCBANK',
      exchange: 'NSE',
      ltp: 1844.60,
      chgPct: -0.38,
      volatility: 3.8,
    ),
  ];

  static const List<_OptionStrikeRow> _optionRows = <_OptionStrikeRow>[
    _OptionStrikeRow(
      strike: 25650,
      callOiK: '984',
      callOiVal: 984,
      callLtp: 336.75,
      callChgPct: 48.0,
      putLtp: 40.70,
      putChgPct: -62.0,
      putOiK: '9,632',
      putOiVal: 9632,
    ),
    _OptionStrikeRow(
      strike: 25700,
      callOiK: '1,452',
      callOiVal: 1452,
      callLtp: 312.15,
      callChgPct: 49.0,
      putLtp: 45.20,
      putChgPct: -61.0,
      putOiK: '8,410',
      putOiVal: 8410,
    ),
    _OptionStrikeRow(
      strike: 25750,
      callOiK: '2,736',
      callOiVal: 2736,
      callLtp: 297.45,
      callChgPct: 51.0,
      putLtp: 50.40,
      putChgPct: -60.0,
      putOiK: '10,686',
      putOiVal: 10686,
    ),
    _OptionStrikeRow(
      strike: 25800,
      callOiK: '5,265',
      callOiVal: 5265,
      callLtp: 224.35,
      callChgPct: 55.0,
      putLtp: 76.50,
      putChgPct: -56.0,
      putOiK: '9,137',
      putOiVal: 9137,
    ),
    _OptionStrikeRow(
      strike: 25850,
      callOiK: '1,807',
      callOiVal: 1807,
      callLtp: 192.60,
      callChgPct: 56.0,
      putLtp: 94.50,
      putChgPct: -53.0,
      putOiK: '3,491',
      putOiVal: 3491,
    ),
    _OptionStrikeRow(
      strike: 25900,
      callOiK: '6,789',
      callOiVal: 6789,
      callLtp: 163.50,
      callChgPct: 59.0,
      putLtp: 113.90,
      putChgPct: -51.0,
      putOiK: '7,029',
      putOiVal: 7029,
    ),
    _OptionStrikeRow(
      strike: 25950,
      callOiK: '3,791',
      callOiVal: 3791,
      callLtp: 135.55,
      callChgPct: 59.0,
      putLtp: 136.25,
      putChgPct: -28.0,
      putOiK: '2,806',
      putOiVal: 2806,
    ),
    _OptionStrikeRow(
      strike: 26000,
      callOiK: '10,548',
      callOiVal: 10548,
      callLtp: 111.10,
      callChgPct: 57.0,
      putLtp: 163.00,
      putChgPct: 12.0,
      putOiK: '5,649',
      putOiVal: 5649,
    ),
    _OptionStrikeRow(
      strike: 26050,
      callOiK: '3,180',
      callOiVal: 3180,
      callLtp: 90.10,
      callChgPct: 54.0,
      putLtp: 191.75,
      putChgPct: -9.0,
      putOiK: '697',
      putOiVal: 697,
    ),
    _OptionStrikeRow(
      strike: 26100,
      callOiK: '7,250',
      callOiVal: 7250,
      callLtp: 72.20,
      callChgPct: 58.0,
      putLtp: 222.75,
      putChgPct: -41.0,
      putOiK: '1,291',
      putOiVal: 1291,
    ),
  ];

  late final List<Candle> _baseMinuteCandles;
  late final CandleChartController _primaryCtrl;
  late final CandleChartController _secondaryCtrl;
  late final CandleChartController _bankNiftyCtrl;
  late final CandleChartController _sensexCtrl;
  late final IndicatorController _primaryInd;
  late final IndicatorController _secondaryInd;
  late final ChartDrawController _drawCtrl;
  late final ChartDrawingBuilderController _builderCtrl;
  late final TradeOverlayController _tradeCtrl;
  late final CrossHairController _crossCtrl;
  late final ScriptController _scriptCtrl;
  late final BarReplayController _replayCtrl;
  late final CompareSymbolController _compareCtrl;

  final math.Random _rng = math.Random(42);
  Timer? _streamTimer;
  Timer? _countdownTimer;

  bool _isDark = true;
  String _activeSymbol = 'NIFTY50 INDEX';
  _WorkspaceLayout _layout = _WorkspaceLayout.single;
  _StreamRate _streamRate = _StreamRate.paused;

  bool _showOptionChain = true;
  _SidebarTab _sidebarTab = _SidebarTab.optionChain;
  _MobileTab _mobileTab = _MobileTab.chart;
  bool _mobileFullScreen = false;
  bool _showMobileDrawingToolbar = false;
  bool _showMobileRangeSheet = false;
  bool _showMobileIntervalSheet = false;
  bool _showMobileDrawingSheet = false;
  String _selectedExpiry = '15 Dec';
  String _selectedRange = '1D';
  bool _strikeDescending = false;
  bool _showChainSearch = false;
  String _chainFilter = '';
  bool _showChainSettings = false;
  bool _showChainOiBars = true;
  bool _showChainOiChg = true;
  bool _focusAtmOnly = false;
  int _chainFocusMode = 0; // 0 = both, -1 = Call focus, 1 = Put focus
  bool _showCanvasSettings = false;
  bool _showIndicatorsPanel = false;
  bool _showScriptEditor = false;
  bool _showSymbolSearch = false;
  bool _showCompareModal = false;
  bool _showLayoutMenu = false;
  bool _showLabMenu = false;
  bool _showCustomTfBar = false;
  int _customTfVal = 7;
  TimeframeUnit _customTfUnit = TimeframeUnit.minute;
  String _symbolQuery = '';
  bool _tapAndTradeEnabled = false;

  final ValueNotifier<double> _niftySpotNotifier = ValueNotifier<double>(
    25921.80,
  );
  double get _niftySpot => _niftySpotNotifier.value;
  set _niftySpot(double value) => _niftySpotNotifier.value = value;
  final double _niftyPrevClose = 25719.45;
  final ValueNotifier<int> _tickCountNotifier = ValueNotifier<int>(0);
  int get _totalTicksIngested => _tickCountNotifier.value;
  set _totalTicksIngested(int value) => _tickCountNotifier.value = value;
  double _streamRegime = 1.0;
  final ValueNotifier<String?> _statusToastNotifier = ValueNotifier<String?>(
    null,
  );
  set _statusToast(String? value) => _statusToastNotifier.value = value;
  Uint8List? _snapshotBytes;
  final Set<String> _bookmarkedContracts = <String>{};
  final Map<String, String> _drawingsBySymbolJson = <String, String>{};
  final Map<String, List<Candle>> _sourceCandlesBySymbol =
      <String, List<Candle>>{};
  final TextEditingController _chainFilterCtrl = TextEditingController();
  final FocusNode _chainFilterFocus = FocusNode();

  List<_OptionStrikeRow> get _computedOptionRows {
    final expiryAdd = _selectedExpiry == '22 Dec' ? 36.5 : 0.0;
    final spotDelta = _niftySpot - 25921.80;
    final rows = _optionRows.map((_OptionStrikeRow r) {
      final moneyness = (_niftySpot - r.strike) / 400.0;
      final callDelta = (0.52 + moneyness * 0.4).clamp(0.18, 0.88);
      final putDelta = callDelta - 1.0;
      final callLtp = math.max(
        2.5,
        r.callLtp + expiryAdd + spotDelta * callDelta,
      );
      final putLtp = math.max(
        2.5,
        r.putLtp + expiryAdd * 0.92 + spotDelta * putDelta,
      );
      return _OptionStrikeRow(
        strike: r.strike,
        callOiK: r.callOiK,
        callOiVal: r.callOiVal,
        callLtp: double.parse(callLtp.toStringAsFixed(2)),
        callChgPct: r.callChgPct,
        putLtp: double.parse(putLtp.toStringAsFixed(2)),
        putChgPct: r.putChgPct,
        putOiK: r.putOiK,
        putOiVal: r.putOiVal,
      );
    }).toList();

    var filtered = rows;
    final q = _chainFilter.trim();
    if (q.isNotEmpty) {
      filtered = filtered
          .where((r) => '${r.strike}'.contains(q))
          .toList(growable: false);
    } else if (_focusAtmOnly) {
      filtered = filtered
          .where((r) => (r.strike - _niftySpot).abs() <= 130.0)
          .toList(growable: false);
    }
    if (_strikeDescending) {
      filtered = filtered.reversed.toList(growable: false);
    }
    return filtered;
  }

  @override
  void initState() {
    super.initState();
    _baseMinuteCandles = List<Candle>.from(
      _generateIntradaySeries(
        count: 600,
        targetEndPrice: _niftySpot,
        volatility: 4.2,
      ),
    );
    _sourceCandlesBySymbol['NIFTY50 INDEX'] = _baseMinuteCandles;
    final resampled5m = CandleResampler.resample(
      _baseMinuteCandles,
      Timeframe.m5,
      marketHours: const MarketHours(),
    );

    const defaultCfg = CandleChartConfig(
      minBarSpacing: 0.25,
      defaultBarSpacing: 10.5,
      defaultRightWhitespaceBars: 10.0,
      showHighLowLabels: true,
      showVolumeOverlay: true,
      showSessionBreaks: true,
      showBarCountdown: true,
      useDirectionalLtpColor: true,
      showWatermark: true,
      watermarkText: 'NIFTY50',
      watermarkSecondaryText: '5m • NSE',
    );

    _primaryCtrl = CandleChartController(
      initialCandles: resampled5m,
      timeframe: Timeframe.m5,
      marketHours: const MarketHours(),
      config: defaultCfg,
    );

    final optCandles = _generateIntradaySeries(
      count: 120,
      targetEndPrice: 94.50,
      volatility: 2.1,
      timeframe: Timeframe.m5,
      underlyingCorrelation: -0.45,
    );
    _secondaryCtrl = CandleChartController(
      initialCandles: optCandles,
      timeframe: Timeframe.m5,
      marketHours: const MarketHours(),
      config: defaultCfg.copyWith(watermarkText: '25850 PE'),
    );
    _bankNiftyCtrl = CandleChartController(
      initialCandles: _generateIntradaySeries(
        count: 120,
        targetEndPrice: 53647.10,
        volatility: 18.0,
        timeframe: Timeframe.m5,
        underlyingCorrelation: 0.72,
      ),
      timeframe: Timeframe.m5,
      config: defaultCfg.copyWith(watermarkText: 'BANKNIFTY'),
    );
    _sensexCtrl = CandleChartController(
      initialCandles: _generateIntradaySeries(
        count: 120,
        targetEndPrice: 85578.32,
        volatility: 25.0,
        timeframe: Timeframe.m5,
        underlyingCorrelation: 0.80,
      ),
      timeframe: Timeframe.m5,
      config: defaultCfg.copyWith(watermarkText: 'SENSEX'),
    );

    _primaryInd = IndicatorController(chartController: _primaryCtrl)
      ..addIndicator(IndicatorType.ema);
    _secondaryInd = IndicatorController(chartController: _secondaryCtrl)
      ..addIndicator(IndicatorType.ema);

    final latest = _primaryCtrl.latestCandle!;
    _drawCtrl = ChartDrawController(
      initialDrawings: <ChartDrawingData>[
        ChartDrawingData(
          id: 'demo_trendline',
          type: DrawingType.trendline,
          anchors: <DrawingAnchorPoint>[
            DrawingAnchorPoint(
              timestampMs: resampled5m[resampled5m.length - 30].timestampMs,
              price: resampled5m[resampled5m.length - 30].low,
            ),
            DrawingAnchorPoint(
              timestampMs: resampled5m[resampled5m.length - 6].timestampMs,
              price: resampled5m[resampled5m.length - 6].high,
            ),
          ],
          style: const DrawingStyle(color: Color(0xFF38BDF8), strokeWidth: 1.8),
        ),
      ],
    );
    _builderCtrl = ChartDrawingBuilderController(drawController: _drawCtrl);
    _crossCtrl = CrossHairController();

    _tradeCtrl = TradeOverlayController(
      orders: <ChartTradeOrder>[
        ChartTradeOrder(
          id: 'ord_limit_1',
          side: TradeSide.buy,
          quantity: 50,
          price: latest.close - 18.0,
          label: 'LMT BUY',
        ),
      ],
      positions: <ChartTradePosition>[
        ChartTradePosition(
          id: 'pos_1',
          side: TradeSide.buy,
          quantity: 50,
          averagePrice: latest.close - 8.0,
          stopLossPrice: latest.close - 24.0,
          takeProfitPrice: latest.close + 32.0,
          trailingStopDistance: 20.0,
          trailingStopStep: 1.0,
          label: 'NIFTY FUT',
        ),
      ],
      alerts: <ChartPriceAlert>[
        ChartPriceAlert(
          id: 'alt_breakout',
          price: latest.close + 16.0,
          message: 'Breakout Alert',
        ),
      ],
      onOrderPriceChanged: (String id, double p) =>
          _setStatus('Order $id dragged -> ${p.toStringAsFixed(2)}'),
      onOrderCancelled: (String id) => _setStatus('Order $id cancelled'),
      onPositionSlChanged: (String id, double p) =>
          _setStatus('Position $id SL -> ${p.toStringAsFixed(2)}'),
      onPositionTpChanged: (String id, double p) =>
          _setStatus('Position $id TP -> ${p.toStringAsFixed(2)}'),
      onAlertPriceChanged: (String id, double p) =>
          _setStatus('Alert $id -> ${p.toStringAsFixed(2)}'),
    );

    _scriptCtrl = ScriptController(
      chartController: _primaryCtrl,
      indicatorController: _primaryInd,
      tradeOverlayController: _tradeCtrl,
    );
    _replayCtrl = BarReplayController(chartController: _primaryCtrl);
    _compareCtrl = CompareSymbolController();

    // Lightweight 1Hz countdown refresh for live bar-close pill when idle.
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_primaryCtrl.config.showBarCountdown && mounted) {
        _primaryCtrl.setTimeframe(_primaryCtrl.timeframe);
      }
    });
  }

  @override
  void dispose() {
    _streamTimer?.cancel();
    _countdownTimer?.cancel();
    _niftySpotNotifier.dispose();
    _tickCountNotifier.dispose();
    _statusToastNotifier.dispose();
    _chainFilterCtrl.dispose();
    _chainFilterFocus.dispose();
    _replayCtrl.dispose();
    _compareCtrl.dispose();
    _scriptCtrl.dispose();
    _tradeCtrl.dispose();
    _crossCtrl.dispose();
    _builderCtrl.dispose();
    _drawCtrl.dispose();
    _primaryInd.dispose();
    _secondaryInd.dispose();
    _primaryCtrl.dispose();
    _secondaryCtrl.dispose();
    _bankNiftyCtrl.dispose();
    _sensexCtrl.dispose();
    super.dispose();
  }

  List<Candle> _generateIntradaySeries({
    required int count,
    required double targetEndPrice,
    required double volatility,
    Timeframe timeframe = Timeframe.m1,
    double underlyingCorrelation = 0.0,
  }) {
    const marketHours = MarketHours();
    // Anchor at 15:15 IST (09:45 UTC) on a trading Friday and step backward
    // through real exchange sessions so bars and future whitespace align cleanly.
    final endAnchorMs = DateTime.utc(
      2025,
      12,
      12,
      9,
      45,
    ).millisecondsSinceEpoch;
    final firstMs = marketHours.timestampAfterTradingBars(
      anchorTimestampMs: endAnchorMs,
      barDelta: -(count - 1).toDouble(),
      timeframe: timeframe,
    );
    var ts = firstMs;
    var price = targetEndPrice;
    final raw = <Candle>[];

    final List<Candle> baseRef =
        (underlyingCorrelation != 0.0 && _primaryCtrl.displayCandles.isNotEmpty)
        ? _primaryCtrl.displayCandles
        : const <Candle>[];

    for (var i = 0; i < count; i++) {
      if (i > 0) {
        ts = marketHours.timestampAfterTradingBars(
          anchorTimestampMs: ts,
          barDelta: 1.0,
          timeframe: timeframe,
        );
      }
      final regime = 0.35 + 1.45 * math.pow(math.sin(i * 0.09).abs(), 2);
      final localVol = volatility * regime;
      var move =
          math.sin(i * 0.11) * localVol * 0.72 +
          (_rng.nextDouble() - 0.48) * localVol;

      if (baseRef.isNotEmpty && i > 0) {
        final refIdx = (baseRef.length - count + i).clamp(
          1,
          baseRef.length - 1,
        );
        final baseRet =
            (baseRef[refIdx].close - baseRef[refIdx - 1].close) /
            math.max(1.0, baseRef[refIdx - 1].close);
        move =
            baseRet * targetEndPrice * 16.0 * underlyingCorrelation +
            move * 0.35;
      }

      final open = math.max(1.5, price);
      final close = math.max(1.5, open + move);
      final wickSpan = math.max(0.15, localVol * 0.7);
      final high = math.max(open, close) + _rng.nextDouble() * wickSpan;
      final low = math.max(
        0.5,
        math.min(open, close) - _rng.nextDouble() * wickSpan,
      );
      price = close;
      // Correlate volume directly with price body/range and occasional bursts
      // so quiet doji clusters render small bars and breakouts produce spikes.
      final rangeRatio =
          ((high - low) + (close - open).abs()) / math.max(0.01, volatility);
      final burst = _rng.nextDouble() < 0.08
          ? (1.8 + _rng.nextDouble() * 1.6)
          : 1.0;
      final skewedBase = 120.0 + math.pow(_rng.nextDouble(), 2.2) * 1600.0;
      final barVolume = (skewedBase * (0.35 + rangeRatio * 1.45) * burst).clamp(
        120.0,
        22000.0,
      );
      raw.add(
        Candle(
          timestampMs: ts,
          open: open,
          high: high,
          low: low,
          close: close,
          volume: barVolume,
        ),
      );
    }

    if (raw.isEmpty) return raw;
    final actualLast = raw.last.close;
    final shift = targetEndPrice - actualLast;
    final floorMin = math.max(0.5, targetEndPrice * 0.08);
    if ((shift + raw.map((c) => c.low).reduce(math.min)) >= floorMin) {
      return raw
          .map(
            (Candle c) => Candle(
              timestampMs: c.timestampMs,
              open: double.parse((c.open + shift).toStringAsFixed(2)),
              high: double.parse((c.high + shift).toStringAsFixed(2)),
              low: double.parse((c.low + shift).toStringAsFixed(2)),
              close: double.parse((c.close + shift).toStringAsFixed(2)),
              volume: c.volume,
            ),
          )
          .toList(growable: false);
    }

    final ratio = targetEndPrice / math.max(0.01, actualLast);
    return raw
        .map(
          (Candle c) => Candle(
            timestampMs: c.timestampMs,
            open: double.parse((c.open * ratio).toStringAsFixed(2)),
            high: double.parse((c.high * ratio).toStringAsFixed(2)),
            low: double.parse((c.low * ratio).toStringAsFixed(2)),
            close: double.parse((c.close * ratio).toStringAsFixed(2)),
            volume: c.volume,
          ),
        )
        .toList(growable: false);
  }

  void _recordLiveCandleToSource(Candle tick) {
    final src = _sourceCandlesBySymbol.putIfAbsent(
      _activeSymbol,
      () => _activeSymbol == 'NIFTY50 INDEX'
          ? _baseMinuteCandles
          : List<Candle>.from(_primaryCtrl.candles),
    );
    if (src.isEmpty || tick.timestampMs > src.last.timestampMs) {
      src.add(tick);
      if (src.length > 25000) {
        src.removeRange(0, src.length - 25000);
      }
    } else if (tick.timestampMs == src.last.timestampMs) {
      src[src.length - 1] = tick;
    } else {
      while (src.isNotEmpty && src.last.timestampMs > tick.timestampMs) {
        src.removeLast();
      }
      if (src.isNotEmpty && src.last.timestampMs == tick.timestampMs) {
        final prev = src.last;
        src[src.length - 1] = Candle(
          timestampMs: tick.timestampMs,
          open: prev.open,
          high: math.max(prev.high, tick.high),
          low: math.min(prev.low, tick.low),
          close: tick.close,
          volume: tick.volume,
        );
      } else {
        src.add(tick);
      }
    }
  }

  ({double diff, double pct, double targetBars}) _computeRangeStats(
    List<Candle> candles,
    Timeframe tf,
    String range,
  ) {
    if (candles.isEmpty) {
      return (diff: 0.0, pct: 0.0, targetBars: 75.0);
    }
    const istOffsetMs = 19800000;
    const dayMs = 86400000;
    final barsPerSession = math.max(1, (375 * 60000 / tf.durationMs).round());
    final int targetDays = switch (range) {
      '1D' => 1,
      '5D' => 5,
      '1M' => 22,
      '3M' => 65,
      '1Y' => 252,
      _ => 1260,
    };

    var startIdx = 0;
    if (range == '1D' || range == '5D') {
      var seenDays = 0;
      var currentDay = -1;
      for (var i = candles.length - 1; i >= 0; i--) {
        final d = (candles[i].timestampMs + istOffsetMs) ~/ dayMs;
        if (d != currentDay) {
          seenDays++;
          if (seenDays > targetDays) {
            startIdx = i + 1;
            break;
          }
          currentDay = d;
        }
        startIdx = i;
      }
    } else if (range != 'All') {
      startIdx = math.max(0, candles.length - (targetDays * barsPerSession));
    }

    final anchorPrice = (range == '1D' && startIdx > 0)
        ? candles[startIdx - 1].close
        : candles[startIdx].open;
    final ltp = candles.last.close;
    final diff = ltp - anchorPrice;
    final pct = anchorPrice > 1e-6 ? (diff / anchorPrice) * 100.0 : 0.0;
    final spanBars = (candles.length - startIdx).toDouble();
    final targetBars = switch (range) {
      '1D' => math.max(
        25.0,
        math.min(spanBars, math.max(75.0, barsPerSession.toDouble())),
      ),
      _ => math.max(25.0, spanBars),
    };
    return (diff: diff, pct: pct, targetBars: targetBars);
  }

  void _setStatus(String msg) {
    if (!mounted) return;
    _statusToast = msg;
  }

  void _setStreamRate(_StreamRate rate) {
    _streamTimer?.cancel();
    setState(() => _streamRate = rate);
    if (rate.ticksPerSec == 0) return;

    // Emit in 20ms (~50fps) timer frames, batching ticks for 100/500 Hz tests.
    const intervalMs = 20;
    final ticksPerInterval = math.max(
      1,
      (rate.ticksPerSec * intervalMs) ~/ 1000,
    );
    _streamTimer = Timer.periodic(const Duration(milliseconds: intervalMs), (
      _,
    ) {
      if (!mounted) return;
      var tickCount = _totalTicksIngested;
      double? lastNiftyClose;
      for (var i = 0; i < ticksPerInterval; i++) {
        final latest = _primaryCtrl.latestCandle;
        if (latest == null) break;
        final rollNewBar = (tickCount % 30) == 29;
        if (rollNewBar) {
          // Shift activity regime per bar so quiet vs active bars vary 6x-10x.
          _streamRegime = 0.22 + math.pow(_rng.nextDouble(), 2.4) * 3.1;
        }
        final ts = rollNewBar
            ? const MarketHours().timestampAfterTradingBars(
                anchorTimestampMs: latest.timestampMs,
                barDelta: 1.0,
                timeframe: _primaryCtrl.timeframe,
              )
            : latest.timestampMs;
        final stepScale = math.max(0.5, latest.close * 0.00018) * _streamRegime;
        final delta = (_rng.nextDouble() - 0.49) * 2.4 * stepScale;
        final nextClose = math.max(10.0, latest.close + delta);
        final tickEffort = (delta.abs() / math.max(0.1, latest.close * 0.0001));
        final volIncrement =
            (15.0 + tickEffort * 140.0 + _rng.nextDouble() * 95.0) *
            _streamRegime;
        final tick = Candle(
          timestampMs: ts,
          open: rollNewBar ? latest.close : latest.open,
          high: rollNewBar
              ? math.max(latest.close, nextClose)
              : math.max(latest.high, nextClose),
          low: rollNewBar
              ? math.min(latest.close, nextClose)
              : math.min(latest.low, nextClose),
          close: nextClose,
          volume: rollNewBar
              ? (120.0 + _rng.nextDouble() * 600.0) * _streamRegime
              : latest.volume + volIncrement,
        );
        _primaryCtrl.enqueueLiveCandle(tick);
        _recordLiveCandleToSource(tick);
        if (_activeSymbol == 'NIFTY50 INDEX') {
          lastNiftyClose = nextClose;
        }
        tickCount++;
      }
      if (lastNiftyClose != null) {
        _niftySpot = lastNiftyClose;
      }
      _totalTicksIngested = tickCount;
    });
  }

  void _injectFaultyData() {
    final latest = _primaryCtrl.latestCandle!;
    // 1. NaN candle (must be dropped)
    _primaryCtrl.enqueueLiveCandle(
      Candle(
        timestampMs: latest.timestampMs,
        open: latest.open,
        high: double.nan,
        low: latest.low,
        close: double.infinity,
      ),
    );
    // 2. Inverted high/low + slightly earlier out-of-order timestamp
    _primaryCtrl.enqueueLiveCandle(
      Candle(
        timestampMs: latest.timestampMs - _primaryCtrl.timeframe.durationMs * 2,
        open: latest.close,
        high: latest.close - 5.0,
        low: latest.close + 8.0,
        close: latest.close + 1.0,
        volume: 500,
      ),
    );
    _setStatus(
      'Fault injection test: NaN/Infinity dropped & inverted/out-of-order bar sanitized',
    );
  }

  void _loadOptionContract({
    required String symbol,
    required double basePrice,
  }) {
    if (_replayCtrl.isActive) {
      _replayCtrl.exitReplay();
    }
    final bool isNifty = symbol == 'NIFTY50 INDEX';
    final bool isCall = symbol.contains('Call');
    final bool isPut = symbol.contains('Put');
    final corr = isNifty ? 0.0 : (isCall ? 0.65 : (isPut ? -0.58 : 0.7));

    final List<Candle> series;
    if (isNifty) {
      series = CandleResampler.resample(
        _baseMinuteCandles,
        _primaryCtrl.timeframe,
        marketHours: const MarketHours(),
      );
    } else {
      final base1m = _sourceCandlesBySymbol.putIfAbsent(
        symbol,
        () => List<Candle>.from(
          _generateIntradaySeries(
            count: 600,
            targetEndPrice: basePrice,
            volatility: math.max(0.4, basePrice * 0.008),
            timeframe: Timeframe.m1,
            underlyingCorrelation: corr,
          ),
        ),
      );
      series = CandleResampler.resample(
        base1m,
        _primaryCtrl.timeframe,
        marketHours: const MarketHours(),
      );
    }

    if (_layout == _WorkspaceLayout.dual) {
      _secondaryCtrl.setCandles(series);
      _secondaryCtrl.updateConfig(
        _secondaryCtrl.config.copyWith(watermarkText: symbol),
      );
      _setStatus('Switched right split-pane to $symbol');
    } else {
      _primaryCtrl.setCandles(series);
      _primaryCtrl.updateConfig(
        _primaryCtrl.config.copyWith(
          watermarkText: symbol,
          watermarkSecondaryText: '${_primaryCtrl.timeframe.label} • NSE',
        ),
      );
      if (symbol != _activeSymbol) {
        _drawingsBySymbolJson[_activeSymbol] = _drawCtrl.exportJson();
        _drawCtrl.clearDrawings(includeLocked: true, recordHistory: false);
        final saved = _drawingsBySymbolJson[symbol];
        if (saved != null && saved != '[]') {
          _drawCtrl.importJson(saved);
        }
        _drawCtrl.clearHistory();
        _tradeCtrl.setOrders(const <ChartTradeOrder>[]);
        _tradeCtrl.setPositions(const <ChartTradePosition>[]);
      }
      setState(() {
        _activeSymbol = symbol;
        _mobileTab = _MobileTab.chart;
        _statusToast =
            'Loaded $symbol @ ${series.last.close.toStringAsFixed(2)}';
      });
    }
  }

  void _placeQuickOrder(TradeSide side) {
    final p = _primaryCtrl.latestCandle?.close ?? 100.0;
    final label = side == TradeSide.buy ? 'BUY LMT' : 'SELL LMT';
    final ord = ChartTradeOrder(
      id: 'ord_${DateTime.now().millisecondsSinceEpoch}',
      side: side,
      quantity: 50,
      price: p,
      label: label,
    );
    _tradeCtrl.setOrders(<ChartTradeOrder>[..._tradeCtrl.orders, ord]);
    _setStatus('Placed $label 50 @ ${p.toStringAsFixed(2)}');
  }

  void _createQuickAlert() {
    final p = _primaryCtrl.latestCandle?.close ?? 100.0;
    final alt = ChartPriceAlert(
      id: 'alt_${DateTime.now().millisecondsSinceEpoch}',
      price: p,
      message: 'Price Alert @ ${p.toStringAsFixed(2)}',
    );
    _tradeCtrl.setAlerts(<ChartPriceAlert>[..._tradeCtrl.alerts, alt]);
    _setStatus('Super Alert created @ ${p.toStringAsFixed(2)}');
  }

  Future<void> _exportSnapshot() async {
    final bytes = await ChartSnapshotExporter.renderOffscreenPng(
      candles: _primaryCtrl.displayCandles,
      timeframe: _primaryCtrl.timeframe,
      chartType: _primaryCtrl.chartType,
      theme: _isDark
          ? FintechChartTheme.charcoalDark()
          : FintechChartTheme.light(),
      config: _primaryCtrl.config,
      drawings: _drawCtrl.drawings,
      indicatorController: _primaryInd,
      size: const Size(960, 520),
      pixelRatio: 1.5,
    );
    if (!mounted) return;
    setState(() {
      _snapshotBytes = bytes;
      _statusToast =
          'Exported PNG snapshot (${(bytes.length / 1024).toStringAsFixed(1)} KB)';
    });
  }

  void _applyRangePreset(String range) {
    setState(() => _selectedRange = range);
    final candles = _primaryCtrl.displayCandles;
    final total = candles.length;
    if (total == 0) return;
    final stats = _computeRangeStats(candles, _primaryCtrl.timeframe, range);
    final clamped = math.min(
      stats.targetBars,
      math.max(25.0, total.toDouble()),
    );
    final estPlotW = MediaQuery.sizeOf(context).width < 760
        ? math.max(220.0, MediaQuery.sizeOf(context).width - 80.0)
        : 900.0;
    final spacing = (estPlotW / clamped).clamp(
      _primaryCtrl.config.minBarSpacing,
      22.0,
    );
    _primaryCtrl.setViewportPosition(
      rightBarIndex:
          (total - 1) + _primaryCtrl.config.defaultRightWhitespaceBars,
      barSpacing: spacing,
    );
  }

  void _onResampleTimeframe(Timeframe tf) {
    final source =
        _sourceCandlesBySymbol[_activeSymbol] ?? _primaryCtrl.candles;
    final resampled = CandleResampler.resample(
      source,
      tf,
      marketHours: const MarketHours(),
    );
    if (resampled.isNotEmpty) {
      _primaryCtrl.setCandles(resampled);
      _applyRangePreset(_selectedRange);
    }
    _primaryCtrl.updateConfig(
      _primaryCtrl.config.copyWith(watermarkSecondaryText: '${tf.label} • NSE'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = _isDark
        ? FintechChartTheme.charcoalDark()
        : FintechChartTheme.light();
    final bg = _isDark ? const Color(0xFF000000) : const Color(0xFFF1F5F9);
    final cardBg = _isDark ? const Color(0xFF141414) : const Color(0xFFFFFFFF);
    final surfaceBg = _isDark
        ? const Color(0xFF222222)
        : const Color(0xFFF1F5F9);
    final border = _isDark ? const Color(0xFF282828) : const Color(0xFFD5DCE6);
    final fg = _isDark ? const Color(0xFFEEEEEE) : const Color(0xFF0F172A);
    final muted = _isDark ? const Color(0xFF9CA3AF) : const Color(0xFF64748B);
    const accent = Color(0xFF38BDF8);
    const bull = Color(0xFF0B9981);
    const bear = Color(0xFFF23645);
    final viewportSize = MediaQuery.sizeOf(context);
    final isCompact = viewportSize.width < 760;
    final maxModalW = math.max(260.0, viewportSize.width - 24.0);
    final maxModalH = math.max(260.0, viewportSize.height - 96.0);
    final anyModalOpen =
        _showIndicatorsPanel ||
        _showCanvasSettings ||
        _showScriptEditor ||
        _showSymbolSearch ||
        _showCompareModal ||
        _showLayoutMenu ||
        _showLabMenu ||
        _showMobileRangeSheet ||
        _showMobileIntervalSheet ||
        _showMobileDrawingSheet ||
        _snapshotBytes != null;

    void closeAllModals() {
      setState(() {
        _showIndicatorsPanel = false;
        _showCanvasSettings = false;
        _showScriptEditor = false;
        _showSymbolSearch = false;
        _showCompareModal = false;
        _showLayoutMenu = false;
        _showLabMenu = false;
        _showMobileRangeSheet = false;
        _showMobileIntervalSheet = false;
        _showMobileDrawingSheet = false;
        _snapshotBytes = null;
      });
    }

    final nowIst = DateTime.now().toUtc().add(
      const Duration(hours: 5, minutes: 30),
    );
    final clockText =
        '${nowIst.hour.toString().padLeft(2, '0')}:'
        '${nowIst.minute.toString().padLeft(2, '0')}:'
        '${nowIst.second.toString().padLeft(2, '0')} IST';

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (anyModalOpen) {
            closeAllModals();
          } else if (_builderCtrl.isBuilding) {
            _builderCtrl.cancel();
          } else {
            _drawCtrl.selectDrawing(null);
          }
        },
        const SingleActivator(LogicalKeyboardKey.slash): () =>
            setState(() => _showIndicatorsPanel = !_showIndicatorsPanel),
        const SingleActivator(LogicalKeyboardKey.keyW, shift: true): () =>
            setState(() {
              if (isCompact) {
                _mobileTab = _mobileTab == _MobileTab.watchlist
                    ? _MobileTab.chart
                    : _MobileTab.watchlist;
                _sidebarTab = _SidebarTab.watchlist;
              } else if (_showOptionChain &&
                  _sidebarTab == _SidebarTab.watchlist) {
                _showOptionChain = false;
              } else {
                _showOptionChain = true;
                _sidebarTab = _SidebarTab.watchlist;
              }
            }),
        const SingleActivator(LogicalKeyboardKey.keyC, shift: true): () =>
            setState(() {
              if (isCompact) {
                _mobileTab = _mobileTab == _MobileTab.scanners
                    ? _MobileTab.chart
                    : _MobileTab.scanners;
                _sidebarTab = _SidebarTab.scanners;
              } else if (_showOptionChain &&
                  _sidebarTab == _SidebarTab.scanners) {
                _showOptionChain = false;
              } else {
                _showOptionChain = true;
                _sidebarTab = _SidebarTab.scanners;
              }
            }),
        const SingleActivator(LogicalKeyboardKey.keyR, alt: true):
            _primaryCtrl.resetView,
      },
      child: ColoredBox(
        color: bg,
        child: SafeArea(
          child: isCompact
              ? _buildMobileWorkspace(
                  theme: theme,
                  bg: bg,
                  cardBg: cardBg,
                  surfaceBg: surfaceBg,
                  border: border,
                  fg: fg,
                  muted: muted,
                  accent: accent,
                  bull: bull,
                  bear: bear,
                  viewportSize: viewportSize,
                  maxModalW: maxModalW,
                  maxModalH: maxModalH,
                  anyModalOpen: anyModalOpen,
                  closeAllModals: closeAllModals,
                )
              : Column(
                  children: <Widget>[
                    // Sleek Global Header Bar (#000000 pro-terminal dark)
                    Container(
                      height: 44,
                      color: bg,
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 6 : 10,
                      ),
                      child: Row(
                        children: <Widget>[
                          // Brand Logo Mark
                          Container(
                            width: 26,
                            height: 26,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: surfaceBg,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: border),
                            ),
                            child: const Text(
                              '▮▮',
                              style: TextStyle(
                                color: bull,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          SizedBox(width: isCompact ? 6 : 8),
                          // Layout Popover Trigger
                          GestureDetector(
                            key: const ValueKey<String>('layout_menu_btn'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() {
                              _showLabMenu = false;
                              _showLayoutMenu = !_showLayoutMenu;
                            }),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: isCompact ? 6 : 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: _showLayoutMenu ? accent : border,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    _layout == _WorkspaceLayout.single
                                        ? '□'
                                        : (_layout == _WorkspaceLayout.dual
                                              ? '◫'
                                              : '⊞'),
                                    style: TextStyle(color: fg, fontSize: 12),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '▾',
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(width: isCompact ? 6 : 10),
                          // Active Index Ticker Pill
                          Flexible(
                            child: GestureDetector(
                              onTap: () => setState(() {
                                _symbolQuery = '';
                                _showSymbolSearch = true;
                              }),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      'NIFTY50',
                                      style: TextStyle(
                                        color: fg,
                                        fontSize: isCompact ? 11.5 : 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    ValueListenableBuilder<double>(
                                      valueListenable: _niftySpotNotifier,
                                      builder:
                                          (
                                            BuildContext context,
                                            double spot,
                                            _,
                                          ) {
                                            final diff = spot - _niftyPrevClose;
                                            final pct =
                                                (diff / _niftyPrevClose) *
                                                100.0;
                                            return Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                Text(
                                                  spot.toStringAsFixed(2),
                                                  style: TextStyle(
                                                    color: fg,
                                                    fontSize: isCompact
                                                        ? 11.5
                                                        : 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                if (!isCompact) ...<Widget>[
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    '${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(2)} (${pct.toStringAsFixed(2)}%) ▾',
                                                    style: TextStyle(
                                                      color: diff >= 0
                                                          ? bull
                                                          : bear,
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            );
                                          },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (!isCompact)
                            const Spacer()
                          else
                            const SizedBox(width: 6),
                          // Center Capsule Pill: Live Tick Stream & QA Simulator Lab
                          GestureDetector(
                            key: const ValueKey<String>('lab_menu_btn'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() {
                              _showLayoutMenu = false;
                              _showLabMenu = !_showLabMenu;
                            }),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: isCompact ? 8 : 14,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: _streamRate != _StreamRate.paused
                                      ? bull
                                      : (_showLabMenu ? accent : border),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  ValueListenableBuilder<int>(
                                    valueListenable: _tickCountNotifier,
                                    builder: (BuildContext context, int ticks, _) {
                                      return Text(
                                        isCompact
                                            ? (_streamRate == _StreamRate.paused
                                                  ? 'Lab • $ticks'
                                                  : '⚡ ${_streamRate.label} • $ticks')
                                            : (_streamRate == _StreamRate.paused
                                                  ? 'fintech_charts Studio • Ticks: $ticks'
                                                  : '⚡ Streaming ${_streamRate.label} • Ticks: $ticks'),
                                        style: TextStyle(
                                          color:
                                              _streamRate == _StreamRate.paused
                                              ? fg
                                              : bull,
                                          fontSize: isCompact ? 10.5 : 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '›',
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (!isCompact) ...<Widget>[
                            const Spacer(),
                            // Live IST Clock Pill
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: border),
                              ),
                              child: Text(
                                '🕒 $clockText',
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 11,
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 8),
                          // Theme Quick Toggle Avatar Pill
                          GestureDetector(
                            key: const ValueKey<String>('btn_theme'),
                            onTap: () => setState(() => _isDark = !_isDark),
                            child: Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: surfaceBg,
                                shape: BoxShape.circle,
                                border: Border.all(color: border),
                              ),
                              child: Text(
                                _isDark ? '☾' : '☀',
                                style: TextStyle(color: fg, fontSize: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Main Workspace Cards Floating in #000000 Frame
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          ChartDrawingShortcuts(
                            drawController: _drawCtrl,
                            builderController: _builderCtrl,
                            chartController: _primaryCtrl,
                            crossHairController: _crossCtrl,
                            onOpenIndicators: () =>
                                setState(() => _showIndicatorsPanel = true),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(6, 0, 2, 6),
                              child: Row(
                                children: <Widget>[
                                  // Card 1: Full-Height Rounded Left Drawing Rail
                                  ChartDrawingToolbar(
                                    expand: true,
                                    borderRadius: 10.0,
                                    drawController: _drawCtrl,
                                    builderController: _builderCtrl,
                                    indicatorController: _primaryInd,
                                    tradeOverlayController: _tradeCtrl,
                                    backgroundColor: cardBg,
                                    flyoutColor: surfaceBg,
                                    borderColor: border,
                                    foregroundColor: fg,
                                    activeColor: accent,
                                  ),
                                  const SizedBox(width: 6),
                                  // Card 2: Center Chart Card (2-row header + full-bleed plot)
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: cardBg,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: border),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Column(
                                        children: <Widget>[
                                          // Chart Header Row 1: Search Symbol + LTP | Buy / Sell / Snapshot / Alert / Script
                                          _buildChartCardRow1(
                                            cardBg: cardBg,
                                            surfaceBg: surfaceBg,
                                            border: border,
                                            fg: fg,
                                            muted: muted,
                                            bull: bull,
                                            bear: bear,
                                          ),
                                          // Chart Header Row 2: Range Presets + Timeframes | Icon Strip (+, fx, Grid, Draw, Style, Settings, Maximize)
                                          _buildChartCardRow2(
                                            cardBg: cardBg,
                                            surfaceBg: surfaceBg,
                                            border: border,
                                            fg: fg,
                                            muted: muted,
                                            accent: accent,
                                          ),
                                          if (_showCustomTfBar)
                                            _buildCustomTimeframeStrip(
                                              cardBg: cardBg,
                                              surfaceBg: surfaceBg,
                                              border: border,
                                              fg: fg,
                                              muted: muted,
                                              accent: accent,
                                            ),
                                          // Full-Height Chart Plot + Resizable Sub-Panes + Bar Replay Bar
                                          Expanded(
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: <Widget>[
                                                _buildChartViewport(theme),
                                                ListenableBuilder(
                                                  listenable: _replayCtrl,
                                                  builder: (BuildContext context, _) {
                                                    if (!_replayCtrl.isActive) {
                                                      return const SizedBox.shrink();
                                                    }
                                                    return Positioned(
                                                      top: 8,
                                                      left: 12,
                                                      right:
                                                          _primaryCtrl
                                                              .config
                                                              .yAxisWidth +
                                                          12,
                                                      child: Align(
                                                        alignment:
                                                            Alignment.topCenter,
                                                        child:
                                                            BarReplayControls(
                                                              replayController:
                                                                  _replayCtrl,
                                                              backgroundColor:
                                                                  cardBg,
                                                              surfaceColor:
                                                                  surfaceBg,
                                                              borderColor:
                                                                  border,
                                                              foregroundColor:
                                                                  fg,
                                                              mutedColor: muted,
                                                              accentColor:
                                                                  accent,
                                                            ),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  // Card 3: Right Option Chain / Watchlist / Scanners Rounded Card (inline on desktop/tablet)
                                  if (_showOptionChain &&
                                      !isCompact) ...<Widget>[
                                    const SizedBox(width: 6),
                                    Container(
                                      width: 332,
                                      decoration: BoxDecoration(
                                        color: cardBg,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: border),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: _buildRightSidebarPanel(
                                        panelBg: cardBg,
                                        surfaceBg: surfaceBg,
                                        border: border,
                                        fg: fg,
                                        muted: muted,
                                        accent: accent,
                                      ),
                                    ),
                                  ],
                                  // Far-Right Persistent Vertical Navigation Rail
                                  SizedBox(
                                    width: isCompact ? 46 : 52,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      child: Column(
                                        children: <Widget>[
                                          _RailTabBtn(
                                            key: const ValueKey<String>(
                                              'rail_watchlist',
                                            ),
                                            icon: '★',
                                            label: 'Watchlist',
                                            active:
                                                _showOptionChain &&
                                                _sidebarTab ==
                                                    _SidebarTab.watchlist,
                                            accent: accent,
                                            fg: fg,
                                            muted: muted,
                                            onTap: () => setState(() {
                                              if (_showOptionChain &&
                                                  _sidebarTab ==
                                                      _SidebarTab.watchlist) {
                                                _showOptionChain = false;
                                              } else {
                                                _showOptionChain = true;
                                                _sidebarTab =
                                                    _SidebarTab.watchlist;
                                              }
                                            }),
                                          ),
                                          const SizedBox(height: 12),
                                          _RailTabBtn(
                                            key: const ValueKey<String>(
                                              'rail_scanners',
                                            ),
                                            icon: '⚡',
                                            label: 'Scanners',
                                            active:
                                                _showOptionChain &&
                                                _sidebarTab ==
                                                    _SidebarTab.scanners,
                                            accent: accent,
                                            fg: fg,
                                            muted: muted,
                                            onTap: () => setState(() {
                                              if (_showOptionChain &&
                                                  _sidebarTab ==
                                                      _SidebarTab.scanners) {
                                                _showOptionChain = false;
                                              } else {
                                                _showOptionChain = true;
                                                _sidebarTab =
                                                    _SidebarTab.scanners;
                                              }
                                            }),
                                          ),
                                          const SizedBox(height: 12),
                                          _RailTabBtn(
                                            key: const ValueKey<String>(
                                              'rail_option_chain',
                                            ),
                                            icon: '⛓',
                                            label: 'Option Chain',
                                            active:
                                                _showOptionChain &&
                                                _sidebarTab ==
                                                    _SidebarTab.optionChain,
                                            accent: accent,
                                            fg: fg,
                                            muted: muted,
                                            onTap: () => setState(() {
                                              if (_showOptionChain &&
                                                  _sidebarTab ==
                                                      _SidebarTab.optionChain) {
                                                _showOptionChain = false;
                                              } else {
                                                _showOptionChain = true;
                                                _sidebarTab =
                                                    _SidebarTab.optionChain;
                                              }
                                            }),
                                          ),
                                          const SizedBox(height: 12),
                                          _RailTabBtn(
                                            key: const ValueKey<String>(
                                              'rail_layers',
                                            ),
                                            icon: '▤',
                                            label: 'Layers',
                                            active:
                                                _showOptionChain &&
                                                _sidebarTab ==
                                                    _SidebarTab.objectTree,
                                            accent: accent,
                                            fg: fg,
                                            muted: muted,
                                            onTap: () => setState(() {
                                              if (_showOptionChain &&
                                                  _sidebarTab ==
                                                      _SidebarTab.objectTree) {
                                                _showOptionChain = false;
                                              } else {
                                                _showOptionChain = true;
                                                _sidebarTab =
                                                    _SidebarTab.objectTree;
                                              }
                                            }),
                                          ),
                                          const SizedBox(height: 12),
                                          _RailTabBtn(
                                            key: const ValueKey<String>(
                                              'rail_data_window',
                                            ),
                                            icon: 'ℹ',
                                            label: 'Data',
                                            active:
                                                _showOptionChain &&
                                                _sidebarTab ==
                                                    _SidebarTab.dataWindow,
                                            accent: accent,
                                            fg: fg,
                                            muted: muted,
                                            onTap: () => setState(() {
                                              if (_showOptionChain &&
                                                  _sidebarTab ==
                                                      _SidebarTab.dataWindow) {
                                                _showOptionChain = false;
                                              } else {
                                                _showOptionChain = true;
                                                _sidebarTab =
                                                    _SidebarTab.dataWindow;
                                              }
                                            }),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Mobile/Compact Option Chain Drawer Overlay
                          if (_showOptionChain && isCompact) ...<Widget>[
                            Positioned(
                              top: 0,
                              bottom: 0,
                              left: 0,
                              right: 50,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () =>
                                    setState(() => _showOptionChain = false),
                                child: const ColoredBox(
                                  color: Color(0x66000000),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 0,
                              bottom: 6,
                              right: 52,
                              width: math.min(332.0, viewportSize.width - 62.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: border),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: _buildRightSidebarPanel(
                                  panelBg: cardBg,
                                  surfaceBg: surfaceBg,
                                  border: border,
                                  fg: fg,
                                  muted: muted,
                                  accent: accent,
                                ),
                              ),
                            ),
                          ],

                          // Selected Drawing Settings Floating Panel
                          ListenableBuilder(
                            listenable: _drawCtrl,
                            builder: (BuildContext context, _) {
                              if (_drawCtrl.selectedDrawing == null) {
                                return const SizedBox.shrink();
                              }
                              return Positioned(
                                bottom: 48,
                                left: isCompact ? 50 : 60,
                                right: (!isCompact && _showOptionChain)
                                    ? 404
                                    : 56,
                                child: Align(
                                  alignment: Alignment.bottomLeft,
                                  child: DrawingSettingsPanel(
                                    drawController: _drawCtrl,
                                    backgroundColor: cardBg,
                                    borderColor: border,
                                    foregroundColor: fg,
                                    activeColor: accent,
                                  ),
                                ),
                              );
                            },
                          ),

                          // Optional Dismissible Event Toast
                          _buildStatusToastOverlay(
                            surfaceBg: surfaceBg,
                            border: border,
                            fg: fg,
                            muted: muted,
                            leftInset: 60,
                            rightInset: _showOptionChain ? 404 : 60,
                          ),

                          ..._buildModalLayers(
                            cardBg: cardBg,
                            surfaceBg: surfaceBg,
                            border: border,
                            fg: fg,
                            muted: muted,
                            accent: accent,
                            bull: bull,
                            maxModalW: maxModalW,
                            maxModalH: maxModalH,
                            anyModalOpen: anyModalOpen,
                            closeAllModals: closeAllModals,
                            isCompact: false,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildStatusToastOverlay({
    required Color surfaceBg,
    required Color border,
    required Color fg,
    required Color muted,
    required double leftInset,
    required double rightInset,
    double bottomInset = 34,
  }) {
    return ValueListenableBuilder<String?>(
      valueListenable: _statusToastNotifier,
      builder: (BuildContext context, String? toast, _) {
        if (toast == null) return const SizedBox.shrink();
        return Positioned(
          bottom: bottomInset,
          left: leftInset,
          right: rightInset,
          child: Align(
            alignment: Alignment.bottomRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: surfaceBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      toast,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: fg, fontSize: 11),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _statusToast = null,
                    child: Text(
                      '✕',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildModalLayers({
    required Color cardBg,
    required Color surfaceBg,
    required Color border,
    required Color fg,
    required Color muted,
    required Color accent,
    required Color bull,
    required double maxModalW,
    required double maxModalH,
    required bool anyModalOpen,
    required VoidCallback closeAllModals,
    required bool isCompact,
  }) {
    return <Widget>[
      if (anyModalOpen)
        Positioned.fill(
          child: GestureDetector(
            key: const ValueKey<String>('modal_backdrop'),
            behavior: HitTestBehavior.opaque,
            onTap: closeAllModals,
            child: const ColoredBox(color: Color(0x7A000000)),
          ),
        ),
      if (_showLayoutMenu)
        Positioned(
          top: 4,
          left: isCompact ? 12 : 50,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _TopBtn(
                  key: const ValueKey<String>('layout_1'),
                  label: '1-Pane',
                  active: _layout == _WorkspaceLayout.single,
                  surface: surfaceBg,
                  border: border,
                  accent: accent,
                  fg: fg,
                  onTap: () => setState(() {
                    _layout = _WorkspaceLayout.single;
                    _showLayoutMenu = false;
                  }),
                ),
                const SizedBox(width: 6),
                _TopBtn(
                  key: const ValueKey<String>('layout_2'),
                  label: '2-Split',
                  active: _layout == _WorkspaceLayout.dual,
                  surface: surfaceBg,
                  border: border,
                  accent: accent,
                  fg: fg,
                  onTap: () => setState(() {
                    _layout = _WorkspaceLayout.dual;
                    _showLayoutMenu = false;
                  }),
                ),
                const SizedBox(width: 6),
                _TopBtn(
                  key: const ValueKey<String>('layout_4'),
                  label: '4-Grid',
                  active: _layout == _WorkspaceLayout.grid4,
                  surface: surfaceBg,
                  border: border,
                  accent: accent,
                  fg: fg,
                  onTap: () => setState(() {
                    _layout = _WorkspaceLayout.grid4;
                    _showLayoutMenu = false;
                  }),
                ),
              ],
            ),
          ),
        ),
      if (_showLabMenu)
        Align(
          alignment: Alignment.topCenter,
          child: Container(
            key: const ValueKey<String>('lab_popover'),
            margin: const EdgeInsets.only(top: 4, left: 10, right: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: border),
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                for (final r in _StreamRate.values)
                  _TopBtn(
                    key: ValueKey<String>('stream_${r.name}'),
                    label: r.label,
                    active: _streamRate == r,
                    surface: surfaceBg,
                    border: border,
                    accent: bull,
                    fg: fg,
                    onTap: () => _setStreamRate(r),
                  ),
                _TopBtn(
                  key: const ValueKey<String>('btn_inject_fault'),
                  label: 'Inject Faults',
                  active: false,
                  surface: surfaceBg,
                  border: const Color(0xFFF59E0B),
                  accent: const Color(0xFFF59E0B),
                  fg: const Color(0xFFF59E0B),
                  onTap: () {
                    setState(() => _showLabMenu = false);
                    _injectFaultyData();
                  },
                ),
                _TopBtn(
                  key: const ValueKey<String>('btn_tap_trade'),
                  label: _tapAndTradeEnabled ? 'Tap&Trade ON' : 'Tap&Trade',
                  active: _tapAndTradeEnabled,
                  surface: surfaceBg,
                  border: border,
                  accent: accent,
                  fg: fg,
                  onTap: () => setState(
                    () => _tapAndTradeEnabled = !_tapAndTradeEnabled,
                  ),
                ),
                _TopBtn(
                  key: const ValueKey<String>('btn_script_ide'),
                  label: 'DSL Script',
                  active: _showScriptEditor,
                  surface: surfaceBg,
                  border: border,
                  accent: const Color(0xFFA855F7),
                  fg: fg,
                  onTap: () => setState(() {
                    _showLabMenu = false;
                    _showScriptEditor = true;
                  }),
                ),
                _TopBtn(
                  key: const ValueKey<String>('btn_lab_replay'),
                  label: _replayCtrl.isActive ? 'Exit Replay' : 'Bar Replay',
                  active: _replayCtrl.isActive,
                  surface: surfaceBg,
                  border: border,
                  accent: accent,
                  fg: fg,
                  onTap: () {
                    if (_replayCtrl.isActive) {
                      _replayCtrl.exitReplay();
                    } else {
                      _replayCtrl.startReplay();
                    }
                    setState(() => _showLabMenu = false);
                  },
                ),
                _TopBtn(
                  key: const ValueKey<String>('btn_lab_compare'),
                  label: 'Compare (${_compareCtrl.series.length})',
                  active: _compareCtrl.series.isNotEmpty,
                  surface: surfaceBg,
                  border: border,
                  accent: const Color(0xFFA855F7),
                  fg: fg,
                  onTap: () => setState(() {
                    _showLabMenu = false;
                    _showCompareModal = true;
                  }),
                ),
                _TopBtn(
                  key: const ValueKey<String>('btn_lab_vpvr'),
                  label: 'VPVR',
                  active: _primaryCtrl.config.showVolumeProfile,
                  surface: surfaceBg,
                  border: border,
                  accent: const Color(0xFFF59E0B),
                  fg: fg,
                  onTap: () {
                    final next = !_primaryCtrl.config.showVolumeProfile;
                    _primaryCtrl.updateConfig(
                      _primaryCtrl.config.copyWith(showVolumeProfile: next),
                    );
                    setState(() => _showLabMenu = false);
                  },
                ),
              ],
            ),
          ),
        ),
      if (_showCompareModal)
        Center(
          child: Container(
            key: const ValueKey<String>('compare_symbol_modal'),
            width: math.min(360.0, maxModalW),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: border),
            ),
            child: ListenableBuilder(
              listenable: _compareCtrl,
              builder: (BuildContext context, _) {
                const compareColors = <Color>[
                  Color(0xFFA855F7),
                  Color(0xFFF59E0B),
                  Color(0xFF06B6D4),
                  Color(0xFFEC4899),
                ];
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Compare Symbols (% Return)',
                            style: TextStyle(
                              color: fg,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (_compareCtrl.series.isNotEmpty)
                          GestureDetector(
                            onTap: _compareCtrl.clear,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Text(
                                'Clear',
                                style: TextStyle(
                                  color: const Color(0xFFF23645),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        GestureDetector(
                          onTap: () =>
                              setState(() => _showCompareModal = false),
                          child: Text(
                            '✕',
                            style: TextStyle(color: muted, fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < _symbolCatalog.length; i++)
                      if (_symbolCatalog[i].symbol != _activeSymbol)
                        () {
                          final item = _symbolCatalog[i];
                          final id = 'cmp_${item.symbol}';
                          final existing = _compareCtrl.series.any(
                            (CompareSymbolSeries s) => s.id == id,
                          );
                          final color = compareColors[i % compareColors.length];
                          return GestureDetector(
                            key: ValueKey<String>('cmp_row_${item.symbol}'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              if (existing) {
                                _compareCtrl.removeSeries(id);
                              } else {
                                final cmpCandles = _generateIntradaySeries(
                                  count: math.max(
                                    60,
                                    _primaryCtrl.displayCandles.length,
                                  ),
                                  targetEndPrice: item.ltp,
                                  volatility: math.max(0.8, item.ltp * 0.008),
                                  timeframe: _primaryCtrl.timeframe,
                                  underlyingCorrelation: i.isEven
                                      ? 0.65
                                      : -0.45,
                                );
                                _compareCtrl.addOrUpdateSeries(
                                  CompareSymbolSeries(
                                    id: id,
                                    symbol: item.symbol,
                                    candles: cmpCandles,
                                    color: color,
                                  ),
                                );
                              }
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: existing
                                    ? color.withValues(alpha: 0.14)
                                    : surfaceBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: existing ? color : border,
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: color,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      item.symbol,
                                      style: TextStyle(
                                        color: fg,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    existing ? '✓ Added' : '+ Overlay',
                                    style: TextStyle(
                                      color: existing ? color : muted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }(),
                  ],
                );
              },
            ),
          ),
        ),
      if (_showSymbolSearch)
        Center(
          child: _SymbolSearchModal(
            catalog: _symbolCatalog,
            query: _symbolQuery,
            panelBg: cardBg,
            surfaceBg: surfaceBg,
            border: border,
            fg: fg,
            muted: muted,
            accent: accent,
            onQueryChanged: (String q) => setState(() => _symbolQuery = q),
            onSelectSymbol: (_SymbolItem item) {
              setState(() => _showSymbolSearch = false);
              _loadOptionContract(symbol: item.symbol, basePrice: item.ltp);
            },
            onClose: () => setState(() => _showSymbolSearch = false),
          ),
        ),
      if (_showCanvasSettings)
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxModalW,
              maxHeight: maxModalH,
            ),
            child: CanvasSettingsPanel(
              controller: _primaryCtrl,
              defaultWatermarkText: _activeSymbol,
              backgroundColor: cardBg,
              surfaceColor: surfaceBg,
              borderColor: border,
              foregroundColor: fg,
              mutedColor: muted,
              accentColor: accent,
              onClose: () => setState(() => _showCanvasSettings = false),
            ),
          ),
        ),
      if (_showIndicatorsPanel)
        Center(
          child: Container(
            key: const ValueKey<String>('indicators_modal'),
            width: math.min(440.0, maxModalW),
            height: math.min(520.0, maxModalH),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: border),
            ),
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: <Widget>[
                      Text(
                        'Indicators (25 Built-In)',
                        style: TextStyle(
                          color: fg,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () =>
                            setState(() => _showIndicatorsPanel = false),
                        child: Text(
                          '✕',
                          style: TextStyle(color: muted, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
                ActiveIndicatorsPanel(
                  indicatorController: _primaryInd,
                  backgroundColor: cardBg,
                  borderColor: border,
                  foregroundColor: fg,
                  accentColor: accent,
                ),
                Expanded(
                  child: IndicatorSelectorPanel(
                    indicatorController: _primaryInd,
                    backgroundColor: cardBg,
                    borderColor: border,
                    foregroundColor: fg,
                    accentColor: accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      if (_showScriptEditor)
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxModalW,
              maxHeight: maxModalH,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  ScriptEditorPanel(
                    scriptController: _scriptCtrl,
                    backgroundColor: cardBg,
                    surfaceColor: surfaceBg,
                    borderColor: border,
                    foregroundColor: fg,
                    mutedColor: muted,
                    accentColor: accent,
                    onClose: () => setState(() => _showScriptEditor = false),
                  ),
                  const SizedBox(height: 8),
                  ListenableBuilder(
                    listenable: _scriptCtrl,
                    builder: (BuildContext context, _) {
                      final rep = _scriptCtrl.backtestReport;
                      if (rep == null) return const SizedBox.shrink();
                      return BacktestReportCard(
                        report: rep,
                        backgroundColor: cardBg,
                        borderColor: border,
                        foregroundColor: fg,
                        mutedColor: muted,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      if (_snapshotBytes != null)
        Center(
          child: Container(
            width: math.min(560.0, maxModalW),
            constraints: BoxConstraints(maxHeight: maxModalH),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        'Offscreen PNG Export (${(_snapshotBytes!.length / 1024).toStringAsFixed(1)} KB)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => setState(() => _snapshotBytes = null),
                      child: Text(
                        '✕',
                        style: TextStyle(color: muted, fontSize: 14),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.memory(_snapshotBytes!, fit: BoxFit.contain),
                  ),
                ),
              ],
            ),
          ),
        ),
      if (isCompact && _showMobileRangeSheet)
        _buildMobileSheetContainer(
          key: const ValueKey<String>('mob_sheet_range'),
          title: 'Date Range',
          cardBg: cardBg,
          border: border,
          fg: fg,
          muted: muted,
          onClose: () => setState(() => _showMobileRangeSheet = false),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final r in const <String>[
                '1D',
                '5D',
                '1M',
                '3M',
                '1Y',
                '5Y',
                'All',
              ])
                _MobileChoiceChip(
                  label: r,
                  active: _selectedRange == r,
                  surface: surfaceBg,
                  border: border,
                  fg: fg,
                  accent: accent,
                  onTap: () {
                    _applyRangePreset(r);
                    setState(() => _showMobileRangeSheet = false);
                  },
                ),
            ],
          ),
        ),
      if (isCompact && _showMobileIntervalSheet)
        _buildMobileIntervalSheet(
          cardBg: cardBg,
          surfaceBg: surfaceBg,
          border: border,
          fg: fg,
          muted: muted,
          accent: accent,
        ),
      if (isCompact && _showMobileDrawingSheet)
        _buildMobileDrawingSheet(
          cardBg: cardBg,
          surfaceBg: surfaceBg,
          border: border,
          fg: fg,
          muted: muted,
          accent: accent,
          bear: const Color(0xFFF23645),
        ),
    ];
  }

  Widget _buildMobileWorkspace({
    required FintechChartTheme theme,
    required Color bg,
    required Color cardBg,
    required Color surfaceBg,
    required Color border,
    required Color fg,
    required Color muted,
    required Color accent,
    required Color bull,
    required Color bear,
    required Size viewportSize,
    required double maxModalW,
    required double maxModalH,
    required bool anyModalOpen,
    required VoidCallback closeAllModals,
  }) {
    final chartHeight = math.max(
      200.0,
      math.min(390.0, viewportSize.height * 0.44),
    );

    return Column(
      children: <Widget>[
        // Mobile Terminal Header (< | Ticker + Live Price | Search | Lab | Theme)
        Container(
          height: 48,
          color: bg,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: <Widget>[
              GestureDetector(
                key: const ValueKey<String>('mob_back_btn'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (_mobileFullScreen) {
                    setState(() => _mobileFullScreen = false);
                  } else if (_mobileTab != _MobileTab.chart) {
                    setState(() => _mobileTab = _MobileTab.chart);
                  } else if (_activeSymbol != 'NIFTY50 INDEX') {
                    _loadOptionContract(
                      symbol: 'NIFTY50 INDEX',
                      basePrice: _niftySpot,
                    );
                  } else {
                    setState(() {
                      _symbolQuery = '';
                      _showSymbolSearch = true;
                    });
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.only(right: 10, top: 4, bottom: 4),
                  child: Text(
                    _mobileFullScreen ? '✕' : '‹',
                    style: TextStyle(
                      color: fg,
                      fontSize: _mobileFullScreen ? 16 : 22,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() {
                    _symbolQuery = '';
                    _showSymbolSearch = true;
                  }),
                  child: ListenableBuilder(
                    listenable: _primaryCtrl,
                    builder: (BuildContext context, _) {
                      final candles = _primaryCtrl.displayCandles;
                      final latest = candles.isNotEmpty ? candles.last : null;
                      final ltp = latest?.close ?? _niftySpot;
                      final stats = _computeRangeStats(
                        candles,
                        _primaryCtrl.timeframe,
                        _selectedRange,
                      );
                      final diff = stats.diff;
                      final pct = stats.pct;
                      final isUp = diff >= 0;
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            _activeSymbol == 'NIFTY50 INDEX'
                                ? 'NIFTY50'
                                : _activeSymbol,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                            style: TextStyle(
                              color: fg,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.underline,
                              decorationStyle: TextDecorationStyle.dotted,
                            ),
                          ),
                          Row(
                            children: <Widget>[
                              Text(
                                ltp.toStringAsFixed(2),
                                style: TextStyle(
                                  color: fg,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '${isUp ? '+' : ''}${diff.toStringAsFixed(2)} (${pct.toStringAsFixed(2)}%) NSE',
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: isUp ? bull : bear,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              GestureDetector(
                key: const ValueKey<String>('tray_symbol_search'),
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() {
                  _symbolQuery = '';
                  _showSymbolSearch = !_showSymbolSearch;
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Text('🔍', style: TextStyle(color: fg, fontSize: 14)),
                ),
              ),
              GestureDetector(
                key: const ValueKey<String>('lab_menu_btn'),
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _showLabMenu = !_showLabMenu),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _streamRate != _StreamRate.paused ? bull : border,
                    ),
                  ),
                  child: Text(
                    _streamRate == _StreamRate.paused
                        ? '⚡'
                        : '⚡ ${_streamRate.label}',
                    style: TextStyle(
                      color: _streamRate == _StreamRate.paused ? fg : bull,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                key: const ValueKey<String>('btn_theme'),
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _isDark = !_isDark),
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: surfaceBg,
                    shape: BoxShape.circle,
                    border: Border.all(color: border),
                  ),
                  child: Text(
                    _isDark ? '☾' : '☀',
                    style: TextStyle(color: fg, fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Contextual OHLC / Drawing Step Pill or Mobile Sub-Tab Strip
        ListenableBuilder(
          listenable: Listenable.merge(<Listenable>[
            _crossCtrl,
            _builderCtrl,
            _primaryCtrl,
          ]),
          builder: (BuildContext context, _) {
            if (_builderCtrl.isBuilding) {
              final strategy = _builderCtrl.activeStrategy;
              final stepNum = _builderCtrl.draftAnchors.length + 1;
              final totalSteps = strategy?.requiredPointCount ?? 2;
              return Container(
                key: const ValueKey<String>('mob_drawing_banner'),
                margin: const EdgeInsets.fromLTRB(10, 2, 10, 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$stepNum of $totalSteps',
                        style: TextStyle(
                          color: muted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _builderCtrl.stepPrompt ?? 'Move cursor & tap point',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: _builderCtrl.cancel,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          '✕',
                          style: TextStyle(color: muted, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }

            final snapped = _crossCtrl.state.snappedCandle;
            if (_crossCtrl.isActive && snapped != null) {
              final chg = snapped.close - snapped.open;
              final pct = snapped.open > 1e-6
                  ? (chg / snapped.open) * 100.0
                  : 0.0;
              final up = chg >= 0;
              return Container(
                key: const ValueKey<String>('mob_crosshair_ohlc_pill'),
                margin: const EdgeInsets.fromLTRB(10, 2, 10, 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          _OhlcSpan(
                            'O',
                            snapped.open.toStringAsFixed(2),
                            fg,
                            muted,
                          ),
                          _OhlcSpan(
                            'H',
                            snapped.high.toStringAsFixed(2),
                            fg,
                            muted,
                          ),
                          _OhlcSpan(
                            'L',
                            snapped.low.toStringAsFixed(2),
                            fg,
                            muted,
                          ),
                          _OhlcSpan(
                            'C',
                            snapped.close.toStringAsFixed(2),
                            fg,
                            muted,
                          ),
                          _OhlcSpan(
                            'V',
                            _formatCompactVol(snapped.volume),
                            fg,
                            muted,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '%chg: ${chg.toStringAsFixed(2)} (${pct.toStringAsFixed(2)}%)',
                      style: TextStyle(
                        color: up ? bull : bear,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }

            if (_mobileFullScreen) return const SizedBox.shrink();

            return Container(
              height: 36,
              decoration: BoxDecoration(
                color: bg,
                border: Border(bottom: BorderSide(color: border)),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  children: <Widget>[
                    _MobileSubTab(
                      key: const ValueKey<String>('mob_tab_chart'),
                      label: 'Chart',
                      active: _mobileTab == _MobileTab.chart,
                      fg: fg,
                      muted: muted,
                      onTap: () =>
                          setState(() => _mobileTab = _MobileTab.chart),
                    ),
                    _MobileSubTab(
                      key: const ValueKey<String>('mob_tab_option_chain'),
                      label: 'Option Chain',
                      active: _mobileTab == _MobileTab.optionChain,
                      fg: fg,
                      muted: muted,
                      onTap: () => setState(() {
                        _mobileTab = _MobileTab.optionChain;
                        _sidebarTab = _SidebarTab.optionChain;
                      }),
                    ),
                    _MobileSubTab(
                      key: const ValueKey<String>('mob_tab_watchlist'),
                      label: 'Watchlist',
                      active: _mobileTab == _MobileTab.watchlist,
                      fg: fg,
                      muted: muted,
                      onTap: () => setState(() {
                        _mobileTab = _MobileTab.watchlist;
                        _sidebarTab = _SidebarTab.watchlist;
                      }),
                    ),
                    _MobileSubTab(
                      key: const ValueKey<String>('mob_tab_scanners'),
                      label: 'Scanners',
                      active: _mobileTab == _MobileTab.scanners,
                      fg: fg,
                      muted: muted,
                      onTap: () => setState(() {
                        _mobileTab = _MobileTab.scanners;
                        _sidebarTab = _SidebarTab.scanners;
                      }),
                    ),
                    _MobileSubTab(
                      key: const ValueKey<String>('mob_tab_layers'),
                      label: 'Layers',
                      active: _mobileTab == _MobileTab.objectTree,
                      fg: fg,
                      muted: muted,
                      onTap: () => setState(() {
                        _mobileTab = _MobileTab.objectTree;
                        _sidebarTab = _SidebarTab.objectTree;
                      }),
                    ),
                    _MobileSubTab(
                      key: const ValueKey<String>('mob_tab_data'),
                      label: 'Data',
                      active: _mobileTab == _MobileTab.dataWindow,
                      fg: fg,
                      muted: muted,
                      onTap: () => setState(() {
                        _mobileTab = _MobileTab.dataWindow;
                        _sidebarTab = _SidebarTab.dataWindow;
                      }),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        // Main Mobile Body + Modals + Bottom Sheets
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              ChartDrawingShortcuts(
                drawController: _drawCtrl,
                builderController: _builderCtrl,
                chartController: _primaryCtrl,
                crossHairController: _crossCtrl,
                onOpenIndicators: () =>
                    setState(() => _showIndicatorsPanel = true),
                child: (_mobileTab != _MobileTab.chart && !_mobileFullScreen)
                    ? _buildRightSidebarPanel(
                        panelBg: cardBg,
                        surfaceBg: surfaceBg,
                        border: border,
                        fg: fg,
                        muted: muted,
                        accent: accent,
                        fullWidth: true,
                        hideCollapseButton: true,
                      )
                    : Column(
                        children: <Widget>[
                          // Chart Plot Card (full bleed, toggleable left drawing rail, bottom-right ⛶ fullscreen)
                          if (_mobileFullScreen)
                            Expanded(
                              child: _buildMobileChartBox(
                                theme: theme,
                                bg: bg,
                                cardBg: cardBg,
                                surfaceBg: surfaceBg,
                                border: border,
                                fg: fg,
                                accent: accent,
                              ),
                            )
                          else
                            SizedBox(
                              height: chartHeight,
                              child: _buildMobileChartBox(
                                theme: theme,
                                bg: bg,
                                cardBg: cardBg,
                                surfaceBg: surfaceBg,
                                border: border,
                                fg: fg,
                                accent: accent,
                              ),
                            ),
                          if (_mobileFullScreen)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                              child: _buildMobileActionTilesStrip(
                                cardBg: cardBg,
                                border: border,
                                fg: fg,
                                muted: muted,
                                accent: accent,
                              ),
                            )
                          else
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  10,
                                  10,
                                  10,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    _buildMobileActionTilesStrip(
                                      cardBg: cardBg,
                                      border: border,
                                      fg: fg,
                                      muted: muted,
                                      accent: accent,
                                    ),
                                    const SizedBox(height: 10),
                                    // 3 Quick Module Cards for mobile terminal
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: _MobileModuleCard(
                                            key: const ValueKey<String>(
                                              'mob_mod_option_chain',
                                            ),
                                            icon: '⛓',
                                            label: 'Option Chain',
                                            iconBg: const Color(0xFFDB2777),
                                            cardBg: cardBg,
                                            border: border,
                                            fg: fg,
                                            onTap: () => setState(() {
                                              _mobileTab =
                                                  _MobileTab.optionChain;
                                              _sidebarTab =
                                                  _SidebarTab.optionChain;
                                            }),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: _MobileModuleCard(
                                            key: const ValueKey<String>(
                                              'mob_mod_watchlist',
                                            ),
                                            icon: '★',
                                            label: 'Watchlist',
                                            iconBg: surfaceBg,
                                            cardBg: cardBg,
                                            border: border,
                                            fg: fg,
                                            onTap: () => setState(() {
                                              _mobileTab = _MobileTab.watchlist;
                                              _sidebarTab =
                                                  _SidebarTab.watchlist;
                                            }),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: _MobileModuleCard(
                                            key: const ValueKey<String>(
                                              'mob_mod_scanners',
                                            ),
                                            icon: '⚡',
                                            label: 'Scanners',
                                            iconBg: surfaceBg,
                                            cardBg: cardBg,
                                            border: border,
                                            fg: fg,
                                            onTap: () => setState(() {
                                              _mobileTab = _MobileTab.scanners;
                                              _sidebarTab =
                                                  _SidebarTab.scanners;
                                            }),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Live snapshot',
                                      style: TextStyle(
                                        color: fg,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ListenableBuilder(
                                      listenable: Listenable.merge(<Listenable>[
                                        _primaryCtrl,
                                        _primaryInd,
                                        _drawCtrl,
                                      ]),
                                      builder: (BuildContext context, _) {
                                        final c = _primaryCtrl.latestCandle;
                                        return Column(
                                          children: <Widget>[
                                            Row(
                                              children: <Widget>[
                                                Expanded(
                                                  child: _MobileStatTile(
                                                    label: 'Open',
                                                    value: c != null
                                                        ? c.open
                                                              .toStringAsFixed(
                                                                2,
                                                              )
                                                        : '—',
                                                    cardBg: cardBg,
                                                    border: border,
                                                    fg: fg,
                                                    muted: muted,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: _MobileStatTile(
                                                    label: 'High',
                                                    value: c != null
                                                        ? c.high
                                                              .toStringAsFixed(
                                                                2,
                                                              )
                                                        : '—',
                                                    cardBg: cardBg,
                                                    border: border,
                                                    fg: bull,
                                                    muted: muted,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: _MobileStatTile(
                                                    label: 'Low',
                                                    value: c != null
                                                        ? c.low.toStringAsFixed(
                                                            2,
                                                          )
                                                        : '—',
                                                    cardBg: cardBg,
                                                    border: border,
                                                    fg: bear,
                                                    muted: muted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            Row(
                                              children: <Widget>[
                                                Expanded(
                                                  child: _MobileStatTile(
                                                    label: 'Volume',
                                                    value: c != null
                                                        ? _formatCompactVol(
                                                            c.volume,
                                                          )
                                                        : '—',
                                                    cardBg: cardBg,
                                                    border: border,
                                                    fg: fg,
                                                    muted: muted,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: GestureDetector(
                                                    onTap: () {
                                                      const styles =
                                                          <CandleChartType>[
                                                            CandleChartType
                                                                .candle,
                                                            CandleChartType
                                                                .ohlcBars,
                                                            CandleChartType
                                                                .baseline,
                                                            CandleChartType
                                                                .heikinAshi,
                                                            CandleChartType
                                                                .area,
                                                            CandleChartType
                                                                .columns,
                                                            CandleChartType
                                                                .line,
                                                          ];
                                                      final idx = styles
                                                          .indexOf(
                                                            _primaryCtrl
                                                                .chartType,
                                                          );
                                                      _primaryCtrl.setChartType(
                                                        styles[(idx + 1) %
                                                            styles.length],
                                                      );
                                                    },
                                                    child: _MobileStatTile(
                                                      label: 'Chart Style ▾',
                                                      value:
                                                          switch (_primaryCtrl
                                                              .chartType) {
                                                            CandleChartType
                                                                .candle =>
                                                              'Candles',
                                                            CandleChartType
                                                                .hollowCandle =>
                                                              'Hollow',
                                                            CandleChartType
                                                                .ohlcBars =>
                                                              'Bars',
                                                            CandleChartType
                                                                .heikinAshi =>
                                                              'Heikin',
                                                            CandleChartType
                                                                .renko =>
                                                              'Renko',
                                                            CandleChartType
                                                                .line =>
                                                              'Line',
                                                            CandleChartType
                                                                .stepLine =>
                                                              'Step',
                                                            CandleChartType
                                                                .area =>
                                                              'Area',
                                                            CandleChartType
                                                                .baseline =>
                                                              'Baseline',
                                                            CandleChartType
                                                                .columns =>
                                                              'Columns',
                                                          },
                                                      cardBg: cardBg,
                                                      border: border,
                                                      fg: accent,
                                                      muted: muted,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: GestureDetector(
                                                    onTap: () => setState(
                                                      () => _tapAndTradeEnabled =
                                                          !_tapAndTradeEnabled,
                                                    ),
                                                    child: _MobileStatTile(
                                                      label: 'Tap & Trade',
                                                      value: _tapAndTradeEnabled
                                                          ? 'ON • ${_primaryInd.totalCount} ind'
                                                          : 'OFF • ${_drawCtrl.length} draw',
                                                      cardBg: cardBg,
                                                      border: border,
                                                      fg: _tapAndTradeEnabled
                                                          ? bull
                                                          : fg,
                                                      muted: muted,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          // Sticky Bottom Action Bar
                          Container(
                            height: 52,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: cardBg,
                              border: Border(top: BorderSide(color: border)),
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: GestureDetector(
                                    key: const ValueKey<String>(
                                      'btn_quick_buy',
                                    ),
                                    onTap: () =>
                                        _placeQuickOrder(TradeSide.buy),
                                    child: Container(
                                      height: 36,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: bull,
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: const Text(
                                        'Buy',
                                        style: TextStyle(
                                          color: Color(0xFFFFFFFF),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: GestureDetector(
                                    key: const ValueKey<String>(
                                      'btn_quick_sell',
                                    ),
                                    onTap: () =>
                                        _placeQuickOrder(TradeSide.sell),
                                    child: Container(
                                      height: 36,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: bear,
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: const Text(
                                        'Sell',
                                        style: TextStyle(
                                          color: Color(0xFFFFFFFF),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  key: const ValueKey<String>(
                                    'btn_quick_alert',
                                  ),
                                  onTap: _createQuickAlert,
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: surfaceBg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: border),
                                    ),
                                    child: Text(
                                      '⏰',
                                      style: TextStyle(color: fg, fontSize: 14),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  key: const ValueKey<String>('tray_snapshot'),
                                  onTap: _exportSnapshot,
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: surfaceBg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: border),
                                    ),
                                    child: Text(
                                      '📷',
                                      style: TextStyle(color: fg, fontSize: 14),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => setState(
                                    () =>
                                        _showScriptEditor = !_showScriptEditor,
                                  ),
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: surfaceBg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: border),
                                    ),
                                    child: Text(
                                      '💡',
                                      style: TextStyle(color: fg, fontSize: 14),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
              _buildStatusToastOverlay(
                surfaceBg: surfaceBg,
                border: border,
                fg: fg,
                muted: muted,
                leftInset: 12,
                rightInset: 12,
                bottomInset: 62,
              ),
              ..._buildModalLayers(
                cardBg: cardBg,
                surfaceBg: surfaceBg,
                border: border,
                fg: fg,
                muted: muted,
                accent: accent,
                bull: bull,
                maxModalW: maxModalW,
                maxModalH: maxModalH,
                anyModalOpen: anyModalOpen,
                closeAllModals: closeAllModals,
                isCompact: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMobileChartBox({
    required FintechChartTheme theme,
    required Color bg,
    required Color cardBg,
    required Color surfaceBg,
    required Color border,
    required Color fg,
    required Color accent,
  }) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (_showMobileDrawingToolbar)
                ChartDrawingToolbar(
                  expand: true,
                  borderRadius: 0.0,
                  drawController: _drawCtrl,
                  builderController: _builderCtrl,
                  indicatorController: _primaryInd,
                  tradeOverlayController: _tradeCtrl,
                  backgroundColor: cardBg,
                  flyoutColor: surfaceBg,
                  borderColor: border,
                  foregroundColor: fg,
                  activeColor: accent,
                ),
              Expanded(
                child: _buildChartViewport(theme, showInlineOhlc: false),
              ),
            ],
          ),
          // Bar Replay floating controls when active
          ListenableBuilder(
            listenable: _replayCtrl,
            builder: (BuildContext context, _) {
              if (!_replayCtrl.isActive) return const SizedBox.shrink();
              return Positioned(
                top: 6,
                left: _showMobileDrawingToolbar ? 50 : 8,
                right: _primaryCtrl.config.yAxisWidth + 8,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: BarReplayControls(
                    replayController: _replayCtrl,
                    backgroundColor: cardBg,
                    surfaceColor: surfaceBg,
                    borderColor: border,
                    foregroundColor: fg,
                    mutedColor: const Color(0xFF9CA3AF),
                    accentColor: accent,
                  ),
                ),
              );
            },
          ),
          // Bottom-right full-screen icon inside plot (mobile layout)
          Positioned(
            right: _primaryCtrl.config.yAxisWidth + 8,
            bottom: _primaryCtrl.config.xAxisHeight + 8,
            child: GestureDetector(
              key: const ValueKey<String>('mob_fullscreen_btn'),
              onTap: () =>
                  setState(() => _mobileFullScreen = !_mobileFullScreen),
              child: Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: bg.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: border),
                ),
                child: Text('⛶', style: TextStyle(color: fg, fontSize: 13)),
              ),
            ),
          ),
          // Selected Drawing Settings Floating Panel
          ListenableBuilder(
            listenable: _drawCtrl,
            builder: (BuildContext context, _) {
              if (_drawCtrl.selectedDrawing == null) {
                return const SizedBox.shrink();
              }
              return Positioned(
                bottom: _primaryCtrl.config.xAxisHeight + 8,
                left: _showMobileDrawingToolbar ? 52 : 8,
                right: _primaryCtrl.config.yAxisWidth + 42,
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: DrawingSettingsPanel(
                    drawController: _drawCtrl,
                    backgroundColor: cardBg,
                    borderColor: border,
                    foregroundColor: fg,
                    activeColor: accent,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMobileActionTilesStrip({
    required Color cardBg,
    required Color border,
    required Color fg,
    required Color muted,
    required Color accent,
  }) {
    return ListenableBuilder(
      listenable: _primaryCtrl,
      builder: (BuildContext context, _) {
        return Row(
          children: <Widget>[
            Expanded(
              child: _MobileActionTile(
                key: const ValueKey<String>('mob_card_range'),
                topText: _selectedRange,
                bottomText: 'Range',
                cardBg: cardBg,
                border: _showMobileRangeSheet ? accent : border,
                fg: fg,
                muted: muted,
                onTap: () => setState(() => _showMobileRangeSheet = true),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _MobileActionTile(
                key: const ValueKey<String>('mob_card_interval'),
                topText: _primaryCtrl.timeframe.label,
                bottomText: 'Interval',
                cardBg: cardBg,
                border: _showMobileIntervalSheet ? accent : border,
                fg: fg,
                muted: muted,
                onTap: () => setState(() => _showMobileIntervalSheet = true),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _MobileActionTile(
                key: const ValueKey<String>('mob_card_indicator'),
                topText: 'fx',
                bottomText: 'Indicator',
                cardBg: cardBg,
                border: _showIndicatorsPanel ? accent : border,
                fg: fg,
                muted: muted,
                isItalicTop: true,
                onTap: () => setState(() => _showIndicatorsPanel = true),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _MobileActionTile(
                key: const ValueKey<String>('mob_card_drawing'),
                topText: '✎',
                bottomText: 'Drawing',
                cardBg: cardBg,
                border: (_showMobileDrawingSheet || _showMobileDrawingToolbar)
                    ? accent
                    : border,
                fg: fg,
                muted: muted,
                onTap: () => setState(() => _showMobileDrawingSheet = true),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _MobileActionTile(
                key: const ValueKey<String>('mob_card_settings'),
                topText: '⚙',
                bottomText: 'Settings',
                cardBg: cardBg,
                border: _showCanvasSettings ? accent : border,
                fg: fg,
                muted: muted,
                onTap: () => setState(() => _showCanvasSettings = true),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMobileSheetContainer({
    required Key key,
    required String title,
    required Color cardBg,
    required Color border,
    required Color fg,
    required Color muted,
    required VoidCallback onClose,
    Widget? headerTrailing,
    required Widget child,
  }) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        key: key,
        constraints: BoxConstraints(
          maxHeight: math.max(260.0, MediaQuery.sizeOf(context).height * 0.72),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          border: Border(top: BorderSide(color: border)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: fg,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?headerTrailing,
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: onClose,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text(
                      '✕',
                      style: TextStyle(color: muted, fontSize: 15),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildMobileIntervalSheet({
    required Color cardBg,
    required Color surfaceBg,
    required Color border,
    required Color fg,
    required Color muted,
    required Color accent,
  }) {
    const secondTfs = <Timeframe>[
      Timeframe(5, TimeframeUnit.second),
      Timeframe(15, TimeframeUnit.second),
      Timeframe(30, TimeframeUnit.second),
    ];
    const minuteTfs = <Timeframe>[
      Timeframe.m1,
      Timeframe(2, TimeframeUnit.minute),
      Timeframe(3, TimeframeUnit.minute),
      Timeframe.m5,
      Timeframe(10, TimeframeUnit.minute),
      Timeframe.m15,
    ];
    const hourTfs = <Timeframe>[Timeframe.h1, Timeframe(4, TimeframeUnit.hour)];

    Widget buildTfRow(String heading, List<Timeframe> items) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(heading, style: TextStyle(color: muted, fontSize: 11.5)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final tf in items)
                _MobileChoiceChip(
                  label: tf.label,
                  active: _primaryCtrl.timeframe == tf,
                  surface: surfaceBg,
                  border: border,
                  fg: fg,
                  accent: accent,
                  onTap: () {
                    _primaryCtrl.setTimeframe(tf);
                    _onResampleTimeframe(tf);
                    setState(() => _showMobileIntervalSheet = false);
                  },
                ),
            ],
          ),
        ],
      );
    }

    return _buildMobileSheetContainer(
      key: const ValueKey<String>('mob_sheet_interval'),
      title: 'Time Interval',
      cardBg: cardBg,
      border: border,
      fg: fg,
      muted: muted,
      onClose: () => setState(() => _showMobileIntervalSheet = false),
      child: Flexible(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              buildTfRow('Second', secondTfs),
              const SizedBox(height: 12),
              buildTfRow('Minute', minuteTfs),
              const SizedBox(height: 12),
              buildTfRow('Hour', hourTfs),
              const SizedBox(height: 12),
              _buildCustomTimeframeStrip(
                cardBg: surfaceBg,
                surfaceBg: cardBg,
                border: border,
                fg: fg,
                muted: muted,
                accent: accent,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileDrawingSheet({
    required Color cardBg,
    required Color surfaceBg,
    required Color border,
    required Color fg,
    required Color muted,
    required Color accent,
    required Color bear,
  }) {
    final drawingTools = DrawingType.values
        .where((DrawingType t) => !t.isCursorTool)
        .toList(growable: false);

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[_drawCtrl, _builderCtrl]),
      builder: (BuildContext context, _) {
        return _buildMobileSheetContainer(
          key: const ValueKey<String>('mob_sheet_drawing'),
          title: 'Drawing Tools',
          cardBg: cardBg,
          border: border,
          fg: fg,
          muted: muted,
          headerTrailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              GestureDetector(
                onTap: _drawCtrl.canUndo ? _drawCtrl.undo : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '↩',
                    style: TextStyle(
                      color: _drawCtrl.canUndo
                          ? fg
                          : muted.withValues(alpha: 0.4),
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: _drawCtrl.canRedo ? _drawCtrl.redo : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '↪',
                    style: TextStyle(
                      color: _drawCtrl.canRedo
                          ? fg
                          : muted.withValues(alpha: 0.4),
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              GestureDetector(
                key: const ValueKey<String>('mob_clear_drawings'),
                onTap: () {
                  _drawCtrl.clearDrawings();
                  _setStatus('Removed unlocked drawings');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: bear.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: bear.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    'Clear (${_drawCtrl.length})',
                    style: TextStyle(
                      color: bear,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          onClose: () => setState(() => _showMobileDrawingSheet = false),
          child: Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _MobileSwitchRow(
                  key: const ValueKey<String>('mob_toggle_drawing_toolbar'),
                  label: 'Enable drawing toolbar',
                  value: _showMobileDrawingToolbar,
                  surface: surfaceBg,
                  border: border,
                  fg: fg,
                  accent: fg,
                  onTap: () => setState(
                    () =>
                        _showMobileDrawingToolbar = !_showMobileDrawingToolbar,
                  ),
                ),
                _MobileSwitchRow(
                  key: const ValueKey<String>('mob_toggle_magnet'),
                  label: 'Enable magnet',
                  value: _builderCtrl.magnetMode != ChartMagnetMode.off,
                  surface: surfaceBg,
                  border: border,
                  fg: fg,
                  accent: accent,
                  onTap: () => _builderCtrl.setMagnetMode(
                    _builderCtrl.magnetMode == ChartMagnetMode.off
                        ? ChartMagnetMode.strong
                        : ChartMagnetMode.off,
                  ),
                ),
                _MobileSwitchRow(
                  key: const ValueKey<String>('mob_toggle_hide_all'),
                  label: 'Hide all drawings',
                  value: _drawCtrl.hideAll,
                  surface: surfaceBg,
                  border: border,
                  fg: fg,
                  accent: accent,
                  onTap: () => _drawCtrl.setAllHidden(!_drawCtrl.hideAll),
                ),
                _MobileSwitchRow(
                  key: const ValueKey<String>('mob_toggle_lock_all'),
                  label: 'Lock all drawings',
                  value: _drawCtrl.lockAll,
                  surface: surfaceBg,
                  border: border,
                  fg: fg,
                  accent: accent,
                  onTap: () => _drawCtrl.setAllLocked(!_drawCtrl.lockAll),
                ),
                const SizedBox(height: 8),
                Text(
                  'Drawings',
                  style: TextStyle(
                    color: fg,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: ListView.builder(
                    itemCount: drawingTools.length,
                    itemBuilder: (BuildContext context, int idx) {
                      final tool = drawingTools[idx];
                      final active = _builderCtrl.activeTool == tool;
                      return GestureDetector(
                        key: ValueKey<String>('mob_tool_${tool.name}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          _builderCtrl.selectTool(tool);
                          setState(() {
                            _showMobileDrawingSheet = false;
                            _statusToast =
                                '${tool.label}: drag cursor or tap plot to draw';
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? accent.withValues(alpha: 0.12)
                                : const Color(0x00000000),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      tool.label,
                                      style: TextStyle(
                                        color: active ? accent : fg,
                                        fontSize: 13,
                                        fontWeight: active
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      tool.group.label,
                                      style: TextStyle(
                                        color: muted,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (active)
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _formatCompactVol(double vol) {
    if (vol >= 1e7) return '${(vol / 1e7).toStringAsFixed(2)}Cr';
    if (vol >= 1e5) return '${(vol / 1e5).toStringAsFixed(2)}L';
    if (vol >= 1e3) return '${(vol / 1e3).toStringAsFixed(1)}K';
    return vol.toStringAsFixed(0);
  }

  Widget _buildChartCardRow1({
    required Color cardBg,
    required Color surfaceBg,
    required Color border,
    required Color fg,
    required Color muted,
    required Color bull,
    required Color bear,
  }) {
    final isCompact = MediaQuery.sizeOf(context).width < 760;
    return Container(
      height: 40,
      color: cardBg,
      padding: EdgeInsets.symmetric(horizontal: isCompact ? 8 : 12),
      child: ListenableBuilder(
        listenable: _primaryCtrl,
        builder: (BuildContext context, _) {
          final candles = _primaryCtrl.displayCandles;
          final latest = candles.isNotEmpty ? candles.last : null;
          final ltp = latest?.close ?? 0.0;
          final stats = _computeRangeStats(
            candles,
            _primaryCtrl.timeframe,
            _selectedRange,
          );
          final diff = stats.diff;
          final pct = stats.pct;
          final isUp = diff >= 0;

          return Row(
            children: <Widget>[
              Expanded(
                child: GestureDetector(
                  key: const ValueKey<String>('tray_symbol_search'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() {
                    _symbolQuery = '';
                    _showSymbolSearch = !_showSymbolSearch;
                  }),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          '🔍 ',
                          style: TextStyle(color: muted, fontSize: 11),
                        ),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isCompact ? 76.0 : 220.0,
                          ),
                          child: Text(
                            _activeSymbol,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                            style: TextStyle(
                              color: fg,
                              fontSize: isCompact ? 11.0 : 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (latest != null) ...<Widget>[
                          const SizedBox(width: 5),
                          Text(
                            ltp.toStringAsFixed(2),
                            key: const ValueKey<String>('chart_header_ltp'),
                            style: TextStyle(
                              color: fg,
                              fontSize: isCompact ? 11.0 : 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (!isCompact) ...<Widget>[
                            const SizedBox(width: 6),
                            Text(
                              '${isUp ? '+' : ''}${diff.toStringAsFixed(2)} (${pct.toStringAsFixed(2)}%)',
                              key: const ValueKey<String>('chart_header_pct'),
                              style: TextStyle(
                                color: isUp ? bull : bear,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                key: const ValueKey<String>('btn_quick_buy'),
                onTap: () => _placeQuickOrder(TradeSide.buy),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 9 : 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: bull,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Text(
                    'Buy',
                    style: TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              SizedBox(width: isCompact ? 4 : 6),
              GestureDetector(
                key: const ValueKey<String>('btn_quick_sell'),
                onTap: () => _placeQuickOrder(TradeSide.sell),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 9 : 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: bear,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Text(
                    'Sell',
                    style: TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              SizedBox(width: isCompact ? 4 : 10),
              GestureDetector(
                key: const ValueKey<String>('tray_snapshot'),
                onTap: _exportSnapshot,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: isCompact ? 4 : 6),
                  child: Text(
                    '📷',
                    style: TextStyle(color: muted, fontSize: 13),
                  ),
                ),
              ),
              GestureDetector(
                key: const ValueKey<String>('btn_quick_alert'),
                onTap: _createQuickAlert,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: isCompact ? 4 : 6),
                  child: Text(
                    '⏰',
                    style: TextStyle(color: muted, fontSize: 13),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () =>
                    setState(() => _showScriptEditor = !_showScriptEditor),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: isCompact ? 4 : 6),
                  child: Text(
                    '💡',
                    style: TextStyle(color: muted, fontSize: 13),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildChartCardRow2({
    required Color cardBg,
    required Color surfaceBg,
    required Color border,
    required Color fg,
    required Color muted,
    required Color accent,
  }) {
    const tfs = <Timeframe>[
      Timeframe.m1,
      Timeframe(2, TimeframeUnit.minute),
      Timeframe(3, TimeframeUnit.minute),
      Timeframe.m5,
      Timeframe(10, TimeframeUnit.minute),
      Timeframe.m15,
    ];

    return Container(
      height: 30,
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(bottom: BorderSide(color: border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: ListenableBuilder(
        listenable: _primaryCtrl,
        builder: (BuildContext context, _) {
          return Row(
            children: <Widget>[
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      for (final r in const <String>[
                        '1D',
                        '5D',
                        '1M',
                        '3M',
                        '1Y',
                        '5Y',
                        'All',
                      ])
                        GestureDetector(
                          key: ValueKey<String>('range_$r'),
                          onTap: () => _applyRangePreset(r),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Text(
                              r,
                              style: TextStyle(
                                color: _selectedRange == r ? fg : muted,
                                fontSize: 11.5,
                                fontWeight: _selectedRange == r
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      Container(
                        width: 1,
                        height: 12,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        color: border,
                      ),
                      for (final tf in tfs)
                        GestureDetector(
                          key: ValueKey<String>('tf_${tf.label}'),
                          onTap: () {
                            _primaryCtrl.setTimeframe(tf);
                            _onResampleTimeframe(tf);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              tf.label,
                              style: TextStyle(
                                color: _primaryCtrl.timeframe == tf
                                    ? fg
                                    : muted,
                                fontSize: 11.5,
                                fontWeight: _primaryCtrl.timeframe == tf
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      GestureDetector(
                        key: const ValueKey<String>('tf_custom_toggle'),
                        onTap: () => setState(
                          () => _showCustomTfBar = !_showCustomTfBar,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: Text(
                            '+ ▾',
                            style: TextStyle(
                              color: _showCustomTfBar ? accent : muted,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              GestureDetector(
                key: const ValueKey<String>('tray_compare'),
                onTap: () =>
                    setState(() => _showCompareModal = !_showCompareModal),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '⊕',
                    style: TextStyle(
                      color: _compareCtrl.series.isNotEmpty || _showCompareModal
                          ? accent
                          : fg,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                key: const ValueKey<String>('tray_replay'),
                onTap: () {
                  if (_replayCtrl.isActive) {
                    _replayCtrl.exitReplay();
                  } else {
                    _replayCtrl.startReplay();
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '⏮',
                    style: TextStyle(
                      color: _replayCtrl.isActive ? accent : fg,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                key: const ValueKey<String>('tray_vpvr'),
                onTap: () {
                  final next = !_primaryCtrl.config.showVolumeProfile;
                  _primaryCtrl.updateConfig(
                    _primaryCtrl.config.copyWith(showVolumeProfile: next),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Text(
                    'VP',
                    style: TextStyle(
                      color: _primaryCtrl.config.showVolumeProfile
                          ? const Color(0xFFF59E0B)
                          : muted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                key: const ValueKey<String>('tray_scale_pct'),
                onTap: () {
                  final next =
                      _primaryCtrl.priceScaleMode == PriceScaleMode.percentage
                      ? PriceScaleMode.linear
                      : PriceScaleMode.percentage;
                  _primaryCtrl.setPriceScaleMode(next);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Text(
                    '%',
                    style: TextStyle(
                      color:
                          _primaryCtrl.priceScaleMode ==
                              PriceScaleMode.percentage
                          ? accent
                          : muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                key: const ValueKey<String>('tray_scale_log'),
                onTap: () => _primaryCtrl.setLogScale(!_primaryCtrl.isLogScale),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Text(
                    'L',
                    style: TextStyle(
                      color: _primaryCtrl.isLogScale ? accent : muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                key: const ValueKey<String>('tray_scale_inv'),
                onTap: () =>
                    _primaryCtrl.setInvertedScale(!_primaryCtrl.invertedScale),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Text(
                    '⇅',
                    style: TextStyle(
                      color: _primaryCtrl.invertedScale ? accent : muted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                key: const ValueKey<String>('tray_indicators'),
                onTap: () => setState(
                  () => _showIndicatorsPanel = !_showIndicatorsPanel,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Text(
                    'fx',
                    style: TextStyle(
                      color: _showIndicatorsPanel ? accent : fg,
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => setState(() {
                  _layout = _layout == _WorkspaceLayout.single
                      ? _WorkspaceLayout.dual
                      : (_layout == _WorkspaceLayout.dual
                            ? _WorkspaceLayout.grid4
                            : _WorkspaceLayout.single);
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Text('⊞', style: TextStyle(color: fg, fontSize: 13)),
                ),
              ),
              ChartStyleMenuButton(
                currentType: _primaryCtrl.chartType,
                surfaceColor: surfaceBg,
                borderColor: border,
                accentColor: accent,
                foregroundColor: fg,
                showBorder: false,
                compactIconOnly: true,
                onSelectType: _primaryCtrl.setChartType,
              ),
              GestureDetector(
                key: const ValueKey<String>('tray_canvas_settings'),
                onTap: () =>
                    setState(() => _showCanvasSettings = !_showCanvasSettings),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Text(
                    '⚙',
                    style: TextStyle(
                      color: _showCanvasSettings ? accent : fg,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () =>
                    setState(() => _showOptionChain = !_showOptionChain),
                child: Padding(
                  padding: const EdgeInsets.only(left: 7),
                  child: Text(
                    '⛶',
                    style: TextStyle(color: muted, fontSize: 13),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCustomTimeframeStrip({
    required Color cardBg,
    required Color surfaceBg,
    required Color border,
    required Color fg,
    required Color muted,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: <Widget>[
            Text(
              'Custom interval:',
              style: TextStyle(color: muted, fontSize: 11),
            ),
            const SizedBox(width: 8),
            _TopBtn(
              label: '−',
              active: false,
              surface: surfaceBg,
              border: border,
              accent: accent,
              fg: fg,
              onTap: () => setState(
                () => _customTfVal = (_customTfVal - 1).clamp(1, 240),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                '$_customTfVal',
                style: TextStyle(
                  color: fg,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _TopBtn(
              label: '+',
              active: false,
              surface: surfaceBg,
              border: border,
              accent: accent,
              fg: fg,
              onTap: () => setState(
                () => _customTfVal = (_customTfVal + 1).clamp(1, 240),
              ),
            ),
            const SizedBox(width: 8),
            for (final u in const <TimeframeUnit>[
              TimeframeUnit.second,
              TimeframeUnit.minute,
              TimeframeUnit.hour,
            ]) ...<Widget>[
              _TopBtn(
                label: u == TimeframeUnit.second
                    ? 's'
                    : (u == TimeframeUnit.minute ? 'm' : 'h'),
                active: _customTfUnit == u,
                surface: surfaceBg,
                border: border,
                accent: accent,
                fg: fg,
                onTap: () => setState(() => _customTfUnit = u),
              ),
              const SizedBox(width: 4),
            ],
            const SizedBox(width: 6),
            _TopBtn(
              label: 'Apply ${Timeframe(_customTfVal, _customTfUnit).label}',
              active: true,
              surface: surfaceBg,
              border: border,
              accent: accent,
              fg: fg,
              onTap: () {
                final tf = Timeframe(_customTfVal, _customTfUnit);
                _primaryCtrl.setTimeframe(tf);
                _onResampleTimeframe(tf);
                setState(() {
                  _showCustomTfBar = false;
                  _showMobileIntervalSheet = false;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRightSidebarPanel({
    required Color panelBg,
    required Color surfaceBg,
    required Color border,
    required Color fg,
    required Color muted,
    required Color accent,
    bool fullWidth = false,
    bool hideCollapseButton = false,
  }) {
    return Container(
      width: fullWidth ? double.infinity : 332,
      color: panelBg,
      child: switch (_sidebarTab) {
        _SidebarTab.optionChain => () {
          final rows = _computedOptionRows;
          var spotInserted = false;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Row 1: Interactive Search + Title + >> collapse
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: border)),
                ),
                child: Row(
                  children: <Widget>[
                    GestureDetector(
                      key: const ValueKey<String>('opt_search_toggle'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() {
                        _showChainSearch = !_showChainSearch;
                        if (!_showChainSearch) {
                          _chainFilter = '';
                          _chainFilterCtrl.clear();
                        } else {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) _chainFilterFocus.requestFocus();
                          });
                        }
                      }),
                      child: Text(
                        '🔍 ',
                        style: TextStyle(
                          color: _showChainSearch ? accent : muted,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    if (_showChainSearch)
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: surfaceBg,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: border),
                          ),
                          child: EditableText(
                            key: const ValueKey<String>('opt_chain_search'),
                            controller: _chainFilterCtrl,
                            focusNode: _chainFilterFocus,
                            style: TextStyle(color: fg, fontSize: 11),
                            cursorColor: accent,
                            backgroundCursorColor: surfaceBg,
                            onChanged: (String v) =>
                                setState(() => _chainFilter = v),
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: Text(
                          'NIFTY50 Option Chain',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            color: fg,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (!hideCollapseButton) ...<Widget>[
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => setState(() => _showOptionChain = false),
                        child: Text(
                          '>>',
                          style: TextStyle(
                            color: muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Row 2: < Call | Expiry ▾ + Settings ⚙ | Put >
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: border)),
                ),
                child: Row(
                  children: <Widget>[
                    GestureDetector(
                      key: const ValueKey<String>('opt_focus_call'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() {
                        _chainFocusMode = _chainFocusMode == -1 ? 0 : -1;
                      }),
                      child: Text(
                        '< Call',
                        style: TextStyle(
                          color: _chainFocusMode == -1
                              ? const Color(0xFF0B9981)
                              : muted,
                          fontSize: 11,
                          fontWeight: _chainFocusMode == -1
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      key: const ValueKey<String>('opt_expiry_toggle'),
                      onTap: () {
                        setState(() {
                          _selectedExpiry = _selectedExpiry == '15 Dec'
                              ? '22 Dec'
                              : '15 Dec';
                        });
                        // If user is currently viewing an option leg, refresh its series cleanly
                        for (final r in _computedOptionRows) {
                          if (_activeSymbol.contains('${r.strike} Call')) {
                            _loadOptionContract(
                              symbol: 'NIFTY $_selectedExpiry ${r.strike} Call',
                              basePrice: r.callLtp,
                            );
                            break;
                          } else if (_activeSymbol.contains(
                            '${r.strike} Put',
                          )) {
                            _loadOptionContract(
                              symbol: 'NIFTY $_selectedExpiry ${r.strike} Put',
                              basePrice: r.putLtp,
                            );
                            break;
                          }
                        }
                      },
                      child: Text(
                        '$_selectedExpiry ▾',
                        style: TextStyle(
                          color: fg,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      key: const ValueKey<String>('opt_chain_settings'),
                      onTap: () => setState(
                        () => _showChainSettings = !_showChainSettings,
                      ),
                      child: Text(
                        '⚙',
                        style: TextStyle(
                          color: _showChainSettings ? accent : muted,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      key: const ValueKey<String>('opt_focus_put'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() {
                        _chainFocusMode = _chainFocusMode == 1 ? 0 : 1;
                      }),
                      child: Text(
                        'Put >',
                        style: TextStyle(
                          color: _chainFocusMode == 1
                              ? const Color(0xFFF23645)
                              : muted,
                          fontSize: 11,
                          fontWeight: _chainFocusMode == 1
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Optional Chain Settings Row
              if (_showChainSettings)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: surfaceBg,
                    border: Border(bottom: BorderSide(color: border)),
                  ),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      _TopBtn(
                        label: 'OI Bars',
                        active: _showChainOiBars,
                        surface: panelBg,
                        border: border,
                        accent: accent,
                        fg: fg,
                        onTap: () => setState(
                          () => _showChainOiBars = !_showChainOiBars,
                        ),
                      ),
                      _TopBtn(
                        label: 'OI %',
                        active: _showChainOiChg,
                        surface: panelBg,
                        border: border,
                        accent: accent,
                        fg: fg,
                        onTap: () =>
                            setState(() => _showChainOiChg = !_showChainOiChg),
                      ),
                      _TopBtn(
                        label: 'ATM ±2',
                        active: _focusAtmOnly,
                        surface: panelBg,
                        border: border,
                        accent: accent,
                        fg: fg,
                        onTap: () =>
                            setState(() => _focusAtmOnly = !_focusAtmOnly),
                      ),
                    ],
                  ),
                ),
              // Column Labels: OI (K) | LTP | STRIKE ⇅ | LTP | OI (K)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                child: Row(
                  children: <Widget>[
                    if (_chainFocusMode != 1)
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            Text(
                              _chainFocusMode == -1 ? 'OI / Δ' : 'OI (K)',
                              style: TextStyle(color: muted, fontSize: 9.5),
                            ),
                            const Spacer(),
                            Text(
                              'LTP',
                              style: TextStyle(color: muted, fontSize: 9.5),
                            ),
                          ],
                        ),
                      ),
                    GestureDetector(
                      key: const ValueKey<String>('opt_strike_sort'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(
                        () => _strikeDescending = !_strikeDescending,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          _strikeDescending ? 'STRIKE ↓' : 'STRIKE ↑',
                          style: TextStyle(
                            color: _strikeDescending ? accent : muted,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    if (_chainFocusMode != -1)
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            Text(
                              'LTP',
                              style: TextStyle(color: muted, fontSize: 9.5),
                            ),
                            const Spacer(),
                            Text(
                              _chainFocusMode == 1 ? 'OI / Δ' : 'OI (K)',
                              style: TextStyle(color: muted, fontSize: 9.5),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  children: <Widget>[
                    for (final row in rows) ...<Widget>[
                      if (!spotInserted &&
                          (_strikeDescending
                              ? row.strike <= _niftySpot
                              : row.strike >= _niftySpot))
                        () {
                          spotInserted = true;
                          return GestureDetector(
                            key: const ValueKey<String>('btn_spot_pill'),
                            onTap: () => _loadOptionContract(
                              symbol: 'NIFTY50 INDEX',
                              basePrice: _niftySpot,
                            ),
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _isDark
                                    ? const Color(0xFFFFFFFF)
                                    : const Color(0xFF0F172A),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: ValueListenableBuilder<double>(
                                valueListenable: _niftySpotNotifier,
                                builder: (BuildContext context, double spot, _) {
                                  final d = spot - _niftyPrevClose;
                                  final p = (d / _niftyPrevClose) * 100.0;
                                  final up = d >= 0;
                                  final line =
                                      '${up ? '+' : ''}${d.toStringAsFixed(2)} (${p.toStringAsFixed(2)}%)';
                                  return Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      Flexible(
                                        child: Text(
                                          'NIFTY ${spot.toStringAsFixed(2)} ',
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 1,
                                          style: TextStyle(
                                            color: _isDark
                                                ? const Color(0xFF0F172A)
                                                : const Color(0xFFFFFFFF),
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      Flexible(
                                        child: Text(
                                          line,
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 1,
                                          style: TextStyle(
                                            color: up
                                                ? const Color(0xFF0B9981)
                                                : const Color(0xFFF23645),
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          );
                        }(),
                      _OptionChainRowWidget(
                        row: row,
                        niftySpot: _niftySpot,
                        maxOi: 11000.0,
                        focusMode: _chainFocusMode,
                        showOiBars: _showChainOiBars,
                        showOiChg: _showChainOiChg,
                        border: border,
                        surface: surfaceBg,
                        fg: fg,
                        muted: muted,
                        callBookmarked: _bookmarkedContracts.contains(
                          '${row.strike}_CE',
                        ),
                        putBookmarked: _bookmarkedContracts.contains(
                          '${row.strike}_PE',
                        ),
                        onOpenCall: () => _loadOptionContract(
                          symbol: 'NIFTY $_selectedExpiry ${row.strike} Call',
                          basePrice: row.callLtp,
                        ),
                        onOpenPut: () => _loadOptionContract(
                          symbol: 'NIFTY $_selectedExpiry ${row.strike} Put',
                          basePrice: row.putLtp,
                        ),
                        onToggleCallBookmark: () => setState(() {
                          final k = '${row.strike}_CE';
                          if (!_bookmarkedContracts.add(k)) {
                            _bookmarkedContracts.remove(k);
                            _setStatus(
                              'Removed ${row.strike} CE from Watchlist',
                            );
                          } else {
                            _setStatus('Added ${row.strike} CE to Watchlist');
                          }
                        }),
                        onTogglePutBookmark: () => setState(() {
                          final k = '${row.strike}_PE';
                          if (!_bookmarkedContracts.add(k)) {
                            _bookmarkedContracts.remove(k);
                            _setStatus(
                              'Removed ${row.strike} PE from Watchlist',
                            );
                          } else {
                            _setStatus('Added ${row.strike} PE to Watchlist');
                          }
                        }),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        }(),
        _SidebarTab.watchlist => () {
          final optRows = _computedOptionRows;
          final bookmarkedItems = <_SymbolItem>[
            for (final key in _bookmarkedContracts)
              for (final r in optRows)
                if (key == '${r.strike}_CE')
                  _SymbolItem(
                    symbol: 'NIFTY $_selectedExpiry ${r.strike} Call',
                    exchange: 'NFO ★',
                    ltp: r.callLtp,
                    chgPct: r.callChgPct,
                    volatility: 2.3,
                  )
                else if (key == '${r.strike}_PE')
                  _SymbolItem(
                    symbol: 'NIFTY $_selectedExpiry ${r.strike} Put',
                    exchange: 'NFO ★',
                    ltp: r.putLtp,
                    chgPct: r.putChgPct,
                    volatility: 2.3,
                  ),
          ];
          final watchItems = <_SymbolItem>[
            ...bookmarkedItems,
            ..._symbolCatalog,
          ];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: border)),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Watchlist (Shift+W)',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: TextStyle(
                          color: fg,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => setState(() => _showOptionChain = false),
                      child: Text('>>', style: TextStyle(color: muted)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  children: <Widget>[
                    for (final item in watchItems)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _loadOptionContract(
                          symbol: item.symbol,
                          basePrice: item.ltp,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            border: Border(bottom: BorderSide(color: border)),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      item.symbol,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: fg,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      item.exchange,
                                      style: TextStyle(
                                        color: item.exchange.contains('★')
                                            ? const Color(0xFFF59E0B)
                                            : muted,
                                        fontSize: 9.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: <Widget>[
                                  Text(
                                    item.ltp.toStringAsFixed(2),
                                    style: TextStyle(
                                      color: fg,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${item.chgPct >= 0 ? '+' : ''}${item.chgPct.toStringAsFixed(2)}%',
                                    style: TextStyle(
                                      color: item.chgPct >= 0
                                          ? const Color(0xFF0B9981)
                                          : const Color(0xFFF23645),
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        }(),
        _SidebarTab.scanners => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: border)),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Intraday Scanners (Shift+C)',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                        color: fg,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => setState(() => _showOptionChain = false),
                    child: Text('>>', style: TextStyle(color: muted)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                children: <Widget>[
                  for (final entry
                      in <
                        ({
                          String symbol,
                          String signal,
                          double price,
                          bool bull,
                        })
                      >[
                        (
                          symbol: 'NIFTY50 INDEX',
                          signal: 'EMA 20 Breakout + 2.4x Vol',
                          price: 25921.80,
                          bull: true,
                        ),
                        (
                          symbol: 'NIFTY 15 Dec 25850 Put',
                          signal: 'VWAP Breakdown Momentum',
                          price: 94.50,
                          bull: false,
                        ),
                        (
                          symbol: 'RELIANCE',
                          signal: 'Opening Range Breakout (ORB)',
                          price: 1312.40,
                          bull: true,
                        ),
                        (
                          symbol: 'BANKNIFTY',
                          signal: 'ADX > 28 Trend Continuation',
                          price: 53647.10,
                          bull: true,
                        ),
                      ])
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _loadOptionContract(
                        symbol: entry.symbol,
                        basePrice: entry.price,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: border)),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    entry.symbol,
                                    style: TextStyle(
                                      color: fg,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    entry.signal,
                                    style: TextStyle(
                                      color: entry.bull
                                          ? const Color(0xFF0B9981)
                                          : const Color(0xFFF23645),
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              entry.price.toStringAsFixed(2),
                              style: TextStyle(
                                color: fg,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        _SidebarTab.objectTree => ObjectTreePanel(
          chartController: _primaryCtrl,
          indicatorController: _primaryInd,
          drawController: _drawCtrl,
          compareController: _compareCtrl,
          backgroundColor: panelBg,
          surfaceColor: surfaceBg,
          borderColor: border,
          foregroundColor: fg,
          mutedColor: muted,
          accentColor: accent,
        ),
        _SidebarTab.dataWindow => DataWindowPanel(
          chartController: _primaryCtrl,
          crossHairController: _crossCtrl,
          indicatorController: _primaryInd,
          compareController: _compareCtrl,
          symbolLabel: _activeSymbol,
          backgroundColor: panelBg,
          surfaceColor: surfaceBg,
          borderColor: border,
          foregroundColor: fg,
          mutedColor: muted,
        ),
      },
    );
  }

  Widget _buildChartViewport(
    FintechChartTheme theme, {
    bool showInlineOhlc = true,
  }) {
    void onQuickOrder(double price, TradeSide side) {
      final order = ChartTradeOrder(
        id: 'ord_${DateTime.now().millisecondsSinceEpoch}',
        side: side,
        quantity: 50,
        price: price,
        label: side == TradeSide.buy ? 'BUY LMT' : 'SELL LMT',
      );
      _tradeCtrl.setOrders(<ChartTradeOrder>[..._tradeCtrl.orders, order]);
      _setStatus(
        'Tap & Trade placed ${order.label} @ ${price.toStringAsFixed(2)}',
      );
    }

    void onCreateAlert(double price) {
      final alert = ChartPriceAlert(
        id: 'alt_${DateTime.now().millisecondsSinceEpoch}',
        price: price,
        message: 'Alert @ ${price.toStringAsFixed(2)}',
      );
      _tradeCtrl.setAlerts(<ChartPriceAlert>[..._tradeCtrl.alerts, alert]);
      _setStatus('Super Alert created @ ${price.toStringAsFixed(2)}');
    }

    return switch (_layout) {
      _WorkspaceLayout.single => FintechMultiPaneChart(
        controller: _primaryCtrl,
        indicatorController: _primaryInd,
        crossHairController: _crossCtrl,
        drawController: _drawCtrl,
        drawingBuilderController: _builderCtrl,
        tradeOverlayController: _tradeCtrl,
        compareController: _compareCtrl,
        onQuickOrderRequested: onQuickOrder,
        onCreateAlertAtPrice: onCreateAlert,
        onOpenChartSettings: () => setState(() => _showCanvasSettings = true),
        onOpenIndicators: () => setState(() => _showIndicatorsPanel = true),
        enableTapAndTrade: _tapAndTradeEnabled,
        showInlineOhlc: showInlineOhlc,
        showDrawingStepBanner: showInlineOhlc,
        theme: theme,
        symbolLabel: _activeSymbol,
      ),
      _WorkspaceLayout.dual => FintechDualChart(
        primaryController: _primaryCtrl,
        secondaryController: _secondaryCtrl,
        primaryIndicatorController: _primaryInd,
        secondaryIndicatorController: _secondaryInd,
        primaryDrawController: _drawCtrl,
        primaryDrawingBuilder: _builderCtrl,
        primaryTradeController: _tradeCtrl,
        primarySymbolLabel: _activeSymbol,
        secondarySymbolLabel: 'OPTION LEG',
        theme: theme,
        syncMode: DualChartSyncMode.fullViewport,
      ),
      _WorkspaceLayout.grid4 => FintechMultiChartGrid(
        preset: ChartGridPreset.grid4,
        theme: theme,
        syncViewport: true,
        panes: <ChartGridPaneData>[
          ChartGridPaneData(
            id: 'p_nifty',
            controller: _primaryCtrl,
            symbolLabel: _activeSymbol,
            indicatorController: _primaryInd,
            drawController: _drawCtrl,
            drawingBuilderController: _builderCtrl,
            tradeOverlayController: _tradeCtrl,
            onQuickOrderRequested: onQuickOrder,
          ),
          ChartGridPaneData(
            id: 'p_opt',
            controller: _secondaryCtrl,
            symbolLabel: 'NIFTY 25850 PE',
            indicatorController: _secondaryInd,
          ),
          ChartGridPaneData(
            id: 'p_bnf',
            controller: _bankNiftyCtrl,
            symbolLabel: 'BANKNIFTY',
          ),
          ChartGridPaneData(
            id: 'p_sensex',
            controller: _sensexCtrl,
            symbolLabel: 'SENSEX',
          ),
        ],
      ),
    };
  }
}

class _TopBtn extends StatelessWidget {
  const _TopBtn({
    super.key,
    required this.label,
    required this.active,
    required this.surface,
    required this.border,
    required this.accent,
    required this.fg,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color surface;
  final Color border;
  final Color accent;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? accent.withValues(alpha: 0.2) : surface,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: active ? accent : border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? accent : fg,
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _OptionChainRowWidget extends StatefulWidget {
  const _OptionChainRowWidget({
    required this.row,
    required this.niftySpot,
    required this.maxOi,
    this.focusMode = 0,
    this.showOiBars = true,
    this.showOiChg = true,
    required this.border,
    required this.surface,
    required this.fg,
    required this.muted,
    required this.callBookmarked,
    required this.putBookmarked,
    required this.onOpenCall,
    required this.onOpenPut,
    required this.onToggleCallBookmark,
    required this.onTogglePutBookmark,
  });

  final _OptionStrikeRow row;
  final double niftySpot;
  final double maxOi;
  final int focusMode;
  final bool showOiBars;
  final bool showOiChg;
  final Color border;
  final Color surface;
  final Color fg;
  final Color muted;
  final bool callBookmarked;
  final bool putBookmarked;
  final VoidCallback onOpenCall;
  final VoidCallback onOpenPut;
  final VoidCallback onToggleCallBookmark;
  final VoidCallback onTogglePutBookmark;

  @override
  State<_OptionChainRowWidget> createState() => _OptionChainRowWidgetState();
}

class _OptionChainRowWidgetState extends State<_OptionChainRowWidget> {
  bool _hoverCall = false;
  bool _hoverPut = false;

  @override
  Widget build(BuildContext context) {
    const bull = Color(0xFF0B9981);
    const bear = Color(0xFFF23645);
    final callDepth = (widget.row.callOiVal / widget.maxOi).clamp(0.05, 1.0);
    final putDepth = (widget.row.putOiVal / widget.maxOi).clamp(0.05, 1.0);
    final moneyness = (widget.niftySpot - widget.row.strike) / 400.0;
    final callDelta = (0.52 + moneyness * 0.4).clamp(0.18, 0.88);
    final putDelta = callDelta - 1.0;

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: widget.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: <Widget>[
          // Call Side (with OI depth bar & hover [Graph] + [Bookmark])
          if (widget.focusMode != 1)
            Expanded(
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _hoverCall = true),
                onExit: (_) => setState(() => _hoverCall = false),
                child: GestureDetector(
                  onTap: widget.onOpenCall,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: <Widget>[
                      if (widget.showOiBars && !_hoverCall)
                        FractionallySizedBox(
                          widthFactor: callDepth,
                          child: Container(
                            height: 26,
                            decoration: BoxDecoration(
                              color: bull.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      Row(
                        children: <Widget>[
                          SizedBox(
                            width: 54,
                            child: _hoverCall
                                ? _HoverIcons(
                                    prefix: 'call_${widget.row.strike}',
                                    surface: widget.surface,
                                    border: widget.border,
                                    fg: widget.fg,
                                    bookmarked: widget.callBookmarked,
                                    onOpenGraph: widget.onOpenCall,
                                    onToggleBookmark:
                                        widget.onToggleCallBookmark,
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        widget.focusMode == -1
                                            ? '${widget.row.callOiK} Δ${callDelta.toStringAsFixed(2)}'
                                            : widget.row.callOiK,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: widget.fg,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                      if (widget.showOiChg)
                                        Text(
                                          '+${widget.row.callChgPct.toInt()}%',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: bull,
                                            fontSize: 9.5,
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                          Expanded(
                            child: Text(
                              widget.row.callLtp.toStringAsFixed(2),
                              textAlign: TextAlign.right,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: widget.fg,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Center Strike Badge with OI Support / Max Pain / OI Resistance pills
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: widget.surface,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '${widget.row.strike}',
                  style: TextStyle(
                    color: widget.fg,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (widget.row.strike == 25700 ||
                    widget.row.strike == 25900 ||
                    widget.row.strike == 26000)
                  Container(
                    margin: const EdgeInsets.only(top: 1),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: widget.row.strike == 25700
                          ? bull.withValues(alpha: 0.16)
                          : (widget.row.strike == 26000
                                ? bear.withValues(alpha: 0.16)
                                : widget.fg.withValues(alpha: 0.12)),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      widget.row.strike == 25700
                          ? 'OI support'
                          : (widget.row.strike == 25900
                                ? 'Max Pain'
                                : 'OI resistance'),
                      style: TextStyle(
                        color: widget.row.strike == 25700
                            ? bull
                            : (widget.row.strike == 26000 ? bear : widget.fg),
                        fontSize: 8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Put Side (with OI depth bar & hover [Graph] + [Bookmark])
          if (widget.focusMode != -1)
            Expanded(
              child: MouseRegion(
                key: ValueKey<String>('opt_put_${widget.row.strike}'),
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _hoverPut = true),
                onExit: (_) => setState(() => _hoverPut = false),
                child: GestureDetector(
                  onTap: widget.onOpenPut,
                  child: Stack(
                    alignment: Alignment.centerRight,
                    children: <Widget>[
                      if (widget.showOiBars && !_hoverPut)
                        FractionallySizedBox(
                          widthFactor: putDepth,
                          child: Container(
                            height: 26,
                            decoration: BoxDecoration(
                              color: bear.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              widget.row.putLtp.toStringAsFixed(2),
                              textAlign: TextAlign.left,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: widget.fg,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 54,
                            child: _hoverPut
                                ? _HoverIcons(
                                    prefix: 'put_${widget.row.strike}',
                                    surface: widget.surface,
                                    border: widget.border,
                                    fg: widget.fg,
                                    bookmarked: widget.putBookmarked,
                                    onOpenGraph: widget.onOpenPut,
                                    onToggleBookmark:
                                        widget.onTogglePutBookmark,
                                  )
                                : Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: <Widget>[
                                      Text(
                                        widget.focusMode == 1
                                            ? '${widget.row.putOiK} Δ${putDelta.toStringAsFixed(2)}'
                                            : widget.row.putOiK,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: widget.fg,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                      if (widget.showOiChg)
                                        Text(
                                          '${widget.row.putChgPct.toInt()}%',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: bear,
                                            fontSize: 9.5,
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HoverIcons extends StatelessWidget {
  const _HoverIcons({
    required this.prefix,
    required this.surface,
    required this.border,
    required this.fg,
    required this.bookmarked,
    required this.onOpenGraph,
    required this.onToggleBookmark,
  });

  final String prefix;
  final Color surface;
  final Color border;
  final Color fg;
  final bool bookmarked;
  final VoidCallback onOpenGraph;
  final VoidCallback onToggleBookmark;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        GestureDetector(
          key: ValueKey<String>('${prefix}_graph'),
          onTap: onOpenGraph,
          child: Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Text('📊', style: TextStyle(color: fg, fontSize: 11)),
          ),
        ),
        const SizedBox(width: 4),
        GestureDetector(
          key: ValueKey<String>('${prefix}_bookmark'),
          onTap: onToggleBookmark,
          child: Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bookmarked ? const Color(0xFF38BDF8) : surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Text(
              bookmarked ? '★' : '☆',
              style: TextStyle(color: fg, fontSize: 11),
            ),
          ),
        ),
      ],
    );
  }
}

class _RailTabBtn extends StatelessWidget {
  const _RailTabBtn({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.accent,
    required this.fg,
    required this.muted,
    required this.onTap,
  });

  final String icon;
  final String label;
  final bool active;
  final Color accent;
  final Color fg;
  final Color muted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 48,
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? accent.withValues(alpha: 0.16)
              : const Color(0x00000000),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: active ? accent : const Color(0x00000000)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              icon,
              style: TextStyle(color: active ? accent : fg, fontSize: 13),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: active ? accent : muted,
                fontSize: 8.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SymbolSearchModal extends StatefulWidget {
  const _SymbolSearchModal({
    required this.catalog,
    required this.query,
    required this.panelBg,
    required this.surfaceBg,
    required this.border,
    required this.fg,
    required this.muted,
    required this.accent,
    required this.onQueryChanged,
    required this.onSelectSymbol,
    required this.onClose,
  });

  final List<_SymbolItem> catalog;
  final String query;
  final Color panelBg;
  final Color surfaceBg;
  final Color border;
  final Color fg;
  final Color muted;
  final Color accent;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<_SymbolItem> onSelectSymbol;
  final VoidCallback onClose;

  @override
  State<_SymbolSearchModal> createState() => _SymbolSearchModalState();
}

class _SymbolSearchModalState extends State<_SymbolSearchModal> {
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.query,
  );
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.catalog
        : widget.catalog
              .where((s) => s.symbol.toLowerCase().contains(q))
              .toList(growable: false);

    final size = MediaQuery.sizeOf(context);
    return Container(
      key: const ValueKey<String>('symbol_search_modal'),
      width: math.min(420.0, math.max(260.0, size.width - 24.0)),
      constraints: BoxConstraints(
        maxHeight: math.min(380.0, math.max(240.0, size.height - 96.0)),
      ),
      decoration: BoxDecoration(
        color: widget.panelBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: widget.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: widget.surfaceBg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: widget.border),
                    ),
                    child: CallbackShortcuts(
                      bindings: <ShortcutActivator, VoidCallback>{
                        const SingleActivator(LogicalKeyboardKey.escape):
                            widget.onClose,
                      },
                      child: EditableText(
                        controller: _ctrl,
                        focusNode: _focus,
                        autofocus: true,
                        style: TextStyle(color: widget.fg, fontSize: 12.5),
                        cursorColor: widget.accent,
                        backgroundCursorColor: widget.surfaceBg,
                        onChanged: widget.onQueryChanged,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: widget.onClose,
                  child: Text(
                    'Esc ✕',
                    style: TextStyle(color: widget.muted, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              children: <Widget>[
                for (final item in filtered)
                  GestureDetector(
                    key: ValueKey<String>('sym_pick_${item.symbol}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.onSelectSymbol(item),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: widget.border)),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              item.symbol,
                              style: TextStyle(
                                color: widget.fg,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            item.exchange,
                            style: TextStyle(
                              color: widget.muted,
                              fontSize: 10.5,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            item.ltp.toStringAsFixed(2),
                            style: TextStyle(
                              color: item.chgPct >= 0
                                  ? const Color(0xFF0B9981)
                                  : const Color(0xFFF23645),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileSubTab extends StatelessWidget {
  const _MobileSubTab({
    super.key,
    required this.label,
    required this.active,
    required this.fg,
    required this.muted,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color fg;
  final Color muted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? fg : const Color(0x00000000),
              width: 2.2,
            ),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            color: active ? fg : muted,
            fontSize: 12.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _MobileActionTile extends StatelessWidget {
  const _MobileActionTile({
    super.key,
    required this.topText,
    required this.bottomText,
    required this.cardBg,
    required this.border,
    required this.fg,
    required this.muted,
    this.isItalicTop = false,
    required this.onTap,
  });

  final String topText;
  final String bottomText;
  final Color cardBg;
  final Color border;
  final Color fg;
  final Color muted;
  final bool isItalicTop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              topText,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                color: fg,
                fontSize: 12.5,
                fontStyle: isItalicTop ? FontStyle.italic : FontStyle.normal,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              bottomText,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                color: muted,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileModuleCard extends StatelessWidget {
  const _MobileModuleCard({
    super.key,
    required this.icon,
    required this.label,
    required this.iconBg,
    required this.cardBg,
    required this.border,
    required this.fg,
    required this.onTap,
  });

  final String icon;
  final String label;
  final Color iconBg;
  final Color cardBg;
  final Color border;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                icon,
                style: TextStyle(
                  color: iconBg == const Color(0xFFDB2777)
                      ? const Color(0xFFFFFFFF)
                      : fg,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                color: fg,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileStatTile extends StatelessWidget {
  const _MobileStatTile({
    required this.label,
    required this.value,
    required this.cardBg,
    required this.border,
    required this.fg,
    required this.muted,
  });

  final String label;
  final String value;
  final Color cardBg;
  final Color border;
  final Color fg;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(color: muted, fontSize: 10),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              color: fg,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileChoiceChip extends StatelessWidget {
  const _MobileChoiceChip({
    required this.label,
    required this.active,
    required this.surface,
    required this.border,
    required this.fg,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color surface;
  final Color border;
  final Color fg;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? accent.withValues(alpha: 0.16) : surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? accent : border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? accent : fg,
            fontSize: 12.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _MobileSwitchRow extends StatelessWidget {
  const _MobileSwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.surface,
    required this.border,
    required this.fg,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool value;
  final Color surface;
  final Color border;
  final Color fg;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Container(
              width: 40,
              height: 22,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? accent : surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: value ? accent : border),
              ),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: value
                      ? const Color(0xFF0F172A)
                      : fg.withValues(alpha: 0.6),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OhlcSpan extends StatelessWidget {
  const _OhlcSpan(this.label, this.value, this.fg, this.muted);

  final String label;
  final String value;
  final Color fg;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text('$label: ', style: TextStyle(color: muted, fontSize: 11)),
          Text(
            value,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
