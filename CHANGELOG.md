## 2.0.0 - 88 Indicators, Script Upgrades & Accessibility

**Upgrading from 1.0.0**

- Code that switches over every `IndicatorType` needs cases for the 63 new values, and code that switches over `ScriptStmt` needs a case for `ScriptTupleAssignStmt`.
- Custom scripts can give different results: indented `if` / `else` bodies are now fully conditional, and `var` variables keep their value from bar to bar. Uneven indentation, and two statements on one line without a `;`, are now errors.
- Pivot Points now use the previous day only, so their levels change.

**All changes**

- **Screen reader support**: the candle series is now an adjustable semantics node with a summary label and per-candle stepping, and orders (with a Cancel button), positions, and price alerts are exposed as individual nodes.
- **Keyboard candle stepping**: `Shift+ArrowLeft` / `Shift+ArrowRight` in `ChartDrawingShortcuts`, plus `CrossHairController.stepCandle`.
- **Fixed**: indicator values on live data. When a bar's final tick and the next bar arrived in the same frame, 22 of 25 indicators kept a stale value for the closed bar. Late corrections to older bars were ignored by indicators, custom scripts, and the cached candle and volume drawing.
- **Added**: scripts accept indented `if` / `else` bodies as well as braces.
- **Changed**: only the first line of an indented body without braces used to be conditional, and the rest ran on every bar. The whole body is now conditional, so results of such scripts change. Uneven indentation is a compile error.
- **Added**: scripts support `var` declarations, which keep their value from bar to bar, and type names in declarations (`float x = close`). `var` used to be ignored, so such variables were reset on every bar.
- **Fixed**: `na(x)` was read as the value `na` followed by a separate statement, so the test never ran.
- **Changed**: two statements on one line without a `;` between them are now a compile error. `varip` is reported as unsupported.
- **Added**: scripts can use the chart's own indicators: `ta.macd`, `ta.bb`, `ta.kc`, `ta.donchian`, `ta.supertrend`, `ta.sar`, `ta.dmi`, `ta.adx`, `ta.stoch`, `ta.cci`, `ta.mfi`, `ta.vwap`, `ta.obv`, `ta.cvd`, `ta.ichimoku`, `ta.pivots`, `ta.autofib`, `ta.dema`, `ta.tema` and `ta.hma`. Several values are assigned with `[a, b, c] = ta.macd(...)`. Code that switches over the sealed `ScriptStmt` class needs a case for `ScriptTupleAssignStmt`.
- **Added**: ten indicators, on the chart and in scripts: VWMA, Williams %R, Stochastic RSI, Aroon, Chaikin Money Flow, TRIX, Awesome Oscillator, Rate of Change, Standard Deviation and Choppiness Index. Code that switches over every `IndicatorType` needs cases for them.
- **Added**: 53 more indicators on the chart, 88 in total. Overlays: `alma`, `dwma`, `smma`, `lsma`, `zlema`, `kama`, `mcGinley`, `maCross`, `maRibbon`, `guppy`, `alligator`, `envelope`, `vwapBands`, `chandelierExit`, `chandeKrollStop`, `volatilityStop`, `centralPivotRange`, `camarillaPivots`, `fibonacciPivots`, `previousDay`, `previousWeek`, `openingRange`, `week52`, `fractals`, `zigZag`. Sub-charts: `accumulationDistribution`, `advanceDecline`, `balanceOfPower`, `chaikinOscillator`, `chandeMomentum`, `connorsRsi`, `coppockCurve`, `detrendedPrice`, `elderForce`, `fisherTransform`, `historicalVolatility`, `massIndex`, `momentum`, `netVolume`, `negativeVolume`, `volumeOscillator`, `priceVolumeTrend`, `rankCorrelation`, `relativeVigor`, `relativeVolatility`, `smiErgodic`, `squeezeMomentum`, `trendStrength`, `trueStrength`, `ultimateOscillator`, `vortex`, `waveTrend`, `zScore`. They are not available as `ta.*` functions in scripts. Code that switches over every `IndicatorType` needs cases for them.
- **Added**: with two or more overlay indicators, a button folds the on-chart legend into a count. In a short pane it starts folded.
- **Fixed**: the legend showed an old value for indicators that have none on the latest bar, such as the inactive side of a Supertrend.
- **Changed**: sub-charts in `FintechMultiPaneChart` shrink in short panes, so the main chart keeps at least 45% of the height. Many sub-charts used to hide it or overflow.
- **Changed**: `FintechDualChart` keeps the state of its panes when `orientation` changes.
- **Added**: panes of `FintechMultiChartGrid` accept `compareController`, `crossHairController`, `enableTapAndTrade` and `onCreateAlertAtPrice`, and the grid has `showDrawingStepBanner`.
- **Fixed**: the OHLC text in `FintechMultiChartGrid` panes ran under the maximize button.
- **Added**: "MACD + Supertrend" script preset.
- **Fixed**: the Pivot Points indicator used the high and low of all earlier days. It now uses the previous day only, so its levels change on charts with more than two days of data.
- **Fixed**: `ta.sma` of a series that starts late, such as `ta.sma(ta.rsi(close, 14), 3)`, began one bar late.
- **Performance**: custom scripts no longer rerun over the whole history on every tick. `ScriptController` keeps the script's state and executes only the live and new bars, with identical results. Scripts that read future bars still rerun in full. `ScriptSession` exposes the same for direct use of the engine.
- **Fixed**: a running script closed an open trade execution card on every tick, and notified the chart twice per tick.
- **Added**: `CandleChartController.historyRevision`, which changes whenever bars before the live tail may have changed.
- **Fixed**: linked panes in `FintechMultiChartGrid` and `FintechDualChart` now align by date. Panes with the same timeframe but different amounts of history used to show different dates, and live ticks could pull other panes back.
- **Fixed**: indicator legends and the zoom/scroll pill no longer overflow in narrow panes. Legends wrap onto extra lines, and the pill scales down.
- **Performance**: `FintechMultiPaneChart` rebuilt the whole chart, and `ChartDrawingToolbar` every button, on each indicator tick. Both now rebuild only when something they show changes.
- **Performance**: the OHLC text and indicator legend values update at most 10 times a second on live ticks. Moving the crosshair, a new bar, or changing indicators still updates them at once.
- **Performance**: shaded bands (Bollinger, Keltner, Donchian and script `fill`) are drawn as triangles where the two lines do not cross.
- **Fixed**: `overlayBuilder` and `inlineOhlcBuilder` in `FintechCandleChart` now update on live ticks, and changes to axis sizes or decimals apply at once. Before, this depended on having an indicator.
- **Fixed**: the stop label of long and short position drawings showed `--0.01%` when the stop was on the profitable side of the entry. It now shows `+0.01%`. Percentages for negative entry prices also have the right sign.
- **Example**: status messages hide after four seconds, and trailing stop moves no longer show one.
- **Example**: added a "Link time" toggle (off by default) for the split layouts.
- **Example**: tap a chart in the 2 and 4 chart layouts to select it. Search, interval, range, indicators, drawings, replay and orders apply to that chart. The simulated live data feeds every chart.
- **Example**: 2 and 4 chart layouts on phones, a layout for phones held sideways, line icons instead of emoji, and a new indicator panel with search, categories, favourites and an editor for inputs and colors.
- **Example**: split into modules, with fewer rebuilds while streaming, a chart-first layout on tablets, and a 500 ticks per second benchmark (`example/benchmark/stream_benchmark.dart`).
- **Changed**: the chart no longer exposes a generic semantic tap/long-press. A synthesized tap landed at the chart center and could trigger a Tap & Trade order request.

## 1.0.0 - Public Package Release: Streaming Ingestion, Custom Overlays & Placement API

- **Any-Source WebSocket, Binary Buffer & Tick Stream Ingestion (`CandleChartController`, `MarketTick`, `TickVolumeMode`, `MarketHours`)**:
  - Added `MarketTick` (including flexible `MarketTick.fromJson` and custom-key `Candle.fromJson`), `TickVolumeMode` (`incremental`, `cumulativeSession` with automatic delta derivation & rollover detection), plus `CandleChartController.ingestTradeTick` / `ingestMarketTick` to aggregate raw trade/quote ticks automatically into timeframe-aligned OHLCV bars (`open`/`high`/`low`/`close`/`volume`).
  - Added zero-allocation packed typed-array ingestion (`ingestPackedTicks`, `ingestPackedCandles`, `bindPackedTickStream`) accepting `Float64List` buffers (e.g. decoded in a background `Isolate` and transferred via `TransferableTypedData`).
  - Added `CandleChartController.bindStream`, `bindCandleStream`, and `bindTickStream` adapters with automatic subscription cleanup in `dispose()`, plus mutable `updateMarketHours` and `MarketHours.indiaEquities`, `MarketHours.usEquities`, and `MarketHours.continuous24x7` presets.
  - Added left-edge historical pagination callback `CandleChartController.onLoadMoreHistory` & `CandleChartConfig.historyLoadThresholdBars` with single-shot boundary debouncing.
- **Full Theme, Formatter & Widget Placement Customization (`FintechChartTheme`, `CandleChartConfig`, `FintechCandleChart`, `FintechMultiPaneChart`)**:
  - Added explicit `surfaceBackgroundColor` / `surfaceTextColor` constructor & `copyWith` overrides on `FintechChartTheme` and `CandleChartConfig.priceFormatter` (`PriceLabelFormatter`) for Y-axis ticks, LTP pill, High/Low tags, and crosshair badge formatting.
  - Added alignment & padding controls (`inlineOhlcAlignment`/`Padding`, `legendAlignment`/`Padding`, `navPillAlignment`/`Padding`, `drawingStepBannerAlignment`/`Padding`, `executionCardAlignment`/`Padding`), custom slots (`overlayBuilder`, `inlineOhlcBuilder`, `emptyStateBuilder`, `extraContextMenuItems`), and granular toggles (`showCrosshair`, `showCrosshairQuickOrderButton`, `enableWheelZoom`, `enablePinchZoom`, `enableAxisDragZoom`, `enableDoubleTapReset`), all forwarded cleanly through `FintechMultiPaneChart`.
- **Rendering, Indicator & Broker-Execution Engine Optimizations**:
  - Added `CandleChartConfig.enablePictureCache` (default `true`) caching static gridlines, session breaks, watermark, and historical bars into a `ui.Picture` via `PictureRecorder` in `RenderCandleChart` so intra-candle live ticks replay history in one GPU draw call.
  - Added automatic sub-pixel OHLC column downsampling in `ChartSeriesPainter` and `_paintVolumeOverlay` when `barSpacing * devicePixelRatio < 1.5`, bounding draw calls by physical screen width even with thousands of visible candles.
  - Added `IndicatorCalculator.updateLastTick` and incremental state snapshots across all 25 built-in indicators (`IndicatorController`), keeping live tick & single-bar updates in $O(1)$ / $O(P)$ time bit-for-bit identical to full recomputation.
  - Added `TradeOverlayController.tickSize` price quantization (`quantizePrice`, `snapPrice`) and full `onDragStart`, `onDragUpdate`, and `onDragEnd` lifecycle hooks wired into `FintechCandleChart`.
- **Pub.dev Readiness**: Added MIT `LICENSE`, `.pubignore`, `topics` in `pubspec.yaml`, updated `README.md`, and aligned package version to `1.0.0`.

## 0.10.0 - TradingView Parity Release: Scale Modes, VPVR, Bar Replay, Compare, Object Tree, Data Window & Pine DSL

- **Smart Non-Interfering Live Auto-Follow & Vertical Auto-Zoom (`CandleChartConfig.autoFitLiveRange`)**:
  - Updated `CandleChartController` (`lib/src/controllers/candle_chart_controller.dart`), `AxisDragZoomController` (`lib/src/controllers/axis_drag_zoom_controller.dart`), and `FintechCandleChart` (`lib/src/widgets/fintech_candle_chart.dart`) to track active pointer/fling/pinned-crosshair interaction (`isUserInteracting`), record exact plot width, automatically follow newly appended live bars while watching the live edge, and auto-expand out-of-view manual Y-axis zoom bounds on live ticks only when the user is not actively interacting.
- **Scale Modes, Inverted Axis & 3 New Chart Types (`PriceScaleMode`, `CandleChartType`)**:
  - Added `PriceScaleMode` (`linear`, `logarithmic`, `percentage`, `indexedTo100`), `invertedScale`, and `baselinePrice` to `chart_coordinates.dart`, `axis_calculator.dart`, `candle_chart_controller.dart`, and `CanvasSettingsPanel`.
  - Added TradingView `CandleChartType.ohlcBars`, `CandleChartType.baseline`, and `CandleChartType.columns` to `series_painters.dart` and `ChartStyleMenuButton`.
- **Visible Range Volume Profile (`VPVR`)**: Added `lib/src/indicators/volume_profile.dart` computing horizontal buy/sell volume buckets, Point of Control (`POC`), and 70% Value Area (`VAH` / `VAL`), rendered on `RenderCandleChart` (`lib/src/rendering/render_candle_chart.dart`).
- **Bar Replay Mode & Compare Symbol Overlays**:
  - Added `BarReplayController` (`lib/src/controllers/bar_replay_controller.dart`) and `BarReplayControls` (`lib/src/widgets/bar_replay_controls.dart`) (`stepForward`, `stepBackward`, variable speed play/pause, clean exit back to full history).
  - Added `CompareSymbolController` (`lib/src/controllers/compare_symbol_controller.dart`) with timestamp-aligned `%` normalized overlay plotting and tags directly in `RenderCandleChart`.
- **Object Tree, Data Window & Pine Script `barcolor(...)`**:
  - Added `ObjectTreePanel` (`lib/src/widgets/object_tree_panel.dart`) and `DataWindowPanel` (`lib/src/widgets/data_window_panel.dart`).
  - Added `barcolor(...)`, `ta.change`, `ta.mom`, `ta.roc`, `ta.tr`, and `math.sqrt`/`pow`/`floor`/`ceil` in `lib/src/scripting/script_engine.dart` + `EMA BarColor Trend` preset.

## 0.9.8 - Mobile Phone Layout, Long-Press Crosshair & End-Label Scrubbing

- **Persistent Long-Press Crosshair & Independent Axis Scrubbing (`FintechCandleChart`, `CrossHairController`, `CrossHairOverlay`)**:
  - Added single-finger long-press gesture (`LongPressGestureRecognizer`) so pressing & holding scrubs candles live and leaves the crosshair pinned on finger lift; tapping empty plot space dismisses it instantly (`0ms` delay).
  - Added independent X-axis (`updateXAxisOnly`) and Y-axis (`updateYAxisOnly`) crosshair end-label dragging using exact painted `xAxisPillRect` / `yAxisPillRect` bounds, plus a crisp circular `+` badge opening `Create Alert` / `Draw Horizontal Line` at the active crosshair price.
  - Added smooth touch drawing cursor panning when placing non-freehand tools with `PointerDeviceKind.touch` so users can glide the crosshair cursor to exact wicks without finger occlusion and tap to place each anchor.
- **Dedicated Mobile Portrait Terminal UI (`example/lib/main.dart`)**:
  - Replaced wide-screen card packing on compact viewports (`< 760px`) with a dedicated phone terminal layout: compact 2-line instrument app bar (`<`, ticker + live price, `🔍`, `⚡`, theme toggle), contextual OHLC crosshair / drawing-step pill header replacing `Chart | Option Chain | Watchlist | Scanners` tabs dynamically while scrubbing or drawing, full-bleed chart with bottom-right `⛶` full-screen toggle, 5 quick action tiles (`Range`, `Interval`, `Indicator`, `Drawing`, `Settings`) with slide-up bottom sheets, 3 module cards, `Live snapshot` metrics grid, sticky bottom `Buy`/`Sell` action bar, and Option Chain `OI support` / `Max Pain` / `OI resistance` strike badges.

## 0.9.7 - Android Build, Mobile Responsive Layout & Inline OHLC Polish

- **Android Platform Runner & Verified APK Build**: Added Android runner (`example/android`) and verified `flutter build apk --debug` + live Vulkan/Impeller execution on physical Android (`SM S921E`, Android 17 / API 37).
- **Mobile Portrait/Compact Responsiveness**: Updated `example/lib/main.dart` with `SafeArea`, auto-collapsed Option Chain drawer overlay on compact viewports (`< 760px`), constrained floating `DrawingSettingsPanel` & centered modals, compact header/row-1 ticker overflow protection, and `390x844` widget tests.
- **Single-Line Compact `ChartInlineOhlc`**: Prevented narrow-plot multi-line OHLC wrapping in `lib/src/widgets/chart_inline_ohlc.dart` so `EMA` / indicator legend rows no longer collide on portrait phones.

## 0.9.6 - Zero-Lag Rapid-Click & Drag-to-Place Drawing Gestures

- **Zero-Lag Drawing Placement (`_GuardedDoubleTapGestureRecognizer`)**: Prevented `DoubleTapGestureRecognizer` from competing in the gesture arena during fixed-step drawing placement (`1-point`, `2-point`, `3-point`, `4/5/6-point` tools) or when tapping an existing drawing, eliminating the `300ms` click delay, dropped first clicks on rapid clicks (`< 300ms`), and stale `_lastTapLocal` overwrites (`onTapUp`).
- **Press-Drag-Release for 2-Point Drawing Tools**: Added drag-to-place support in `FintechCandleChart` (`_twoPointDragActive`) for all `2-point` tools (Trendline, Ray, Extended Line, Arrow, Rectangle, Circle, Fib Retracement, Gann, Ranges, Long/Short Position) with live rubber-band preview and crosshair tracking, without panning the chart.

## 0.9.5 - Delete Popup Menu & Transaction-Safe Undo / Redo

- **Interactive Delete / Trash Popup (`REMOVE FROM CHART`)**: Replaced immediate blind clear on `ChartDrawingToolbar`'s Trash button (`toolbar_clear`) with a pro-terminal flyout popup (`_TrashFlyoutButton`) offering selective removal (`Remove selected`, `Remove drawings`, `Remove all drawings` when locked exist, `Remove indicators`, `Remove orders & alerts`, and `Remove drawings & indicators` / `Remove all`) with live item counts, hover feedback, click-outside & `Escape` dismissal.
- **Transaction-Safe Undo / Redo**: Updated `ChartDrawController.beginEditTransaction()` / `endEditTransaction()` so drag-start/click-jitter with no actual mutation never pushes duplicate no-op snapshots or wipes `_redoStack`; added `clearHistory()`, `_hoveredDrawingId` cleanup on undo/redo, and `ChartDrawingBuilderController.undoDraftStep()` for stepping back multi-point draft anchors mid-placement.
- **Workspace-Wide Keyboard Shortcuts & Per-Symbol History**: Guarded `ChartDrawingShortcuts` against intercepting `EditableText` inputs and wrapped the full workspace in `example/lib/main.dart` so `Ctrl/Cmd+Z`, `Ctrl+Y`/`Ctrl+Shift+Z`, and `Delete`/`Backspace` work reliably across the UI; preserved per-symbol drawings cleanly when switching contracts.

## 0.9.4 - Clean Default Chart, Option Price Sync & Functional Option Chain

- **Clean Default Chart Canvas**: Removed forced default `ATR (14)` and `RSI (14)` sub-pane charts on startup so the main candlestick chart renders at full height cleanly (all 25 indicators remain selectable anytime via the `fx` Indicators menu).
- **Exact Option & Index Price Synchronization**: Rebased generated candle series to target LTP values with underlying correlation blending so active charts match Option Chain / Watchlist LTP values to the decimal (e.g., `25650 Call` = `336.75`, `25850 Put` = `94.50`), and cleared stale index drawings/orders when switching symbols.
- **Fully Functional Option Chain & Sidebar**: Wired inline strike search (`🔍`), `< Call` / `Put >` detail views with `Δ`, `15 Dec` / `22 Dec` expiry recalculation, `⚙` display toggles (`OI Bars`, `OI %`, `ATM ±2`), `STRIKE ↑/↓` sort toggle, clickable Spot Divider Pill to return to `NIFTY50 INDEX`, and `[☆]` -> `★ Watchlist` bookmark sync.

## 0.9.3 - Pro Terminal Layout Polish

- **Workspace Architecture (`example/`, `ChartDrawingToolbar`, `IndicatorResizer`)**:
  - Added `expand` and `borderRadius` options to `ChartDrawingToolbar` so the drawing rail spans the full workspace height as a rounded card, and refined `IndicatorResizer` to paint a seamless `1px` hairline divider when idle (revealing the grip only on hover/drag).
  - Updated `ChartInlineOhlc` to use `%chg:` label formatting and `FintechChartTheme.charcoalDark()` (`#141414` cards / `#000000` outer gutter / `#0B9981` bullish / `#F23645` bearish), plus boundary clipping guard on `RenderCandleChart._paintXAxis` so edge timestamps never half-clip.
  - Rebuilt `example/lib/main.dart` into floating `#141414` rounded cards over `#000000` with a 2-row chart card header (`Buy`/`Sell` pills, `1D..5Y | 1m..15m`, compact icon strip), full-bleed plot height without cluttered bottom toolbars, compact Stream & Lab popover (`10/100/500 Hz`, `Inject Faults`, `Tap&Trade`, `DSL Script`), 2-row Option Chain header with Spot divider & OI depth bars, and `Watchlist`/`Scanners`/`Option Chain` vertical rail.

## 0.9.2 - Side-by-Side Visual, Interaction & Modal Polish Pass

- **Sub-Pane Crosshair & Y-Axis Fixes**:
  - Added `CrossHairState.isSynced` (`CrossHairController`, `CrossHairRenderObject`) so synced crosshairs from sibling panes paint vertical timestamp alignment across sub-panes without displaying foreign Close prices on sub-pane Y-axes.
  - Updated `RenderCandleChart._paintYAxis` to reserve vertical clearance for the LTP + countdown pills so adjacent Y-axis tick labels never collide behind `00:00`, added `CandleChartConfig.useDirectionalLtpColor`, and expanded `IndicatorResizer` hit height/hover affordance (`10px`).
- **Charcoal Dark Theme & Live Readouts**:
  - Added `FintechChartTheme.charcoalDark()` (`#141414` panels, `#0B9981` bullish, `#F23645` bearish, `#FFFFFF` crisp crosshair badges) plus `surfaceBackgroundColor` / `surfaceTextColor` helpers so light crosshair badges never make floating menus white-on-white.
  - Added formatted `V:` (Volume) and `Chg:` (`+diff (+pct%)`) to `ChartInlineOhlc`, and live latest numeric values alongside indicator names in `IndicatorLegendOverlay` (`EMA (20) 25915.86`) and `SubChartIndicatorPane` (`ATR (14) 14.24`).
- **Dropdowns, Context Menu, Symbol Search, Drawing Flyouts & Option Chain Depth**:
  - Upgraded `ChartTopTray` with an anchored **Chart Style dropdown** (`Candle`, `Hollow Candle`, `Heikin Ashi`, `Renko`, `Line`, `Step Line`, `Area` with glyphs + checkmark) and clickable `onSymbolTap` trigger; forwarded `onOpenChartSettings`, `onOpenIndicators`, and `onCreateAlertAtPrice` through `FintechMultiPaneChart` for the 5-item icon+shortcut Context Menu.
  - Upgraded `ChartDrawingToolbar` flyouts with section headers, tool glyphs, shortcut badges (`Alt+T`, `Alt+H`, `Alt+V`, `Alt+F`, `Alt+Shift+R`), `☆`/`★` pinning, toggleable **Favorites Quick Bar (`★`)**, and smart `Escape` bubbling via `_CancelDrawingAction`.
  - Upgraded `example/` with `FintechChartTheme.charcoalDark()`, centered backdrop modals (`Indicators`, `Canvas Settings`, `Symbol Search`) with `Escape` + click-outside dismissal, 10-strike Option Chain with proportional green/red OI depth bars + Spot Price divider, and collapsible `Watchlist` (`Shift+W`) / `Scanners` (`Shift+C`) right-rail tabs.
- Expanded package test suite to 72 passing unit and widget tests (`test/terminal_parity_test.dart`) and verified end-to-end in `example/` widget tests and Chrome CanvasKit.

## 0.9.1 - On-Chart Indicator Controls & Interactive Chrome Sample App

- **On-Chart Indicator Legend & Hover Controls** (`IndicatorLegendOverlay`, `IndicatorController`, `FintechCandleChart`): Added hover-expanding overlay legend pills (`● Name`, `Hide`/`Show` visibility toggle, `↑` bring-to-front z-order control, and `✕` quick remove) with configurable `showIndicatorLegend` on `FintechCandleChart`.
- **Sub-Pane Reordering & Hover Controls** (`SubChartIndicatorPane`, `IndicatorController.moveSubChart`, `IndicatorController.moveOverlayOrder`): Added hover-activated `Hide`/`✕` actions on sub-pane headers and top-right `[↑]` / `[↓]` buttons to reorder oscillator sub-panes interactively.
- **Interactive Chrome/Web & Windows Sample App (`example/`)**: Added `FintechChartsDemoApp` built strictly on `package:flutter/widgets.dart` showcasing `1-Pane` / `2-Split` / `4-Grid` synchronized layouts, live `Paused`/`10 Hz`/`100 Hz`/`500 Hz` `enqueueLiveCandle` streaming, fault injection (`NaN`/`Infinity`/inverted bars), `NIFTY50 Option Chain` row hover `[📊]`/`[☆]` switching (`25850` / `94.50` -> `NIFTY 15 Dec 25850 Put`), Tap & Trade, `ScriptEditorPanel` + `BacktestReportCard`, `CanvasSettingsPanel`, offscreen PNG snapshot preview, Dark/Light themes, and keyboard drawing shortcuts.
- Expanded package test suite to 71 passing unit and widget tests (`test/indicators_and_multi_pane_test.dart`, `test/all_37_drawing_tools_test.dart`), plus end-to-end widget & Chrome WebGL verification in `example/`.

## 0.9.0 - Pro Terminal Web Parity Pass

- **Dynamic Region & Tool Cursors** (`ChartPointerListener`, `FintechCandleChart`): Dynamically switches cursor across `SystemMouseCursors.precise` (plot), `resizeUpDown` (Y-axis), `resizeLeftRight` (X-axis), `grab` (hovering placed drawings), and `click` (hovering crosshair `+` badge), plus `PointerEnterEvent` activation.
- **Session/Day Breaks & Bar-Close Countdown** (`CandleChartConfig`, `RenderCandleChart`, `CanvasSettingsPanel`): Added intraday day-boundary vertical dashed dividers (`showSessionBreaks`) and Y-axis bar-close countdown pill (`showBarCountdown`, `RenderCandleChart.formatBarCountdown`).
- **Selected-Drawing Endpoint Axis Highlight Pills** (`DrawingsRenderObject`): Highlights selected anchor prices on `yAxisRect` and anchor timestamps on `xAxisRect` with accent-bordered badges.
- **Complete Chart & Drawing Hotkeys** (`ChartDrawingShortcuts`, `ChartDrawingToolbar`): Added `Alt+T` (Trendline), `Alt+H` (drop Horizontal Line at crosshair), `Alt+V` (Vertical), `Alt+F` (Fib), `Alt+Shift+R` (Rectangle), `Ctrl/Cmd+C`/`V` duplicate, Arrow-key selected-drawing nudge / chart pan, `Ctrl+ArrowUp/Down` X-zoom, `Alt+R` reset, `/` Indicators callback, and `Keep drawing` (`stayInTool`) toolbar toggle.
- **Floating Hover Nav Pill, Context Menus & `ta.*` Script Aliases**: Added hover-revealed bottom-center `[- | + | < | > | ↺]` pill (`showFloatingNavPill`), secondary-click context menu (`showContextMenu`), 2-item Crosshair `+` action menu (`Create Alert` + `Draw Horizontal Line` + `Quick Order`), `ta.*` / `input.*` / `math.*` aliases in `ScriptEngine`, and custom script resize support in `IndicatorResizer`.
- **1–8 Pane Synchronized Grid (`FintechMultiChartGrid`)**: Added `ChartGridPreset` (`single1`, `cols2`, `rows2`, `grid3`, `grid4`, `grid6`, `grid8`) with active-pane border, per-pane maximize/restore (`⤢`/`⤡`), shared crosshair sync, and optional timestamp/bar-spacing sync.
- Expanded test suite to 69 passing unit and widget tests (`test/terminal_parity_test.dart`).

## 0.8.2 - Terminal Chart Features (High/Low Callouts, In-Plot Volume, Tap & Trade, Auto-Trailing SL)

- Added `CandleChartConfig.showHighLowLabels` (default `true`) painting visible-range highest high & lowest low wick dot callouts and price tags in `RenderCandleChart`.
- Added `CandleChartConfig.showVolumeOverlay` & `volumeOverlayHeightFraction` rendering translucent bullish/bearish volume bars along the bottom of the main price plot behind candlesticks.
- Added toggles in `CanvasSettingsPanel` for `High / Low Price Callouts` and `In-Plot Volume Overlay`.
- Added `trailingStopDistance` & `trailingStopStep` on `ChartTradePosition` plus `TradeOverlayController.applyLivePriceTick(double)` (wired to live candle ticks in `FintechCandleChart`) for automatic trailing SL ratcheting.
- Added Tap & Trade via both the interactive `+` quick-order badge adjacent to the crosshair Y-axis pill (`CrossHairOverlay.showQuickOrderButton`, `CrossHairController.quickOrderButtonRect`) and `FintechCandleChart.enableTapAndTrade` / `onQuickOrderRequested`.
- Expanded test suite to 64 passing tests (`test/trading_overlays_test.dart`).

## 0.8.1 - Fault Tolerance, High-Frequency Ingestion & Performance Pass

- **Fault tolerance & input sanitization**: Added `Candle.isValid` and `Candle.sanitized()` (filtering `NaN`/`Infinity`/negative timestamps and normalizing swapped or clipped highs/lows across `setCandles`, `prependHistoricalCandles`, and live tick ingestion), plus binary-search sorted insertion/replacement for out-of-order late ticks in `CandleChartController`.
- **Zero-copy display views & coalesced high-frequency ingestion**: Replaced `O(N)` per-tick `.toList()` copies in `CandleChartController` with a zero-copy `UnmodifiableListView` over `BufferList<Candle>`, added `O(1)` incremental Heikin-Ashi tail updates, and added `enqueueLiveCandle` / `appendLiveCandlesBatch` backed by `FrameSafeNotifier.notifyListenersCoalesced()` (coalescing thousands of ticks/sec to 1 repaint per display frame).
- **Zero-frame-lag animations**: Updated `FrameSafeNotifier.notifyListenersFrameSafe()` so `SchedulerPhase.transientCallbacks` (inertia tickers & animations) notify synchronously within the active vsync frame instead of deferring by one frame.
- **Drawings performance**: Added cached `ChartDrawController.drawings` sorted snapshot, zero-sort backward pass in `DrawingHitTester.hitTestAll(assumeSortedAscending: true)`, bounded viewport culling in `DrawingsRenderObject.paint`, and cached + viewport-culled `AnchoredVwapMath` paths in `RangePositionVwapPainter`.
- **Widget & GPU layer isolation**: Wrapped chart canvas layers (`_CandleChartLeaf`, `MainChartIndicatorsOverlay`, `TradeOverlaysLayer`, `CandleChartDrawingsOverlay`, `CrossHairOverlay`, `ChartInlineOhlc`) in `RepaintBoundary`, hoisted per-frame `Paint` instances in `IndicatorSeriesRenderer._paintCloudBand`, and converted `ChartInlineOhlc` to rebuild only when the active/hovered candle actually changes.
- Expanded test suite to 62 passing tests (`test/stress_and_fault_tolerance_test.dart`).

## 0.8.0 - Stage 8

- Added Pine-inspired custom scripting DSL lexer & recursive-descent parser (`ScriptLexer`, `ScriptParser`, `ScriptCompileException`, AST statements & expressions supporting comments, hex colors, ternaries, series lookbacks `series[n]`, unary/binary/logical ops, and positional + named arguments).
- Added incremental/vectorized `ScriptEngine` supporting built-in series (`open`, `high`, `low`, `close`, `volume`, `hl2`, `hlc3`, `ohlc4`, `bar_index`, `time`), TA built-ins (`sma`, `ema`, `wma`, `rma`, `rsi`, `atr`, `stdev`, `highest`, `lowest`, `crossover`, `crossunder`, `abs`, `min`, `max`, `round`, `nz`, `na`, `iff`), and output directives (`indicator`, `strategy`, `plot`, `hline`, `fill`).
- Added strategy backtesting engine (`BacktestTrade`, `BacktestReport`, `ScriptExecutionResult`) supporting `strategy.entry`, `strategy.close`, `strategy.close_all`, `strategy.exit` (intrabar SL/TP hits), commissions, equity curve, win rate, profit factor, max drawdown, and `ChartTradeExecution` marker generation.
- Extended `IndicatorController` with `setCustomOutput` / `removeCustomOutput` (supporting both overlay scripts on `FintechCandleChart` and resizable sub-panes on `FintechMultiPaneChart`) and added `ScriptController` with 3 starter `ScriptPreset` templates.
- Added pure-`widgets.dart` `ScriptEditorPanel` and `BacktestReportCard` (with equity curve sparkline).
- Expanded test suite to 59 passing unit and widget tests (`test/stage8_scripting_backtest_test.dart`). All 8 planned stages complete!

## 0.7.0 - Stage 7

- Added `Timeframe.standardPresets` and `Timeframe.tryParse`, plus `CandleResampler.resample` for aggregating source candles into arbitrary standard or custom intervals (e.g. `7m`, `45m`, `2h`) anchored to `MarketHours` session open.
- Added `FintechChartTheme.copyWith` and expanded `CandleChartConfig` with `copyWith`, independent `showHorizontalGrid` / `showVerticalGrid` / `showAxisBorders` toggles, and configurable centered background watermarks (`showWatermark`, `watermarkText`, `watermarkSecondaryText`, `watermarkColor`, `watermarkFontSize`) painted in `RenderCandleChart`.
- Added `CandleChartController.setViewportPosition` and `scrollToLatest`.
- Added pure-`widgets.dart` `CanvasSettingsPanel`, `ChartTopTray` (preset + inline custom timeframe builder, chart type cycler, panel triggers), and `ChartBottomTray` (Zoom +/-, Log, Auto Y, Latest, Reset).
- Added `FintechDualChart` supporting side-by-side or stacked synchronized charts with shared `CrosshairSyncController` and loop-guarded timestamp/bar-spacing viewport locking (`DualChartSyncMode.fullViewport`).
- Added `ChartSnapshotExporter` (`captureBoundaryPng` via `RepaintBoundary` and self-contained `renderOffscreenPng` supporting watermark, overlay indicators, and drawings via shared `RenderCandleChart.paintCanvas` and `DrawingsRenderObject.paintSingleDrawing`).
- Expanded test suite to 54 passing unit and widget tests (`test/stage7_trays_dual_snapshot_test.dart`).

## 0.6.0 - Stage 6

- Added trading overlay domain models (`TradeSide`, `AlertCondition`, `ChartTradeOrder`, `ChartTradePosition` with `unrealizedPnl`, `ChartTradeExecution`, `TradeExecutionGroup`, `TradeExecutionGrouping.groupByBar`, `ChartPriceAlert`, `ChartBasketLeg`).
- Added `TradeOverlayController` (`FrameSafeNotifier`) managing live orders, open positions, executions, alerts, and basket legs, exposing `onOrderPriceChanged`, `onOrderCancelled`, `onPositionSlChanged`, `onPositionTpChanged`, `onAlertPriceChanged`, and painted target hit-testing (`hitTestAt`).
- Added `TradeOverlaysLayer` / `TradeOverlaysRenderObject` rendering dashed order lines with cancel `×` pills, position entry + live P&L pill + SL/TP lines, price alerts, dotted basket leg strike references, and per-bar grouped execution chevrons with multi-fill counter badges.
- Added pure-`widgets.dart` `TradeExecutionDetailsCard` (layered above chart gesture capture) and wired interactive vertical line dragging and tap actions into `FintechCandleChart` and `FintechMultiPaneChart`.
- Expanded test suite to 48 passing unit and widget tests (`test/trading_overlays_test.dart`).

## 0.5.0 - Stage 5

- Added indicator models & templates (`IndicatorType` [25 built-in indicators], `IndicatorPlacement`, `IndicatorPlotStyle`, `IndicatorPlotSeries`, `IndicatorCloudBand`, `IndicatorHorizontalLevel`, `IndicatorOutput`, `IndicatorInstanceConfig`, `IndicatorTemplate`).
- Added $O(N)$ rolling `IndicatorCalculator` covering SMA, EMA, WMA, DEMA, TEMA, HMA, VWAP, Bollinger Bands, Keltner Channel, Donchian Channel, Supertrend, Parabolic SAR, Ichimoku Cloud, Pivot Points (CPR), Auto Fib, Volume, RSI, MACD, Stochastic, ADX, ATR, CCI, MFI, OBV, and CVD.
- Added `IndicatorController` (caching computed outputs across pan/zoom ticks and recomputing automatically on candle/config updates + JSON export/import & sub-chart resize clamping).
- Added `IndicatorSeriesRenderer`, `MainChartIndicatorsOverlay`, `SubChartIndicatorPane` (X-synced & crosshair-synced sub-pane with independent Y-axis), `IndicatorResizer`, and `FintechMultiPaneChart`.
- Added pure-`widgets.dart` `IndicatorSelectorPanel` (searchable, categorized) and `ActiveIndicatorsPanel` (toggle visibility, adjust period, remove).
- Expanded test suite to 44 passing unit and widget tests.

## 0.4.0 - Stage 4

- Added specialized drawing math engines (`lib/src/drawing/math/drawing_math.dart`): `TrendlineStats`, `FibonacciMath`, `GannMath`, `ElliotWaveDegree` & `ElliotWaveMath`, `RangeMetrics`, `LongShortMetrics`, and `AnchoredVwapMath` (cumulative VWAP + standard-deviation bands).
- Modularized all 37 drawing tool painters under `lib/src/drawing/painters/` (`DrawingPaintUtils`, `LineAndChannelPainter`, `FibAndGannPainter`, `ElliotWavePainter`, `ShapesAndAnnotationsPainter`, `RangePositionVwapPainter`) and wired `DrawingsRenderObject` as the clean dispatcher.
- Added pure-`widgets.dart` `DrawingSettingsPanel` for live editing of color swatches, stroke thickness, line style, trendline stats toggle, z-order, lock/unlock, duplicate, and delete.
- Expanded test suite to 39 passing unit and widget tests covering all math engines, all 37 `DrawingType` renders, and `DrawingSettingsPanel`.

## 0.3.0 - Stage 3

- Added drawing data & style models (`DrawingType` for all 37 tools, `DrawingToolGroup`, `ChartMagnetMode`, `ChartDrawLineStyle`, `DrawingStyle`, `DrawingAnchorPoint`, `DrawingBarCoordinates`, `ChartDrawingData`, `DrawingTemplate`, `DrawingsStoreService`, `InMemoryDrawingsStoreService`).
- Added `DrawingBuilderStepStrategy` (`OnePoint`, `TwoPoint`, `ThreePoint`, `FixedPoint`, `MultiPoint` for path & freehand brush) + `DrawingStepStrategyRegistry` + `ChartDrawingBuilderController`.
- Added `ChartMagnetResolver` (`off`, `weak`, `strong`, and swing-pivot `liquidity` magnet snapping preserving raw drag coordinates).
- Added `DrawingHitTester` (device-aware hit radius, anchor handle priority, segment/ray/infinite line/rect/circle/triangle/parallel-channel/polyline geometry).
- Added `ChartDrawController` with undo/redo history, z-ordering (`bringToFront`, `sendToBack`), lock/hide toggles, duplicate, lock-preserving clear, JSON export/import, store integration, and `checkVisiblePagination`.
- Added isolated `CandleChartDrawingsOverlay` / `DrawingsRenderObject` layered between candles and crosshair, plus pure-`widgets.dart` `ChartDrawingToolbar`, `ChartDrawingShortcuts`, and `ChartDrawingStepBanner`.
- Integrated interactive drawing placement, anchor handle dragging, and body translation into `FintechCandleChart`.
- Expanded test suite to 34 passing unit and widget tests.

## 0.2.0 - Stage 2

- Added all 7 chart types via `CandleChartType` (`candle`, `hollowCandle`, `heikinAshi`, `renko`, `line`, `stepLine`, `area`), `CandleSeriesTransform` (Heikin-Ashi & Renko with 2-brick reversal + ATR auto-brick sizing), and `ChartSeriesPainter`.
- Added `ChartPointerListener` and sealed `ChartPointerEvent` hierarchy (down, move, up, cancel, hover, exit, wheel scroll, trackpad pan/zoom).
- Added `TwoFingerHoldGestureRecognizer` for touch-friendly crosshair activation without competing with single-finger pan or two-finger pinch zoom.
- Added `AxisDragZoomController` for Y-axis/X-axis drag-zooming, `ChartPanMode` constraints, and `FrictionSimulation`-backed inertial horizontal momentum scrolling.
- Added isolated `CrossHairOverlay` / `CrossHairRenderObject`, `CrossHairController` (`free` & `magnet` OHLC snapping), `CrosshairSyncController` (multi-chart driver-claimed sync), and `ChartInlineOhlc`.
- Expanded test suite to 28 passing unit and widget tests.

## 0.1.0 - Stage 1

- Initial `fintech_charts` package scaffold with strict Dart analyzer lints.
- Implemented `BufferList<T>`, `FrameSafeNotifier`, `ChartTextPainterCache`, and `ViewportDashedCanvas` (`drawDashedLineViewportAware`, `clipSegmentToRect`).
- Implemented `Candle`, `Timeframe`, `MarketHours`, `FintechChartTheme`, and `CandleChartConfig`.
- Implemented `CandlePixelGrid`, `ChartViewport`, `ChartCoordinateMapper`, and `AxisTickCalculator`.
- Implemented `CandleChartController`, `RenderBaseChart`, `RenderCandleChart`, and `FintechCandleChart`.
- Added unit and widget test suites covering buffers, coordinate math, pixel snapping, market-hours stepping, controller interactions, and widget gestures.
