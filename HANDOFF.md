# Session Handoff — `fintech_charts`

**Last Updated**: 2026-12-14  
**Current Stage**: Public Package Release `v1.0.0` (WebSocket/Tick Streams, Custom Overlays & Placement API, Full TradingView Parity)  
**Package Path**: `d:\oru_lib_app-stable_flutter_UI\fintech-charts`  
**Package Name**: `fintech_charts` (pure Flutter SDK dependency; zero external runtime packages; pure `widgets.dart` UI without Material dependency)

---

## 1. Environment & Verification Commands

- **Toolchain verified**: Flutter `3.50.0` (stable), Dart `3.14.0` (Windows x64).
- **Important environment note**: In shells where `http_proxy` / `https_proxy` points to a local proxy without `NO_PROXY`, `flutter test` IPC WebSockets to `127.0.0.1` require `NO_PROXY=127.0.0.1,localhost`. Also pass `--no-pub` when running offline.
- **Verified commands run after final edit**:
  ```powershell
  $env:NO_PROXY = '127.0.0.1,localhost'
  $env:no_proxy = '127.0.0.1,localhost'
  cd d:\oru_lib_app-stable_flutter_UI\fintech-charts
  flutter analyze --no-pub   # Passed: No issues found!
  flutter test --no-pub      # Passed: 98/98 tests passed!

  cd d:\oru_lib_app-stable_flutter_UI\fintech-charts\example
  flutter analyze --no-pub   # Passed: No issues found!
  flutter test --no-pub      # Passed: 4/4 widget tests passed!
  flutter build web --no-pub # Passed: Built build\web (Wasm dry run succeeded)
  ```

---

## 2. Complete Package Inventory (Stages 1–8)

### Public Entry & Docs
- `lib/fintech_charts.dart` — Barrel export for all public Stage 1–8 APIs.
- `pubspec.yaml`, `analysis_options.yaml`, `README.md`, `ARCHITECTURE.md`, `CHANGELOG.md`, `HANDOFF.md`.

### Utilities (`lib/src/utils/`)
- `buffer_list.dart`, `frame_safe_notifier.dart`, `text_painter_cache.dart`, `canvas_wrapper.dart`.

### Models (`lib/src/models/`)
- `candle.dart` (incl. `Timeframe.standardPresets`, `Timeframe.tryParse`), `chart_type.dart`, `chart_theme.dart` (`FintechChartTheme.copyWith`, `CandleChartConfig.copyWith`, watermark & grid controls).

### Core Engine & Controllers (`lib/src/core/`, `lib/src/controllers/`)
- `candle_pixel_grid.dart`, `candle_resampler.dart` (`CandleResampler.resample`), `chart_coordinates.dart`, `axis_calculator.dart`.
- `candle_chart_controller.dart` (`setViewportPosition`, `scrollToLatest`), `axis_drag_zoom_controller.dart`, `crosshair_controller.dart`.

### Drawing Engine (`lib/src/drawing/`)
- `drawing_types.dart`, `drawing_models.dart`, `step_strategy.dart`, `magnet_resolver.dart`, `drawing_hit_tester.dart`, `chart_draw_controller.dart`, `drawing_builder_controller.dart`.
- `math/drawing_math.dart`.
- `painters/drawing_paint_utils.dart`, `line_and_channel_painter.dart`, `fib_and_gann_painter.dart`, `elliot_wave_painter.dart`, `shapes_and_annotations_painter.dart`, `range_position_vwap_painter.dart`.

### Indicators Engine (`lib/src/indicators/`)
- `indicator_models.dart`, `indicator_calculator.dart`, `indicator_controller.dart` (built-ins + custom script `setCustomOutput` / `removeCustomOutput`).

### Trading Overlays (`lib/src/trading/`)
- `trade_models.dart`, `trade_overlay_controller.dart`.

### Custom Scripting DSL & Backtesting (`lib/src/scripting/`)
- `script_ast.dart` (`ScriptCompileException`, `ScriptLexer`, `ScriptParser`, AST nodes).
- `backtest_models.dart` (`BacktestTrade`, `BacktestReport`, `ScriptExecutionResult`).
- `script_engine.dart` (`ScriptEngine.run` / `executeProgram` with bar-by-bar TA evaluation & strategy simulator).
- `script_controller.dart` (`ScriptController`, `ScriptPreset`).

### Rendering & Snapshot Export (`lib/src/rendering/`)
- `render_base_chart.dart`, `series_painters.dart`, `render_candle_chart.dart` (watermark + `paintCanvas`).
- `chart_snapshot_exporter.dart` (`ChartSnapshotExporter.captureBoundaryPng`, `renderOffscreenPng`).
- `render_indicators.dart`, `render_trade_overlays.dart`, `render_drawings.dart` (`paintSingleDrawing`), `render_crosshair.dart`.

### Pure-`widgets.dart` UI Components (`lib/src/widgets/`)
- `chart_pointer_listener.dart`, `two_finger_hold_gesture_recognizer.dart`, `chart_inline_ohlc.dart`.
- `chart_trays.dart` (`ChartTopTray`, `ChartBottomTray`), `canvas_settings_panel.dart` (`CanvasSettingsPanel`).
- `drawing_toolbar.dart`, `drawing_settings_panel.dart`.
- `trade_execution_details_card.dart`.
- `script_editor_panel.dart` (`ScriptEditorPanel`, `BacktestReportCard`).
- `indicator_resizer.dart`, `indicator_legend_overlay.dart`, `indicator_panels.dart`, `fintech_multi_pane_chart.dart`, `fintech_dual_chart.dart`, `fintech_chart_grid.dart` (`FintechMultiChartGrid` 1–8 panes), `fintech_candle_chart.dart` (cursors, hover pill, context menus, legend overlay).

### Interactive Chrome / Desktop Sample App (`example/`)
- `example/pubspec.yaml`, `example/lib/main.dart` (`FintechChartsDemoApp` — pure `widgets.dart` trading terminal with `1-Pane`/`2-Split`/`4-Grid` layouts, `10/100/500 Hz` coalesced tick streamer, fault injection, `NIFTY50 Option Chain` hover `[📊]`/`[☆]` symbol switch, Tap & Trade, DSL Script IDE + backtest report, offscreen PNG snapshot preview, Dark/Light themes, and full drawing shortcuts).
- `example/test/widget_test.dart` — End-to-end widget verification covering render, Option Chain hover graph launch (`94.50` -> `NIFTY 15 Dec 25850 Put`), layout switching, and fault injection.

### Tests (`test/`)
- `test/buffer_and_utils_test.dart`
- `test/coordinates_and_pixel_grid_test.dart`
- `test/fintech_charts_test.dart`
- `test/chart_types_and_transforms_test.dart`
- `test/gestures_and_crosshair_test.dart`
- `test/drawing_engine_core_test.dart`
- `test/all_37_drawing_tools_test.dart`
- `test/indicators_and_multi_pane_test.dart`
- `test/trading_overlays_test.dart`
- `test/stage7_trays_dual_snapshot_test.dart`
- `test/stage8_scripting_backtest_test.dart`
- `test/stress_and_fault_tolerance_test.dart`
- `test/terminal_parity_test.dart`
- `test/tradingview_parity_test.dart`
- `test/package_customization_and_streaming_test.dart`
- `test/performance_and_broker_execution_test.dart`

---

## 3. Architectural Invariants (Do Not Break)

1. **Zero external runtime dependencies / pure `widgets.dart`**: Everything inside `lib/` depends strictly on Flutter SDK (`foundation`, `painting`, `rendering`, `gestures`, `widgets`)—no `material.dart` or third-party packages.
2. **No widget rebuilds on pan/zoom/tick/crosshair/drawing/trade drag**: High-frequency updates flow through `ChangeNotifier` -> `RenderBox.markNeedsPaint()`. Each major overlay (`_CandleChartLeaf`, indicators, trade overlays, drawings, crosshair, `ChartInlineOhlc`) is wrapped in a `RepaintBoundary`, and `ChartInlineOhlc` skips `setState` unless the displayed candle actually changes.
3. **Fault tolerance & high-frequency ingestion**: Use `enqueueLiveCandle` / `appendLiveCandlesBatch` for ultra-high-frequency streams (coalesced to 1 frame repaint via `notifyListenersCoalesced()` with zero-copy `UnmodifiableListView`), while invalid (`NaN`/`Infinity`/negative) ticks are dropped and out-of-order timestamps merge in sorted order.
4. **Shared offscreen & live render paths**: `ChartSnapshotExporter.renderOffscreenPng` calls `RenderCandleChart.paintCanvas`, `IndicatorSeriesRenderer.paint`, and `DrawingsRenderObject.paintSingleDrawing` directly.
5. **Loop-free dual-chart sync**: `FintechDualChart` guards viewport propagation with `_applyingViewportSync` and aligns across differing timeframes via `ChartCoordinateMapper.timeByXOffset` / `xOffsetByTime`.
6. **Unified script rendering**: Custom DSL outputs feed directly into `IndicatorController.setCustomOutput(...)` (for overlays & sub-panes) and `TradeOverlayController.setExecutions(...)` (for strategy buy/sell fills).

---

## 4. Recent Performance & Demo Terminal Upgrades

- **Volatile Market GPU Cache & Draw-Call Batching**:
  - `RenderCandleChart` separates historical candle and volume `ui.Picture` layers and reuses them across volatile linear Y-range swings (`0.65x`–`1.55x`) and volume spikes (`0.25x`–`4.0x`) via GPU canvas `translate` + `scale` transforms, with single-pass visible extrema scanning (`_computeVisibleStats`) and dedicated non-evicting LTP/countdown `TextPainter` slots.
  - `ChartSeriesPainter` batches candle wicks/bodies, OHLC bars, and columns into 2–4 `Path` draw calls instead of per-bar `drawLine`/`drawRect` calls.
  - `IndicatorSeriesRenderer` adds sub-pixel min/max decimation for lines/dots/histograms and 2-`Path` batching for crossing Ichimoku clouds.
  - `SubChartIndicatorPane`, `DrawingsRenderObject`, `TradeOverlaysRenderObject`, `FintechCandleChart` (`_isEmptyNotifier`), and `FrameSafeNotifier.notifyListenersCoalesced()` (`scheduleFrameCallback`) avoid redundant widget rebuilds and idle overlay invalidations.
- **Example Terminal (`example/lib/main.dart`)**:
  - Eliminated root 50 Hz `setState(() {})` in `_setStreamRate` using `_niftySpotNotifier` and `_tickCountNotifier`.
  - Fixed range presets (`1D`, `5D`, `1M`, `3M`, `1Y`, `5Y`, `All`) to recompute header change/percentage via `_computeRangeStats` and preserved streamed ticks across timeframe switches via `_sourceCandlesBySymbol`.

## 5. Next Recommended Step

- Launch interactive development directly on Chrome (`cd example && flutter run -d chrome --no-pub`) or run on Windows Desktop (`flutter run -d windows --no-pub`) to continue extending domain-specific broker order APIs or additional custom indicators/scripts.
