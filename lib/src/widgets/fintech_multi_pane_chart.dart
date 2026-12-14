import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../controllers/compare_symbol_controller.dart';
import '../controllers/crosshair_controller.dart';
import '../drawing/chart_draw_controller.dart';
import '../drawing/drawing_builder_controller.dart';
import '../indicators/indicator_controller.dart';
import '../models/chart_theme.dart';
import '../rendering/render_candle_chart.dart';
import '../rendering/render_indicators.dart';
import '../trading/trade_overlay_controller.dart';
import 'fintech_candle_chart.dart';
import 'indicator_resizer.dart';

/// Multi-pane chart layout combining [FintechCandleChart] (main price pane +
/// overlay indicators) with vertically resizable [SubChartIndicatorPane]s synced
/// on X scroll/zoom and crosshair.
class FintechMultiPaneChart extends StatefulWidget {
  /// Creates a [FintechMultiPaneChart].
  const FintechMultiPaneChart({
    super.key,
    required this.controller,
    required this.indicatorController,
    this.crossHairController,
    this.crosshairSyncController,
    this.drawController,
    this.drawingBuilderController,
    this.tradeOverlayController,
    this.compareController,
    this.onQuickOrderRequested,
    this.enableTapAndTrade = false,
    this.showCrosshair = true,
    this.showCrosshairQuickOrderButton = true,
    this.showFloatingNavPill = true,
    this.showContextMenu = true,
    this.showIndicatorLegend = true,
    this.enableGestures = true,
    this.enableWheelZoom = true,
    this.enablePinchZoom = true,
    this.enableAxisDragZoom = true,
    this.enableDoubleTapReset = true,
    this.twoFingerHoldDuration = const Duration(milliseconds: 250),
    this.theme,
    this.onRenderDetails,
    this.showInlineOhlc = true,
    this.showDrawingStepBanner = true,
    this.showExecutionDetailsCard = true,
    this.symbolLabel,
    this.onOpenChartSettings,
    this.onOpenIndicators,
    this.onCreateAlertAtPrice,
    this.inlineOhlcAlignment = Alignment.topLeft,
    this.inlineOhlcPadding = const EdgeInsets.fromLTRB(10, 8, 8, 0),
    this.legendAlignment = Alignment.topLeft,
    this.legendPadding,
    this.navPillAlignment = Alignment.bottomCenter,
    this.navPillPadding = const EdgeInsets.only(bottom: 10),
    this.drawingStepBannerAlignment = Alignment.topCenter,
    this.drawingStepBannerPadding = const EdgeInsets.only(top: 10),
    this.executionCardAlignment = Alignment.bottomRight,
    this.executionCardPadding = const EdgeInsets.only(right: 10, bottom: 10),
    this.inlineOhlcBuilder,
    this.overlayBuilder,
    this.emptyStateBuilder,
    this.extraContextMenuItems,
    this.resizerColor,
  });

  /// Main candlestick controller.
  final CandleChartController controller;

  /// Technical indicator controller driving overlays and sub-charts.
  final IndicatorController indicatorController;

  /// Optional main-pane crosshair controller.
  final CrossHairController? crossHairController;

  /// Optional crosshair sync controller shared across main and sub-chart panes.
  final CrosshairSyncController? crosshairSyncController;

  /// Optional persisted drawings controller.
  final ChartDrawController? drawController;

  /// Optional drawing builder controller.
  final ChartDrawingBuilderController? drawingBuilderController;

  /// Optional trading overlay controller forwarded to the main pane.
  final TradeOverlayController? tradeOverlayController;

  /// Optional comparison symbol overlay controller.
  final CompareSymbolController? compareController;

  /// Optional Tap-and-Trade callback forwarded to [FintechCandleChart].
  final QuickOrderRequestCallback? onQuickOrderRequested;

  /// Whether direct plot tapping fires [onQuickOrderRequested].
  final bool enableTapAndTrade;

  /// Forwarded to [FintechCandleChart.showCrosshair].
  final bool showCrosshair;

  /// Forwarded to [FintechCandleChart.showCrosshairQuickOrderButton].
  final bool showCrosshairQuickOrderButton;

  /// Forwarded to [FintechCandleChart.showFloatingNavPill].
  final bool showFloatingNavPill;

  /// Forwarded to [FintechCandleChart.showContextMenu].
  final bool showContextMenu;

  /// Forwarded to [FintechCandleChart.showIndicatorLegend].
  final bool showIndicatorLegend;

  /// Forwarded to [FintechCandleChart.enableGestures].
  final bool enableGestures;

  /// Forwarded to [FintechCandleChart.enableWheelZoom].
  final bool enableWheelZoom;

  /// Forwarded to [FintechCandleChart.enablePinchZoom].
  final bool enablePinchZoom;

  /// Forwarded to [FintechCandleChart.enableAxisDragZoom].
  final bool enableAxisDragZoom;

  /// Forwarded to [FintechCandleChart.enableDoubleTapReset].
  final bool enableDoubleTapReset;

  /// Forwarded to [FintechCandleChart.twoFingerHoldDuration].
  final Duration twoFingerHoldDuration;

  /// Visual theme tokens.
  final FintechChartTheme? theme;

  /// Optional callback notified on main-chart paints.
  final CandleRenderDetailsCallback? onRenderDetails;

  /// Whether to show the OHLC header on the main pane.
  final bool showInlineOhlc;

  /// Whether to show the multi-step drawing placement banner on the main pane.
  final bool showDrawingStepBanner;

  /// Optional callback forwarded to context menu -> `Chart Settings`.
  final VoidCallback? onOpenChartSettings;

  /// Optional callback forwarded to context menu -> `Indicators`.
  final VoidCallback? onOpenIndicators;

  /// Optional callback forwarded to Crosshair `+` -> `Create Alert`.
  final ValueChanged<double>? onCreateAlertAtPrice;

  /// Whether to show the execution details card on the main pane when an
  /// execution cluster is selected.
  final bool showExecutionDetailsCard;

  /// Optional symbol prefix in the OHLC header.
  final String? symbolLabel;

  /// Alignment of inline OHLC inside the main pane plot.
  final AlignmentGeometry inlineOhlcAlignment;

  /// Padding around inline OHLC inside the main pane plot.
  final EdgeInsetsGeometry inlineOhlcPadding;

  /// Alignment of [IndicatorLegendOverlay] inside the main pane plot.
  final AlignmentGeometry legendAlignment;

  /// Optional padding around [IndicatorLegendOverlay].
  final EdgeInsetsGeometry? legendPadding;

  /// Alignment of the floating nav pill inside the main pane plot.
  final AlignmentGeometry navPillAlignment;

  /// Padding around the floating nav pill.
  final EdgeInsetsGeometry navPillPadding;

  /// Alignment of [ChartDrawingStepBanner].
  final AlignmentGeometry drawingStepBannerAlignment;

  /// Padding around [ChartDrawingStepBanner].
  final EdgeInsetsGeometry drawingStepBannerPadding;

  /// Alignment of [TradeExecutionDetailsCard].
  final AlignmentGeometry executionCardAlignment;

  /// Padding around [TradeExecutionDetailsCard].
  final EdgeInsetsGeometry executionCardPadding;

  /// Optional custom OHLC builder forwarded to [FintechCandleChart].
  final ChartInlineOhlcBuilder? inlineOhlcBuilder;

  /// Optional custom overlay builder forwarded to [FintechCandleChart].
  final FintechChartOverlayBuilder? overlayBuilder;

  /// Optional empty state builder forwarded to [FintechCandleChart].
  final WidgetBuilder? emptyStateBuilder;

  /// Optional extra right-click menu items forwarded to [FintechCandleChart].
  final ChartContextMenuItemsBuilder? extraContextMenuItems;

  /// Optional divider/resizer color between stacked panes (defaults to
  /// `theme.axisBorderColor`).
  final Color? resizerColor;

  @override
  State<FintechMultiPaneChart> createState() => _FintechMultiPaneChartState();
}

class _FintechMultiPaneChartState extends State<FintechMultiPaneChart> {
  CrosshairSyncController? _ownedSync;

  CrosshairSyncController get _effectiveSync =>
      widget.crosshairSyncController ?? _ownedSync!;

  @override
  void initState() {
    super.initState();
    if (widget.crosshairSyncController == null) {
      _ownedSync = CrosshairSyncController();
    }
  }

  @override
  void didUpdateWidget(covariant FintechMultiPaneChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.crosshairSyncController == null && _ownedSync == null) {
      _ownedSync = CrosshairSyncController();
    } else if (widget.crosshairSyncController != null && _ownedSync != null) {
      _ownedSync!.dispose();
      _ownedSync = null;
    }
  }

  @override
  void dispose() {
    _ownedSync?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveTheme = widget.theme ?? FintechChartTheme.dark();

    return ListenableBuilder(
      listenable: widget.indicatorController,
      builder: (BuildContext context, _) {
        final subConfigs = widget.indicatorController.subChartConfigs;

        return Column(
          children: <Widget>[
            Expanded(
              child: FintechCandleChart(
                controller: widget.controller,
                crossHairController: widget.crossHairController,
                crosshairSyncController: _effectiveSync,
                drawController: widget.drawController,
                drawingBuilderController: widget.drawingBuilderController,
                indicatorController: widget.indicatorController,
                tradeOverlayController: widget.tradeOverlayController,
                compareController: widget.compareController,
                onQuickOrderRequested: widget.onQuickOrderRequested,
                enableTapAndTrade: widget.enableTapAndTrade,
                showCrosshair: widget.showCrosshair,
                showCrosshairQuickOrderButton:
                    widget.showCrosshairQuickOrderButton,
                showFloatingNavPill: widget.showFloatingNavPill,
                showContextMenu: widget.showContextMenu,
                showIndicatorLegend: widget.showIndicatorLegend,
                enableGestures: widget.enableGestures,
                enableWheelZoom: widget.enableWheelZoom,
                enablePinchZoom: widget.enablePinchZoom,
                enableAxisDragZoom: widget.enableAxisDragZoom,
                enableDoubleTapReset: widget.enableDoubleTapReset,
                twoFingerHoldDuration: widget.twoFingerHoldDuration,
                theme: effectiveTheme,
                onRenderDetails: widget.onRenderDetails,
                showInlineOhlc: widget.showInlineOhlc,
                showDrawingStepBanner: widget.showDrawingStepBanner,
                showExecutionDetailsCard: widget.showExecutionDetailsCard,
                symbolLabel: widget.symbolLabel,
                onOpenChartSettings: widget.onOpenChartSettings,
                onOpenIndicators: widget.onOpenIndicators,
                onCreateAlertAtPrice: widget.onCreateAlertAtPrice,
                inlineOhlcAlignment: widget.inlineOhlcAlignment,
                inlineOhlcPadding: widget.inlineOhlcPadding,
                legendAlignment: widget.legendAlignment,
                legendPadding: widget.legendPadding,
                navPillAlignment: widget.navPillAlignment,
                navPillPadding: widget.navPillPadding,
                drawingStepBannerAlignment: widget.drawingStepBannerAlignment,
                drawingStepBannerPadding: widget.drawingStepBannerPadding,
                executionCardAlignment: widget.executionCardAlignment,
                executionCardPadding: widget.executionCardPadding,
                inlineOhlcBuilder: widget.inlineOhlcBuilder,
                overlayBuilder: widget.overlayBuilder,
                emptyStateBuilder: widget.emptyStateBuilder,
                extraContextMenuItems: widget.extraContextMenuItems,
              ),
            ),
            for (final sub in subConfigs) ...<Widget>[
              IndicatorResizer(
                key: ValueKey<String>('resizer_${sub.id}'),
                indicatorController: widget.indicatorController,
                indicatorId: sub.id,
                dividerColor:
                    widget.resizerColor ?? effectiveTheme.axisBorderColor,
              ),
              SizedBox(
                key: ValueKey<String>('subpane_${sub.id}'),
                height: sub.subChartHeight,
                child: SubChartIndicatorPane(
                  chartController: widget.controller,
                  indicatorController: widget.indicatorController,
                  indicatorId: sub.id,
                  crosshairSyncController: _effectiveSync,
                  theme: effectiveTheme,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
