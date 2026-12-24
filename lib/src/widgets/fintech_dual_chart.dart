import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../controllers/crosshair_controller.dart';
import '../controllers/viewport_link.dart';
import '../drawing/chart_draw_controller.dart';
import '../drawing/drawing_builder_controller.dart';
import '../indicators/indicator_controller.dart';
import '../models/chart_theme.dart';
import '../trading/trade_overlay_controller.dart';
import 'fintech_candle_chart.dart';
import 'fintech_multi_pane_chart.dart';

/// Arrangement of the two panes inside [FintechDualChart].
enum DualChartOrientation {
  /// Primary chart on the left, secondary chart on the right.
  sideBySide,

  /// Primary chart on top, secondary chart on the bottom.
  stacked,
}

/// Synchronization behavior between the two charts in [FintechDualChart].
enum DualChartSyncMode {
  /// Synchronizes crosshair timestamp/price only.
  crosshairOnly,

  /// Synchronizes crosshair AND right-edge timestamp / bar spacing viewport.
  fullViewport,
}

/// Dual synchronized chart layout supporting side-by-side multi-timeframe
/// analysis, correlated symbol comparison, and stacked/horizontal splits with
/// optional viewport scroll/zoom linking and shared crosshair tracking.
class FintechDualChart extends StatefulWidget {
  /// Creates a [FintechDualChart].
  const FintechDualChart({
    super.key,
    required this.primaryController,
    required this.secondaryController,
    this.primarySymbolLabel,
    this.secondarySymbolLabel,
    this.primaryIndicatorController,
    this.secondaryIndicatorController,
    this.primaryDrawController,
    this.secondaryDrawController,
    this.primaryDrawingBuilder,
    this.secondaryDrawingBuilder,
    this.primaryTradeController,
    this.secondaryTradeController,
    this.crosshairSyncController,
    this.theme,
    this.orientation = DualChartOrientation.sideBySide,
    this.syncMode = DualChartSyncMode.fullViewport,
    this.primaryFlex = 1,
    this.secondaryFlex = 1,
    this.dividerThickness = 2.0,
    this.showInlineOhlc = true,
  }) : assert(primaryFlex > 0),
       assert(secondaryFlex > 0);

  /// Primary pane chart controller.
  final CandleChartController primaryController;

  /// Secondary pane chart controller.
  final CandleChartController secondaryController;

  /// Optional primary symbol label.
  final String? primarySymbolLabel;

  /// Optional secondary symbol label.
  final String? secondarySymbolLabel;

  /// Optional primary pane indicators (renders [FintechMultiPaneChart] when set).
  final IndicatorController? primaryIndicatorController;

  /// Optional secondary pane indicators.
  final IndicatorController? secondaryIndicatorController;

  /// Optional primary pane drawings controller.
  final ChartDrawController? primaryDrawController;

  /// Optional secondary pane drawings controller.
  final ChartDrawController? secondaryDrawController;

  /// Optional primary drawing placement builder.
  final ChartDrawingBuilderController? primaryDrawingBuilder;

  /// Optional secondary drawing placement builder.
  final ChartDrawingBuilderController? secondaryDrawingBuilder;

  /// Optional primary trading overlay controller.
  final TradeOverlayController? primaryTradeController;

  /// Optional secondary trading overlay controller.
  final TradeOverlayController? secondaryTradeController;

  /// Optional shared crosshair sync controller (created internally if omitted).
  final CrosshairSyncController? crosshairSyncController;

  /// Theme tokens applied to both panes and divider.
  final FintechChartTheme? theme;

  /// Side-by-side or vertically stacked layout.
  final DualChartOrientation orientation;

  /// Crosshair-only or full viewport (time + bar spacing + crosshair) sync.
  final DualChartSyncMode syncMode;

  /// Flex proportion for primary pane.
  final int primaryFlex;

  /// Flex proportion for secondary pane.
  final int secondaryFlex;

  /// Thickness of divider strip between panes.
  final double dividerThickness;

  /// Whether inline OHLC header is enabled on both panes.
  final bool showInlineOhlc;

  @override
  State<FintechDualChart> createState() => _FintechDualChartState();
}

class _FintechDualChartState extends State<FintechDualChart> {
  CrosshairSyncController? _ownedSync;
  final ViewportLink _viewportLink = ViewportLink();

  CrosshairSyncController get _effectiveSync =>
      widget.crosshairSyncController ?? _ownedSync!;

  @override
  void initState() {
    super.initState();
    if (widget.crosshairSyncController == null) {
      _ownedSync = CrosshairSyncController();
    }
    _updateViewportLink();
  }

  @override
  void didUpdateWidget(covariant FintechDualChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.crosshairSyncController == null && _ownedSync == null) {
      _ownedSync = CrosshairSyncController();
    } else if (widget.crosshairSyncController != null && _ownedSync != null) {
      _ownedSync!.dispose();
      _ownedSync = null;
    }

    _updateViewportLink();
  }

  void _updateViewportLink() {
    _viewportLink.update(
      controllers: <CandleChartController>[
        widget.primaryController,
        widget.secondaryController,
      ],
      enabled: widget.syncMode == DualChartSyncMode.fullViewport,
      source: widget.primaryController,
    );
  }

  @override
  void dispose() {
    _viewportLink.dispose();
    _ownedSync?.dispose();
    super.dispose();
  }

  Widget _buildPane({
    required CandleChartController controller,
    required IndicatorController? indicatorController,
    required ChartDrawController? drawController,
    required ChartDrawingBuilderController? drawingBuilder,
    required TradeOverlayController? tradeController,
    required String? symbolLabel,
    required FintechChartTheme theme,
  }) {
    if (indicatorController != null) {
      return FintechMultiPaneChart(
        controller: controller,
        indicatorController: indicatorController,
        crosshairSyncController: _effectiveSync,
        drawController: drawController,
        drawingBuilderController: drawingBuilder,
        tradeOverlayController: tradeController,
        theme: theme,
        showInlineOhlc: widget.showInlineOhlc,
        symbolLabel: symbolLabel,
      );
    }
    return FintechCandleChart(
      controller: controller,
      crosshairSyncController: _effectiveSync,
      drawController: drawController,
      drawingBuilderController: drawingBuilder,
      tradeOverlayController: tradeController,
      theme: theme,
      showInlineOhlc: widget.showInlineOhlc,
      symbolLabel: symbolLabel,
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveTheme = widget.theme ?? FintechChartTheme.dark();

    final primaryPane = Expanded(
      flex: widget.primaryFlex,
      child: _buildPane(
        controller: widget.primaryController,
        indicatorController: widget.primaryIndicatorController,
        drawController: widget.primaryDrawController,
        drawingBuilder: widget.primaryDrawingBuilder,
        tradeController: widget.primaryTradeController,
        symbolLabel: widget.primarySymbolLabel,
        theme: effectiveTheme,
      ),
    );

    final secondaryPane = Expanded(
      flex: widget.secondaryFlex,
      child: _buildPane(
        controller: widget.secondaryController,
        indicatorController: widget.secondaryIndicatorController,
        drawController: widget.secondaryDrawController,
        drawingBuilder: widget.secondaryDrawingBuilder,
        tradeController: widget.secondaryTradeController,
        symbolLabel: widget.secondarySymbolLabel,
        theme: effectiveTheme,
      ),
    );

    final isHorizontal = widget.orientation == DualChartOrientation.sideBySide;
    final divider = Container(
      width: isHorizontal ? widget.dividerThickness : null,
      height: isHorizontal ? null : widget.dividerThickness,
      color: effectiveTheme.axisBorderColor,
    );

    // One Flex for both, so the panes keep their state when it flips.
    return Flex(
      direction: isHorizontal ? Axis.horizontal : Axis.vertical,
      children: <Widget>[primaryPane, divider, secondaryPane],
    );
  }
}
