# Architecture & Stage Roadmap

## Core Design Principles

1. **Layered `RenderBox` Architecture (No Widget Rebuilds on Frame Ticks)**
   - `RenderBaseChart` attaches directly to `CandleChartController` inside `attach(PipelineOwner)` and marks only paint dirty (`markNeedsPaint()`).
   - Downstream layers (Crosshair in Stage 2, Drawings in Stage 3, Trade Overlays in Stage 6) consume `CandleChartRenderDetails` (`plotRect`, `viewport`, `mapper`, `pixelLayout`) so moving a crosshair or dragging a drawing handle never invalidates the candle layer.

2. **Right-Anchored Fractional Bar Index Coordinate System**
   - `ChartViewport.rightBarIndex` tracks the fractional candle slot aligned with `plotRect.right`.
   - Values `> candles.length - 1` naturally represent future right-side whitespace, so appending live candles can optionally stay pinned without shifting history.
   - `xForBarIndex(i)` and `barIndexForX(x)` are exact inverses; `yForPrice(p)` and `priceForY(y)` support both linear and logarithmic scales.

3. **Session-Aware Time Mapping (`MarketHours`)**
   - Within loaded candles, `ChartCoordinateMapper.xOffsetByTime` performs $O(\log N)$ binary search + linear interpolation.
   - Outside `[candles.first, candles.last]`, `MarketHours` skips closed overnight/weekend windows when projecting timestamps into past or future bars.

4. **Physical Pixel Snapping (`CandlePixelGrid`)**
   - Candle widths, gaps, and wick stroke widths are computed in physical pixels (`devicePixelRatio`) and rounded back to logical coordinates, preventing sub-pixel blur during continuous pan/zoom.

5. **Allocation & Scheduler Discipline**
   - `BufferList<T>` + `UnmodifiableListView`: Ring buffer supporting $O(1)$ live tail updates and zero-copy display reads (`_candlesView`), plus `O(1)` incremental Heikin-Ashi tail updates.
   - `FrameSafeNotifier`: Fires synchronously during `transientCallbacks` (for 0-frame-lag Ticker animations), defers/coalesces during `persistentCallbacks` / `midFrameMicrotasks`, and offers `notifyListenersCoalesced()` (`enqueueLiveCandle`) for coalescing bursts of 1,000+ ticks/sec to 1 render per display frame.
   - `ChartTextPainterCache` + `RepaintBoundary` layer isolation: Each chart canvas layer sits in its own `RepaintBoundary` so hover crosshair, drawing handles, indicators, and OHLC bar updates never re-rasterize unchanged layers; off-screen bounded drawings and VWAP paths are culled and cached.
   - `ViewportDashedCanvas`: Liang-Barsky clipping (`clipSegmentToRect`) before dash stepping.

---

## 8-Stage Implementation Plan

| Stage | Scope | Status |
| --- | --- | --- |
| **Stage 1** | Core `RenderCandleChart`, `BufferList`, `FrameSafeNotifier`, `CandlePixelGrid`, `ChartCoordinateMapper`, `MarketHours`, `AxisTickCalculator`, `FintechCandleChart` | **Completed & Verified** |
| **Stage 2** | All 7 chart types (Candle, Hollow, Heikin-Ashi, Renko, Line, Step Line, Area), `ChartPointerListener`, `TwoFingerHoldGestureRecognizer`, inertial momentum scroll, X/Y `AxisDragZoomController`, isolated `CrossHairRenderObject` + `CrosshairSyncController` + `ChartInlineOhlc` | **Completed & Verified** |
| **Stage 3** | Drawing engine core: `ChartDrawController`, `DrawingBarCoordinates`, `DrawingBuilderStepStrategy` (1/2/3/Fixed/Multi-point), hit-testing, draggable anchor handles, `ChartMagnetMode` (Weak/Strong/Liquidity), pure-Widgets toolbar + shortcuts, z-order, lock/hide, templates, JSON persistence, pagination check | **Completed & Verified** |
| **Stage 4** | Complete 37-tool drawing suite (specialized painters & math: Fib levels/extensions, Gann Box/Fan/Square, 5 Elliot Waves with degree labels, Measure/Ranges stats cards, Long/Short R:R shaded zones, Anchored VWAP + SD bands, Trendline stats & extend modes, `DrawingSettingsPanel`) | **Completed & Verified** |
| **Stage 5** | Resizable multi-pane sub-charts (`FintechMultiPaneChart`, `SubChartIndicatorPane`, `IndicatorResizer`), 25-indicator $O(N)$ calculation engine (`IndicatorCalculator`, `IndicatorController`), `MainChartIndicatorsOverlay`, pure-`widgets.dart` `IndicatorSelectorPanel` & `ActiveIndicatorsPanel` | **Completed & Verified** |
| **Stage 6** | Interactive Order, Position, SL/TP & Basket Leg markers, Execution history grouping + detail card (`TradeExecutionDetailsCard`), and Price Alert lines (`TradeOverlayController`, `TradeOverlaysLayer`) | **Completed & Verified** |
| **Stage 7** | Trays (`ChartTopTray`, `ChartBottomTray`), custom timeframes (`Timeframe.tryParse`, `CandleResampler`), canvas settings (`CanvasSettingsPanel`, `FintechChartTheme.copyWith`, `CandleChartConfig.copyWith`), background watermark, dual synchronized charts (`FintechDualChart`), and offscreen PNG snapshot export (`ChartSnapshotExporter`) | **Completed & Verified** |
| **Stage 8** | Custom scripting DSL (`ScriptLexer`, `ScriptParser`, `ScriptEngine`, `ScriptController`, `plot`/`hline`/`fill`/`strategy.*`, `BacktestReport`, `ScriptEditorPanel`, `BacktestReportCard`) | **Completed & Verified** |
