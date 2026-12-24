import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../controllers/compare_symbol_controller.dart';
import '../controllers/crosshair_controller.dart';
import '../controllers/viewport_link.dart';
import '../drawing/chart_draw_controller.dart';
import '../drawing/drawing_builder_controller.dart';
import '../indicators/indicator_controller.dart';
import '../models/chart_theme.dart';
import '../trading/trade_overlay_controller.dart';
import 'fintech_candle_chart.dart';
import 'fintech_multi_pane_chart.dart';

/// Supported grid layout presets covering 1 to 8 synchronized chart panes.
enum ChartGridPreset {
  single1(1, 1),
  cols2(1, 2),
  rows2(2, 1),
  grid3(2, 2),
  grid4(2, 2),
  grid6(2, 3),
  grid8(2, 4);

  const ChartGridPreset(this.rows, this.columns);

  /// Row count in the grid.
  final int rows;

  /// Column count per row.
  final int columns;
}

/// Configuration for a single chart pane inside [FintechMultiChartGrid].
class ChartGridPaneData {
  /// Creates a [ChartGridPaneData].
  const ChartGridPaneData({
    required this.id,
    required this.controller,
    this.symbolLabel,
    this.indicatorController,
    this.drawController,
    this.drawingBuilderController,
    this.tradeOverlayController,
    this.onQuickOrderRequested,
    this.compareController,
    this.crossHairController,
    this.enableTapAndTrade = false,
    this.onCreateAlertAtPrice,
  });

  /// Unique pane ID.
  final String id;

  /// Primary controller for this pane.
  final CandleChartController controller;

  /// Optional symbol tag shown in the pane header/OHLC.
  final String? symbolLabel;

  /// Optional indicators controller (spawns [FintechMultiPaneChart] when set).
  final IndicatorController? indicatorController;

  /// Optional drawings controller.
  final ChartDrawController? drawController;

  /// Optional drawing builder controller.
  final ChartDrawingBuilderController? drawingBuilderController;

  /// Optional trading overlays controller.
  final TradeOverlayController? tradeOverlayController;

  /// Optional Tap & Trade callback.
  final QuickOrderRequestCallback? onQuickOrderRequested;

  /// Optional comparison overlays.
  final CompareSymbolController? compareController;

  /// Optional crosshair controller, to read this pane's crosshair.
  final CrossHairController? crossHairController;

  /// Whether tapping the chart requests an order.
  final bool enableTapAndTrade;

  /// Optional callback to create an alert at a price.
  final ValueChanged<double>? onCreateAlertAtPrice;
}

/// Multi-chart synchronized workspace supporting 1–8 charts (e.g. split/grid
/// multi-chart grid), active pane highlight, maximize/restore (`⤢`), shared
/// crosshair tracking, and optional timestamp/bar-spacing synchronization.
class FintechMultiChartGrid extends StatefulWidget {
  /// Creates a [FintechMultiChartGrid].
  const FintechMultiChartGrid({
    super.key,
    required this.panes,
    this.preset = ChartGridPreset.grid4,
    this.activePaneId,
    this.onActivePaneChanged,
    this.crosshairSyncController,
    this.syncCrosshair = true,
    this.syncViewport = false,
    this.theme,
    this.showMaximizeButton = true,
    this.showInlineOhlc = true,
    this.showDrawingStepBanner = true,
  });

  /// Ordered pane definitions (takes as many panes as fit the [preset] or
  /// available list).
  final List<ChartGridPaneData> panes;

  /// Target grid layout preset (1–8 panes).
  final ChartGridPreset preset;

  /// Currently focused pane ID, if controlled externally.
  final String? activePaneId;

  /// Notified when the user taps a pane to focus it.
  final ValueChanged<String>? onActivePaneChanged;

  /// Optional external shared crosshair sync coordinator.
  final CrosshairSyncController? crosshairSyncController;

  /// Whether crosshair positions synchronize across all panes.
  final bool syncCrosshair;

  /// Whether horizontal zoom & right-edge date synchronize across panes. Turning
  /// this on aligns every pane to the active one.
  final bool syncViewport;

  /// Theme applied to all panes and borders.
  final FintechChartTheme? theme;

  /// Whether to render a maximize/restore toggle badge in each pane corner.
  final bool showMaximizeButton;

  /// Whether inline OHLC header is enabled inside each pane.
  final bool showInlineOhlc;

  /// Whether each pane explains the next step while drawing.
  final bool showDrawingStepBanner;

  @override
  State<FintechMultiChartGrid> createState() => _FintechMultiChartGridState();
}

class _FintechMultiChartGridState extends State<FintechMultiChartGrid> {
  CrosshairSyncController? _ownedSync;
  String? _localActiveId;
  String? _maximizedPaneId;
  final ViewportLink _viewportLink = ViewportLink();

  CrosshairSyncController? get _effectiveSync => widget.syncCrosshair
      ? (widget.crosshairSyncController ?? _ownedSync)
      : null;

  @override
  void initState() {
    super.initState();
    if (widget.crosshairSyncController == null) {
      _ownedSync = CrosshairSyncController();
    }
    if (widget.panes.isNotEmpty) {
      _localActiveId = widget.panes.first.id;
    }
    _updateViewportLink();
  }

  @override
  void didUpdateWidget(covariant FintechMultiChartGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.crosshairSyncController == null && _ownedSync == null) {
      _ownedSync = CrosshairSyncController();
    } else if (widget.crosshairSyncController != null && _ownedSync != null) {
      _ownedSync!.dispose();
      _ownedSync = null;
    }
    _updateViewportLink();
  }

  @override
  void dispose() {
    _viewportLink.dispose();
    _ownedSync?.dispose();
    super.dispose();
  }

  void _updateViewportLink() {
    final activeId = widget.activePaneId ?? _localActiveId;
    CandleChartController? source;
    for (final pane in widget.panes) {
      if (source == null || pane.id == activeId) source = pane.controller;
    }
    _viewportLink.update(
      controllers: widget.panes.map((ChartGridPaneData p) => p.controller),
      enabled: widget.syncViewport,
      source: source,
    );
  }

  Widget _buildPaneCell(
    ChartGridPaneData pane,
    FintechChartTheme effectiveTheme,
  ) {
    final activeId = widget.activePaneId ?? _localActiveId;
    final isActive = pane.id == activeId;
    final isMax = _maximizedPaneId == pane.id;

    final showMaximize = widget.showMaximizeButton && widget.panes.length > 1;
    // Ends the text before the maximize button.
    final ohlcPadding = EdgeInsets.fromLTRB(10, 8, showMaximize ? 42 : 8, 0);

    final chart = pane.indicatorController != null
        ? FintechMultiPaneChart(
            controller: pane.controller,
            indicatorController: pane.indicatorController!,
            crosshairSyncController: _effectiveSync,
            drawController: pane.drawController,
            drawingBuilderController: pane.drawingBuilderController,
            tradeOverlayController: pane.tradeOverlayController,
            onQuickOrderRequested: pane.onQuickOrderRequested,
            compareController: pane.compareController,
            crossHairController: pane.crossHairController,
            enableTapAndTrade: pane.enableTapAndTrade,
            onCreateAlertAtPrice: pane.onCreateAlertAtPrice,
            showDrawingStepBanner: widget.showDrawingStepBanner,
            theme: effectiveTheme,
            showInlineOhlc: widget.showInlineOhlc,
            inlineOhlcPadding: ohlcPadding,
            symbolLabel: pane.symbolLabel,
          )
        : FintechCandleChart(
            controller: pane.controller,
            crosshairSyncController: _effectiveSync,
            drawController: pane.drawController,
            drawingBuilderController: pane.drawingBuilderController,
            tradeOverlayController: pane.tradeOverlayController,
            onQuickOrderRequested: pane.onQuickOrderRequested,
            compareController: pane.compareController,
            crossHairController: pane.crossHairController,
            enableTapAndTrade: pane.enableTapAndTrade,
            onCreateAlertAtPrice: pane.onCreateAlertAtPrice,
            showDrawingStepBanner: widget.showDrawingStepBanner,
            theme: effectiveTheme,
            showInlineOhlc: widget.showInlineOhlc,
            inlineOhlcPadding: ohlcPadding,
            symbolLabel: pane.symbolLabel,
          );

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (_localActiveId != pane.id) {
          setState(() => _localActiveId = pane.id);
        }
        widget.onActivePaneChanged?.call(pane.id);
      },
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(
            color: isActive
                ? effectiveTheme.ltpLineColor
                : effectiveTheme.axisBorderColor,
            width: isActive ? 1.5 : 0.75,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            chart,
            if (showMaximize)
              Positioned(
                top: 6,
                right: pane.controller.config.yAxisWidth + 6,
                child: GestureDetector(
                  key: ValueKey<String>('grid_max_${pane.id}'),
                  onTap: () {
                    setState(() {
                      _maximizedPaneId = isMax ? null : pane.id;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: effectiveTheme.surfaceBackgroundColor,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: effectiveTheme.axisBorderColor),
                    ),
                    child: Text(
                      isMax ? '⤡' : '⤢',
                      style: TextStyle(
                        color: effectiveTheme.surfaceTextColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.panes.isEmpty) return const SizedBox.shrink();
    final effectiveTheme = widget.theme ?? FintechChartTheme.dark();

    if (_maximizedPaneId != null) {
      final match = widget.panes.where((p) => p.id == _maximizedPaneId);
      if (match.isNotEmpty) {
        return _buildPaneCell(match.first, effectiveTheme);
      }
    }

    final targetMax = switch (widget.preset) {
      ChartGridPreset.single1 => 1,
      ChartGridPreset.cols2 || ChartGridPreset.rows2 => 2,
      ChartGridPreset.grid3 => 3,
      ChartGridPreset.grid4 => 4,
      ChartGridPreset.grid6 => 6,
      ChartGridPreset.grid8 => 8,
    };
    final visibleCount = math.min(widget.panes.length, targetMax);
    final rows = widget.preset.rows;
    final cols = widget.preset.columns;

    var cursor = 0;
    return Column(
      children: <Widget>[
        for (var r = 0; r < rows; r++)
          if (cursor < visibleCount)
            Expanded(
              child: Row(
                children: <Widget>[
                  for (var c = 0; c < cols; c++)
                    if (cursor < visibleCount)
                      Expanded(
                        child: _buildPaneCell(
                          widget.panes[cursor++],
                          effectiveTheme,
                        ),
                      ),
                ],
              ),
            ),
      ],
    );
  }
}
