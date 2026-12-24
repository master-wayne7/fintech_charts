# fintech_charts

[![CI](https://github.com/master-wayne7/fintech_charts/actions/workflows/ci.yml/badge.svg)](https://github.com/master-wayne7/fintech_charts/actions/workflows/ci.yml)
[![Live Demo](https://img.shields.io/badge/demo-GitHub%20Pages-00C087)](https://master-wayne7.github.io/fintech_charts/)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![Platforms](https://img.shields.io/badge/platform-android%20%7C%20ios%20%7C%20web%20%7C%20macos%20%7C%20linux%20%7C%20windows-lightgrey)

A pure-Flutter, `RenderObject`-driven financial charting, technical analysis, drawing, and trade-execution engine built for 60/120fps interactivity with **zero external runtime dependencies** and **zero `material.dart` coupling** (`package:flutter/widgets.dart` only).

Whether you are building a mobile trading app, a multi-monitor desktop terminal, or a crypto/equity WebSocket viewer, `fintech_charts` gives you full control over **data ingestion**, **theme tokens**, **overlay placements**, **interaction flags**, and **custom widgets**.

## Live Demo & Screenshots

Try the interactive Flutter Web studio live (500 Hz tick simulator, all 37 drawing tools, 88 indicators, Option Chain, Bar Replay, VPVR, and scripting): **[https://master-wayne7.github.io/fintech_charts/](https://master-wayne7.github.io/fintech_charts/)**

| Desktop Trading Terminal & Option Chain | Drawings (Fib + Trendline) & Multi-Pane RSI under 500 Hz Stream |
| :---: | :---: |
| ![Desktop Trading Terminal](https://raw.githubusercontent.com/master-wayne7/fintech_charts/refs/heads/main/assets/screenshots/desktop_terminal.png) | ![Drawings & Multi-Pane Indicators](https://raw.githubusercontent.com/master-wayne7/fintech_charts/refs/heads/main/assets/screenshots/drawing_tools_and_indicators.png) |

<p align="center">
  <strong>Dedicated Mobile Portrait Layout</strong><br>
  <img src="https://raw.githubusercontent.com/master-wayne7/fintech_charts/refs/heads/main/assets/screenshots/mobile_terminal.png" alt="Mobile Portrait Terminal" width="320" />
</p>

---

## Table of Contents

- [Live Demo & Screenshots](#live-demo--screenshots)

- [Why `fintech_charts`?](#why-fintech_charts)
- [Installation](#installation)
- [1. Quick Start](#1-quick-start)
- [2. Data Ingestion & WebSocket Streaming (JSON, Binary & Background Isolates)](#2-data-ingestion--websocket-streaming-json-binary--background-isolates)
- [3. Exchange Schedules (`MarketHours`) & Timeframes](#3-exchange-schedules-markethours--timeframes)
- [4. Chart Types, Price Scales & Configuration (`CandleChartConfig`)](#4-chart-types-price-scales--configuration-candlechartconfig)
- [5. Visual Theming (`FintechChartTheme`)](#5-visual-theming-fintechcharttheme)
- [6. Widget Placements, Custom Slots & Interaction Flags](#6-widget-placements-custom-slots--interaction-flags)
- [7. Technical Indicators & Multi-Pane Sub-Charts](#7-technical-indicators--multi-pane-sub-charts)
- [8. Drawing Engine (37 Tools) & Keyboard Shortcuts](#8-drawing-engine-37-tools--keyboard-shortcuts)
- [9. Trading Overlays, Tap & Trade & Auto-Trailing SL](#9-trading-overlays-tap--trade--auto-trailing-sl)
- [10. Multi-Chart Layouts, Bar Replay, Compare, Object Tree & Data Window](#10-multi-chart-layouts-bar-replay-compare-object-tree--data-window)
- [11. Custom Scripting DSL & Backtesting](#11-custom-scripting-dsl--backtesting)
- [12. PNG Snapshot Export](#12-png-snapshot-export)
- [13. Built-In Desktop & Mobile Gestures](#13-built-in-desktop--mobile-gestures)
- [Documentation & License](#documentation--license)

---

## Why `fintech_charts`?

- **Zero widget-tree rebuilds & volatile-resilient `ui.Picture` GPU caching**: `RenderCandleChart`, `DrawingsRenderObject`, `TradeOverlaysRenderObject`, `MainIndicatorsRenderObject`, and `CrossHairRenderObject` repaint directly inside isolated `RepaintBoundary` layers via controller listeners. Historical candles, volume bars, and persisted drawings record into separate `ui.Picture` caches (`enablePictureCache`) that replay across intra-candle ticks—and even across volatile linear Y-range swings (`0.65x`–`1.55x`) and volume spikes (`0.25x`–`4.0x`)—via GPU `translate`/`scale` transforms without re-recording.
- **Batched GPU draw calls & sub-pixel decimation**: `ChartSeriesPainter` batches wicks and bodies into 2–4 `Path`s (avoiding per-bar draw calls), `IndicatorSeriesRenderer` batches crossing Ichimoku clouds and histograms into 2 `Path`s, and zoomed-out series (`barSpacing * devicePixelRatio < 1.5`) automatically bucket into screen-width-bounded min/max OHLC/indicator columns.
- **High-frequency fault-tolerant ingestion & frame-synced coalescing**: Built-in `Candle.isValid` / `Candle.sanitized()` guards, $O(1)$ ring-buffered storage (`BufferList<Candle>`), binary-search out-of-order insertion, zero-allocation `Float64List` batch ingestion (`ingestPackedTicks`), idle overlay short-circuiting, and `FrameSafeNotifier.notifyListenersCoalesced()` flushing bursts via `scheduleFrameCallback` at most once per vsync frame.
- **Adaptive axis density & pure `widgets.dart` UI**: `AxisTickCalculator` scales Y-axis tick spacing dynamically to chart height (~44 px clearance with smart tier step-downs) and snaps bodies, wicks, and hairlines cleanly to `devicePixelRatio` (`CandlePixelGrid`)—all with zero Material or third-party dependencies.

---

## Installation

Add `fintech_charts` to your `pubspec.yaml`:

```yaml
dependencies:
  fintech_charts: ^1.0.0
```

Import the package:

```dart
import 'package:fintech_charts/fintech_charts.dart';
```

**Requirements:** Dart SDK `^3.14.0`, Flutter `>=3.24.0`. Runs across Android, iOS, Web, Windows, macOS, and Linux.

---

## 1. Quick Start

```dart
import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

class BasicChartPage extends StatefulWidget {
  const BasicChartPage({super.key, required this.initialCandles});
  final List<Candle> initialCandles;

  @override
  State<BasicChartPage> createState() => _BasicChartPageState();
}

class _BasicChartPageState extends State<BasicChartPage> {
  late final CandleChartController _controller;

  @override
  void initState() {
    super.initState();
    _controller = CandleChartController(
      initialCandles: widget.initialCandles,
      timeframe: Timeframe.m5,
      marketHours: MarketHours.continuous24x7,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FintechCandleChart(
      controller: _controller,
      theme: FintechChartTheme.charcoalDark(),
      symbolLabel: 'BTCUSDT',
      showInlineOhlc: true,
    );
  }
}
```

---

## 2. Data Ingestion & WebSocket Streaming (JSON, Binary & Background Isolates)

`fintech_charts` is **100% transport- and protocol-agnostic**—it never forces JSON parsing or embeds a WebSocket library. You own the socket (single multiplexed binary WebSocket, Protobuf, MessagePack, raw byte packets, REST, or JSON) and feed plain numeric structs, typed streams, or zero-allocation `Float64List` buffers into `CandleChartController`.

### Loading & Paginating Historical Candles

```dart
final controller = CandleChartController(
  initialCandles: initialBars,
  timeframe: Timeframe.m5,
  config: const CandleChartConfig(
    historyLoadThresholdBars: 20, // trigger when <= 20 bars from oldest candle
  ),
  onLoadMoreHistory: () async {
    final olderBars = await myApi.fetchBefore(
      beforeMs: controller.candles.first.timestampMs,
    );
    controller.prependHistoricalCandles(olderBars);
  },
);

// Replace series completely (e.g. on symbol or timeframe switch):
controller.setCandles(newBars, resetViewport: true);
```

### Pattern A: Binary WebSockets + Background `Isolate` (Recommended at Scale: 500–10,000+ ticks/sec)

For terminal-grade performance (like Zerodha/Groww/Dhan), keep a **single multiplexed binary WebSocket** and `ByteData.sublistView` unpacking inside a background `Isolate` (or Web Worker on Web). Transfer batches via `TransferableTypedData` as a packed `Float64List` (`[timestampMs, price, volume, ...]`) directly into `ingestPackedTicks` / `bindPackedTickStream`:

- **Zero JSON / `String` / `Map` allocations** on the UI isolate.
- **Zero per-tick `Candle` / `MarketTick` wrapper objects** when ingesting `Float64List` batches (`stride: 3`, or `stride: 2` for quote-only `[timestampMs, price]`).
- **Frame-synced coalescing**: `FrameSafeNotifier.notifyListenersCoalesced()` merges entire bursts into at most **1 repaint per vsync frame**.
- **Cumulative exchange volume support**: Pass `volumeMode: TickVolumeMode.cumulativeSession` if your binary packet reports cumulative day volume instead of per-trade delta volume—deltas and session rollovers are computed automatically.

```dart
// UI Isolate receiving TransferableTypedData from your network Isolate:
controller.bindPackedTickStream(
  isolateReceivePort
      .where((msg) => msg is TransferableTypedData)
      .cast<TransferableTypedData>()
      .map((ttd) => ttd.materialize().asFloat64List()),
  stride: 3, // [timestampMs, ltp, volume] per tick
  volumeMode: TickVolumeMode.cumulativeSession, // or incremental (default)
);

// Or push one-off packed ticks / candles directly:
controller.ingestPackedTicks(float64TickBuffer, stride: 3);
controller.ingestPackedCandles(float64OhlcvBuffer, stride: 6);
```

If you decode single `Uint8List` binary packets on a `Stream<Uint8List>`, map them inline with `ByteData.sublistView`:

```dart
controller.bindTickStream<Uint8List>(
  binarySocketStream,
  volumeMode: TickVolumeMode.cumulativeSession,
  mapper: (Uint8List packet) {
    final bd = ByteData.sublistView(packet);
    return MarketTick(
      timestampMs: bd.getInt64(0),
      price: bd.getInt32(8) / 100.0,
      volume: bd.getInt32(12).toDouble(),
    );
  },
);
```

### Pattern B: JSON WebSockets & Direct `Stream` Binding (Small/Conflated Feeds)

If your backend sends pre-conflated JSON ticks (`100–250 ms` snapshots) or lower-frequency bars, you can wire them directly—or run `jsonDecode` in an isolate and forward `MarketTick`/`Candle` structs:

```dart
// 1. Direct primitive tick call (mutates active bar in O(1), coalesced per frame)
controller.ingestTradeTick(
  price: 25942.50,
  volume: 12.0,
  timestampMs: DateTime.now().millisecondsSinceEpoch,
);

// 2. JSON tick stream with custom field names (accepts num or numeric String values)
controller.bindTickStream<Map<String, dynamic>>(
  webSocketJsonStream,
  mapper: (json) => MarketTick.fromJson(
    json,
    timestampKey: 't',
    priceKey: 'p',
    volumeKey: 'v',
  ),
  onError: (err, stack) => debugPrint('Feed error: $err'),
);

// 3. Or kline/candle WebSocket stream with custom field names
controller.bindStream<Map<String, dynamic>>(
  klineSocketStream,
  mapper: (json) => Candle.fromJson(
    json,
    timestampKey: 'startTime',
    openKey: 'o',
    highKey: 'h',
    lowKey: 'l',
    closeKey: 'c',
    volumeKey: 'vol',
  ),
);

// 4. Or a typed Stream<Candle> / pre-aggregated batches
controller.bindCandleStream(typedCandleStream);
controller.appendLiveCandlesBatch(candleBatch);
```

All `bind*` subscriptions are tracked by `CandleChartController` and automatically cancelled when `controller.dispose()` runs. Invalid inputs (`NaN`, `Infinity`, non-positive tick prices, swapped highs/lows) are filtered/sanitized automatically.

---

## 3. Exchange Schedules (`MarketHours`) & Timeframes

### Session-Aware Time Projection

`MarketHours` ensures `ChartCoordinateMapper` skips closed nights/weekends when projecting future/past whitespace or drawing trendlines across sessions:

```dart
MarketHours.indiaEquities   // NSE/BSE: 09:15–15:30 IST (UTC+05:30), Mon–Fri
MarketHours.usEquities      // NYSE/NASDAQ: 09:30–16:00 EST (UTC-05:00), Mon–Fri
MarketHours.continuous24x7  // 24/7 UTC (Crypto, Forex)

// Or define any exchange schedule:
const customExchange = MarketHours(
  openMinutesFromMidnight: 9 * 60,
  closeMinutesFromMidnight: 17 * 60 + 30,
  utcOffsetMinutes: 60, // UTC+01:00
  tradingWeekdays: {DateTime.monday, DateTime.tuesday, DateTime.wednesday, DateTime.thursday, DateTime.friday},
);

// Switch schedules dynamically on an existing controller:
controller.updateMarketHours(MarketHours.usEquities);
```

### Timeframes & Custom Interval Resampling

Built-in presets (`Timeframe.m1`, `m3`, `m5`, `m15`, `m30`, `h1`, `h4`, `d1`, `w1`) or parse any notation (`Timeframe.tryParse('7m')`, `'45m'`, `'15s'`, `'2h'`):

```dart
final bars7m = CandleResampler.resample(
  sourceCandles: base1mCandles,
  targetTimeframe: Timeframe.tryParse('7m')!,
  marketHours: MarketHours.indiaEquities,
);
```

> **Tip — Date Range Presets (`1D`, `5D`, `1M`, `1Y`, `All`)**: For multi-month or all-history range buttons, pair `CandleResampler.resample` / `onLoadMoreHistory` with a coarser interval (for example `1D → 1m/5m`, `5D → 5m/15m`, `1M → 30m/1H`, `1Y → 1D`, `5Y/All → 1W/1M`) instead of keeping tens of thousands of `5m` bars visible at once—matching TradingView's convention and keeping bar counts in the ~60–250 range for peak frame pacing.

---

## 4. Chart Types, Price Scales & Configuration (`CandleChartConfig`)

### Chart Styles (`CandleChartType`)

Switch live via `controller.setChartType(CandleChartType.heikinAshi)` or `ChartStyleMenuButton`:
`candle`, `hollowCandle`, `heikinAshi`, `renko` (auto ATR or custom `renkoBrickSize`), `ohlcBars`, `line`, `stepLine`, `area`, `baseline`, `columns`.

### Y-Axis Price Scale Modes (`PriceScaleMode`)

Switch via `controller.setPriceScaleMode(...)`, `controller.setLogScale(true)`, `controller.setInvertedScale(true)`, and `controller.setBaselinePrice(...)`:
- `PriceScaleMode.linear`
- `PriceScaleMode.logarithmic`
- `PriceScaleMode.percentage` (`%` relative to visible anchor or `baselinePrice`)
- `PriceScaleMode.indexedTo100` (rebased to `100.0`)

### `CandleChartConfig` Reference

```dart
final config = CandleChartConfig(
  // Layout & Viewport
  yAxisWidth: 68.0,
  xAxisHeight: 26.0,
  defaultBarSpacing: 10.0,
  minBarSpacing: 2.0,
  maxBarSpacing: 48.0,
  defaultRightWhitespaceBars: 4.0,
  verticalPaddingFraction: 0.08,

  // Number Formatting (supports custom currencies, suffixes, tick steps)
  decimalPlaces: 2,
  priceFormatter: (double price) => '\$${price.toStringAsFixed(2)}',

  // Visual Layers
  showGrid: true,
  showHorizontalGrid: true,
  showVerticalGrid: true,
  showAxisBorders: true,
  showLtpLine: true,
  useDirectionalLtpColor: true,
  showBarCountdown: true,
  showHighLowLabels: true,
  showSessionBreaks: true,

  // In-Plot Volume & Visible Range Volume Profile (VPVR)
  showVolumeOverlay: true,
  volumeOverlayHeightFraction: 0.22,
  showVolumeProfile: false,
  volumeProfileBins: 24,
  volumeProfileWidthFraction: 0.24,
  showVolumeProfileValueArea: true,

  // Centered Canvas Watermark
  showWatermark: true,
  watermarkText: 'NIFTY50',
  watermarkSecondaryText: '5m • NSE',

  // Pan, Zoom, Caching & Auto-Follow
  panMode: ChartPanMode.free, // free | horizontalOnly | locked
  enableMomentumScroll: true,
  autoFitLiveRange: true,     // follows live ticks & expands manual Y bounds when not interacting
  enablePictureCache: true,   // caches historical bars/volume/drawings in GPU ui.Pictures (reused via Y/vol transforms)
  historyLoadThresholdBars: 15,

  // Scale Settings
  priceScaleMode: PriceScaleMode.linear,
  invertedScale: false,
  baselinePrice: null,
);
```

Update live anytime via `controller.updateConfig(controller.config.copyWith(...))`.

---

## 5. Visual Theming (`FintechChartTheme`)

Use one of the 3 built-in presets or customize every color, stroke width, dash pattern, text style, and popup surface via `FintechChartTheme.copyWith`:

```dart
// Built-in presets:
// - FintechChartTheme.dark()
// - FintechChartTheme.charcoalDark()
// - FintechChartTheme.light()

final customTheme = FintechChartTheme.charcoalDark().copyWith(
  backgroundColor: const Color(0xFF0E1117),
  gridColor: const Color(0xFF1B222C),
  axisBorderColor: const Color(0xFF2B3442),
  bullishColor: const Color(0xFF00C087),
  bearishColor: const Color(0xFFFF4D5A),
  bullishWickColor: const Color(0xFF34D399),
  bearishWickColor: const Color(0xFFF87171),
  ltpLineColor: const Color(0xFF38BDF8),
  crosshairLineColor: const Color(0xFF64748B),
  crosshairPillColor: const Color(0xFFFFFFFF),
  surfaceBackgroundColor: const Color(0xF0181F2A), // Popups, nav pill & cards
  surfaceTextColor: const Color(0xFFF8FAFC),
  wickStrokeWidth: 1.25,
  gridStrokeWidth: 0.75,
);
```

---

## 6. Widget Placements, Custom Slots & Interaction Flags

Both `FintechCandleChart` and `FintechMultiPaneChart` expose granular placement properties, custom widget builders, and behavior flags so you never have to fork the package to adapt the UI to your app:

```dart
FintechMultiPaneChart(
  controller: chartController,
  indicatorController: indicatorController,
  crossHairController: crossHairController,
  drawController: drawController,
  drawingBuilderController: builderController,
  tradeOverlayController: tradeController,
  compareController: compareController,
  theme: customTheme,
  symbolLabel: 'AAPL',

  // --- Custom Widget Placements ---
  inlineOhlcAlignment: Alignment.topLeft,
  inlineOhlcPadding: const EdgeInsets.fromLTRB(12, 8, 8, 0),
  legendAlignment: Alignment.topLeft,
  legendPadding: const EdgeInsets.fromLTRB(12, 28, 12, 8),
  navPillAlignment: Alignment.bottomCenter,
  navPillPadding: const EdgeInsets.only(bottom: 10),
  drawingStepBannerAlignment: Alignment.topCenter,
  drawingStepBannerPadding: const EdgeInsets.only(top: 10),
  executionCardAlignment: Alignment.bottomRight,
  executionCardPadding: const EdgeInsets.only(right: 12, bottom: 12),

  // --- Custom Slots & Builders ---
  emptyStateBuilder: (context) => const Text('Connecting to market feed...'),
  overlayBuilder: (context, info) => Align(
    alignment: Alignment.topRight,
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Text('Bars: ${info.controller.candleCount}'),
    ),
  ),
  extraContextMenuItems: (context, details) => [
    ChartContextMenuItem(
      icon: '★',
      label: 'Add to Watchlist',
      onTap: () => debugPrint('Bookmarked!'),
    ),
  ],

  // --- Feature & Gesture Toggles ---
  showInlineOhlc: true,
  showIndicatorLegend: true,
  showCrosshair: true,
  showCrosshairQuickOrderButton: true,
  showFloatingNavPill: true,
  showContextMenu: true,
  showDrawingStepBanner: true,
  showExecutionDetailsCard: true,
  enableGestures: true,
  enableWheelZoom: true,
  enablePinchZoom: true,
  enableAxisDragZoom: true,
  enableDoubleTapReset: true,
  enableTapAndTrade: false,
  twoFingerHoldDuration: const Duration(milliseconds: 250),

  // --- Callbacks ---
  onQuickOrderRequested: (price, suggestedSide) { /* place order */ },
  onCreateAlertAtPrice: (price) { /* open alert sheet */ },
  onOpenIndicators: () { /* show IndicatorSelectorPanel */ },
  onOpenChartSettings: () { /* show CanvasSettingsPanel */ },
)
```

---

## 7. Technical Indicators & Multi-Pane Sub-Charts

`IndicatorController` caches indicator outputs across pan/zoom ticks and uses incremental tail updates (`IndicatorCalculator.updateLastTick`) so live ticks and single-bar appends across all 88 built-in indicators update in $O(1)$ / $O(P)$ time instead of recomputing full arrays.

- **41 Overlay Indicators (`IndicatorPlacement.overlay`)**: `sma`, `ema`, `wma`, `dema`, `tema`, `hma`, `vwma`, `vwap`, `bollingerBands`, `keltnerChannel`, `donchianChannel`, `supertrend`, `parabolicSar`, `ichimoku`, `pivotPoints`, `autoFib`, `alma`, `dwma`, `smma`, `lsma`, `zlema`, `kama`, `mcGinley`, `maCross`, `maRibbon`, `guppy`, `alligator`, `envelope`, `vwapBands`, `chandelierExit`, `chandeKrollStop`, `volatilityStop`, `centralPivotRange`, `camarillaPivots`, `fibonacciPivots`, `previousDay`, `previousWeek`, `openingRange`, `week52`, `fractals`, `zigZag`
- **47 Resizable Sub-Chart Indicators (`IndicatorPlacement.subchart`)**: `volume`, `rsi`, `macd`, `stochastic`, `adx`, `atr`, `cci`, `mfi`, `obv`, `cvd`, `williamsR`, `stochasticRsi`, `aroon`, `chaikinMoneyFlow`, `trix`, `awesomeOscillator`, `rateOfChange`, `standardDeviation`, `choppiness`, `accumulationDistribution`, `advanceDecline`, `balanceOfPower`, `chaikinOscillator`, `chandeMomentum`, `connorsRsi`, `coppockCurve`, `detrendedPrice`, `elderForce`, `fisherTransform`, `historicalVolatility`, `massIndex`, `momentum`, `netVolume`, `negativeVolume`, `volumeOscillator`, `priceVolumeTrend`, `rankCorrelation`, `relativeVigor`, `relativeVolatility`, `smiErgodic`, `squeezeMomentum`, `trendStrength`, `trueStrength`, `ultimateOscillator`, `vortex`, `waveTrend`, `zScore`

```dart
final indicatorController = IndicatorController(chartController: controller)
  ..addIndicator(IndicatorType.ema)
  ..addIndicator(IndicatorType.bollingerBands)
  ..addIndicator(IndicatorType.rsi); // renders as a resizable sub-pane in FintechMultiPaneChart
```

Ready-to-embed pure-`widgets.dart` panels:
- `IndicatorSelectorPanel(indicatorController: ...)` — searchable categorized picker
- `ActiveIndicatorsPanel(indicatorController: ...)` — visibility, period edits, removal
- `IndicatorLegendOverlay` — built into `FintechCandleChart` (`showIndicatorLegend: true`) with hover `Hide`/`Bring Forward`/`Remove` controls. Two or more names fold into a count.

In a short pane the sub-charts shrink so that the main chart keeps at least 45% of the height.

---

## 8. Drawing Engine (37 Tools) & Keyboard Shortcuts

Attach `ChartDrawController` + `ChartDrawingBuilderController` and optionally render `ChartDrawingToolbar`, `DrawingSettingsPanel`, and `ChartDrawingShortcuts`:

- **Cursors**: `pointerCursor`, `crosshair`
- **Lines & Channels**: `trendline`, `horizontalLine`, `horizontalRay`, `ray`, `extendedLine`, `verticalLine`, `arrow`, `parallelChannel`
- **Fibonacci & Gann**: `fibonacciRetracement`, `fibonacciExtension`, `gannBox`, `gannFan`, `gannSquare`, `gannSquareFixed`
- **Elliot Waves**: `elliotImpulse`, `elliotCorrection`, `elliotTriangle`, `elliotDoubleCombo`, `elliotTripleCombo`
- **Shapes & Freehand**: `rectangle`, `circle`, `triangle`, `brush`, `path`
- **Annotations**: `text`, `anchorText`, `arrowMarkUp`, `arrowMarkDown`
- **Forecasting & Measurement**: `measure`, `priceRange`, `dateRange`, `datePriceRange`, `longPosition`, `shortPosition`, `anchoredVwap`

```dart
final drawController = ChartDrawController(
  storeService: InMemoryDrawingsStoreService(), // or implement DrawingsStoreService for Hive/SQLite
  maxHistory: 100,
);
final builderController = ChartDrawingBuilderController(
  drawController: drawController,
  magnetMode: ChartMagnetMode.weak, // off | weak | strong | liquidity
);
```

Wrap your workspace in `ChartDrawingShortcuts` to enable keyboard hotkeys (automatically disabled while typing inside any `EditableText`):

| Shortcut | Action |
|---|---|
| `Alt+T` / `Alt+H` / `Alt+V` / `Alt+F` / `Alt+Shift+R` | Select Trendline / drop H-Line at crosshair / Vertical / Fib / Rectangle |
| `Ctrl/Cmd+Z` / `Ctrl/Cmd+Y` | Transaction-safe Undo / Redo |
| `Ctrl/Cmd+C` / `Ctrl/Cmd+V` | Duplicate selected drawing |
| `Delete` / `Backspace` / `Escape` | Delete selected unlocked drawing / Cancel tool or deselect |
| `ArrowLeft` / `Right` / `Up` / `Down` | Nudge selected drawing or pan chart |
| `Shift+ArrowLeft` / `Shift+ArrowRight` | Step the crosshair one candle and read it aloud (`Escape` dismisses; needs `crossHairController`) |
| `Ctrl+ArrowUp` / `Ctrl+ArrowDown` | Zoom X-axis in / out |
| `Alt+R` / `/` | Reset view / Trigger `onOpenIndicators` |

Save/restore drawings anytime via `drawController.exportJson()` and `drawController.importJson(json)`. Persisted non-hidden drawings automatically render from a cached GPU `ui.Picture` inside `DrawingsRenderObject` so live price ticks and interactive tool previews stay smooth with dozens of active annotations.

### Screen readers

`FintechCandleChart` exposes the candle series as one adjustable node. Its label summarizes symbol (`symbolLabel`), timeframe, last price, and change; its value is the inspected candle's date and OHLCV. Increase/decrease step one candle, and *Return to latest candle* resumes the live view. Orders, positions, and price alerts are separate nodes, and each order has a *Cancel* button. Tick-driven updates are limited to one per second. Spoken text is currently English only, and `enableGestures: false` disables stepping and cancelling.

---

## 9. Trading Overlays, Tap & Trade & Auto-Trailing SL

```dart
final tradeController = TradeOverlayController(
  tickSize: 0.05, // Optional price increment quantization for dragged orders/SL/TP/alerts
  orders: [
    const ChartTradeOrder(id: 'o1', side: TradeSide.buy, quantity: 50, price: 25850.0, label: 'LIMIT'),
  ],
  positions: [
    const ChartTradePosition(
      id: 'p1',
      side: TradeSide.buy,
      quantity: 100,
      averagePrice: 25890.0,
      stopLossPrice: 25840.0,
      takeProfitPrice: 25980.0,
      trailingStopDistance: 25.0, // ratchets SL automatically as live price advances
      trailingStopStep: 5.0,
    ),
  ],
  alerts: [
    const ChartPriceAlert(id: 'a1', price: 25960.0, message: 'Breakout Alert'),
  ],
  onDragStart: (kind, id, price) { /* haptic feedback / pause auto-sync */ },
  onDragUpdate: (kind, id, snappedPrice) { /* live preview ticket */ },
  onDragEnd: (kind, id, snappedPrice) { /* commit broker modify API request */ },
  onOrderPriceChanged: (id, newPrice) { /* modify broker order */ },
  onOrderCancelled: (id) { /* cancel broker order */ },
  onPositionSlChanged: (id, newSl) { /* update SL */ },
  onPositionTpChanged: (id, newTp) { /* update TP */ },
  onAlertPriceChanged: (id, newPrice) { /* update alert */ },
  onQuickOrderRequested: (price, suggestedSide) { /* open ticket or place instant order */ },
);
```

- **Group Execution Chevrons**: Pass `executions: List<ChartTradeExecution>` to group same-bar fills automatically (`TradeExecutionGrouping.groupByBar`) and inspect fills via `TradeExecutionDetailsCard`.
- **Tap & Trade**: Enable `enableTapAndTrade: true` to fire `onQuickOrderRequested` directly when tapping empty plot space, or use the floating `+` badge beside the crosshair Y pill.

---

## 10. Multi-Chart Layouts, Bar Replay, Compare, Object Tree & Data Window

- **Dual Chart (`FintechDualChart`)**: Side-by-side or stacked (`DualChartOrientation.sideBySide` / `stacked`) with `DualChartSyncMode.crosshairOnly` or `fullViewport`.
- **1–8 Pane Synchronized Grid (`FintechMultiChartGrid`)**: Presets `ChartGridPreset.single1`, `cols2`, `rows2`, `grid3`, `grid4`, `grid6`, `grid8` with maximize/restore (`⤢`), shared `CrosshairSyncController`, and optional `syncViewport: true` to link pan and zoom by date.
- **Bar Replay (`BarReplayController` + `BarReplayControls`)**: Interactive historical stepping (`startReplay()`, `stepForward()`, `stepBackward()`, `play()`/`pause()`, `setSpeedMultiplier(...)`, `exitReplay()`).
- **Compare Symbols (`CompareSymbolController`)**: Overlay multiple instruments (`addOrUpdateSeries(CompareSymbolSeries(...))`) normalized to `%` return against the first visible bar.
- **Object Tree (`ObjectTreePanel`)**: Inspect and toggle visibility, lock state, z-order, and deletion across indicators, drawings, compare overlays, volume, and VPVR.
- **Data Window (`DataWindowPanel`)**: Crosshair-synced OHLCV, change %, indicator series, and compare values.
- **Ready-Made Tool Trays**: `ChartTopTray`, `ChartBottomTray`, `CanvasSettingsPanel`.

---

## 11. Custom Scripting DSL & Backtesting

Run Pine-inspired scripts live on your chart via `ScriptController` and `ScriptEditorPanel` / `BacktestReportCard`:

```dart
final scriptController = ScriptController(
  chartController: controller,
  indicatorController: indicatorController,
  tradeOverlayController: tradeController,
  initialSource: '''
strategy('EMA Cross', overlay=true, initial_capital=100000, qty=10)
fast = ta.ema(close, 9)
slow = ta.ema(close, 21)
plot(fast, title='Fast 9', color=color.blue)
plot(slow, title='Slow 21', color=color.orange)
barcolor(fast > slow ? color.green : color.red)
if crossover(fast, slow) {
  strategy.entry('Long', 'long')
}
''',
);
```

Supports `ta.*` / `input.*` / `math.*` aliases, `plot`, `hline`, `fill`, `barcolor`, `strategy.entry`, `strategy.close`, `strategy.exit` (intrabar SL/TP), and outputs `BacktestReport` equity curve, win rate, profit factor, max drawdown, and `ChartTradeExecution` markers.

`if` / `else` bodies can use braces or indentation:

```
if crossover(fast, slow)
    strategy.entry('Long', 'long')
    strategy.exit('Stop', stop=close - 5)
else if crossunder(fast, slow)
    strategy.close('Long')
```

Every line of an indented body needs the same indentation (a tab counts as four columns); uneven indentation is reported as a compile error.

Variables declared with `var` are set once and keep their value from bar to bar; change them with `:=`. Type names (`int`, `float`, `bool`, `color`, `string`) are accepted but not checked:

```
var int streak = 0
streak := close > open ? streak + 1 : 0
plot(streak)
```

Changes made by earlier ticks of the current bar are undone before the script runs again, so a counter advances once per bar.

The chart's own indicators are available too, with the same values. Functions that return several values are assigned to names in brackets, and `_` skips one:

```
[macd, signal, hist] = ta.macd(close, 12, 26, 9)
[line, direction] = ta.supertrend(3, 10)
[_, upper, lower] = ta.bb(close, 20, 2)
plot(direction < 0 ? line : na, color=color.green)
```

| Function | Returns |
|---|---|
| `ta.sma`, `ta.ema`, `ta.wma`, `ta.rma`, `ta.dema`, `ta.tema`, `ta.hma`, `ta.vwma` `(source, length)` | value |
| `ta.rsi`, `ta.cci`, `ta.mfi` `(source, length)` | value (the chart uses `hlc3` for CCI and MFI) |
| `ta.stoch(source, high, low, length)` | %K; smooth it with `ta.sma` for %D |
| `ta.macd(source, fastlen, slowlen, siglen)` | `[macd, signal, histogram]` |
| `ta.bb(source, length, mult=2)`, `ta.kc(source, length, mult=1.5)`, `ta.donchian(length=20)` | `[middle, upper, lower]` |
| `ta.stochrsi(source, rsiLength=14, stochLength=14, smoothK=3, smoothD=3)` | `[k, d]` |
| `ta.trix(source, length)` | value in hundredths of a percent; smooth it with `ta.ema` for the signal line |
| `ta.roc(source, length=9)`, `ta.stdev(source, length)` | value |
| `ta.wpr(length=14)`, `ta.cmf(length=20)`, `ta.chop(length=14)`, `ta.ao(fastlen=5, slowlen=34)` | value |
| `ta.aroon(length=14)` | `[up, down]` |
| `ta.supertrend(factor=3, atrPeriod=10)` | `[line, direction]`, where the direction is `-1` in an uptrend and `1` in a downtrend |
| `ta.sar(start=0.02, inc=0.02, max=0.2)` | value |
| `ta.dmi(diLength=14, adxSmoothing=14)`, `ta.adx(length=14)` | `[plusDi, minusDi, adx]`, value |
| `ta.ichimoku(conversion=9, base=26, spanB=52)` | `[tenkan, kijun, spanA, spanB]`, not shifted |
| `ta.vwap`, `ta.vwap(source)` | value, restarting each UTC day |
| `ta.obv`, `ta.cvd`, `ta.tr`, `ta.atr(length)` | value |
| `ta.pivots()` | `[pivot, r1, s1, r2, s2]` from the previous UTC day |
| `ta.autofib(lookback=50)` | levels `[0, 0.382, 0.5, 0.618, 1]` |

Functions with a `source` only see the bars on which they run, so call them outside `if` blocks. The others always cover every bar, apart from `ta.atr` and `ta.kc`.

On live data only the latest and new bars are executed. The whole history runs again when older bars change, or on every update if the script reads future bars (for example `close[-1]`).

---

## 12. PNG Snapshot Export

Capture a mounted chart widget or render an offscreen scene directly to PNG bytes:

```dart
// 1. Capture live mounted RepaintBoundary:
final pngBytes = await ChartSnapshotExporter.captureBoundaryPng(
  chartBoundaryKey,
  pixelRatio: 2.0,
);

// 2. Or render completely offscreen without mounting widgets:
final offscreenPng = await ChartSnapshotExporter.renderOffscreenPng(
  candles: myCandles,
  timeframe: Timeframe.m5,
  theme: FintechChartTheme.charcoalDark(),
  indicators: myIndicators,
  drawings: drawController.drawings,
  size: const Size(1280, 720),
);
```

---

## 13. Built-In Desktop & Mobile Gestures

- **Mouse / Trackpad**: Hover crosshair tracking, dynamic region cursors (`precise`, `ns-resize`, `ew-resize`, `grab`, `click`), wheel / pinch X-zoom anchored at cursor, wheel over Y-axis for Y-zoom, X/Y axis drag-zoom, double-click/double-tap Y-axis (`resetAutoScaleY`) or plot (`resetView`), and secondary-click context menu.
- **Touch / Mobile**: Single-finger pan + inertial momentum scroll, pinch-to-zoom, long-press or two-finger hold to pin crosshair, independent X/Y crosshair end-label scrubbing, tap empty space to dismiss pinned crosshair, press-drag-release for 2-point drawing tools, and finger-offset touch glide cursor for accurate mobile wick placement.

---

## Documentation & License

- [CHANGELOG.md](CHANGELOG.md) — Release history.
- [Example App](example/lib/main.dart) — Full interactive showcase app (`1-Pane`/`2-Split`/`4-Grid`, live `10/100/500 Hz` streaming, all 37 tools, 88 indicators, VPVR, Bar Replay, Compare, Scripting).
- Licensed under the **MIT License** ([LICENSE](LICENSE)).
