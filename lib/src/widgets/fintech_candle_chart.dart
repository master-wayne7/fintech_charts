import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controllers/axis_drag_zoom_controller.dart';
import '../controllers/candle_chart_controller.dart';
import '../controllers/compare_symbol_controller.dart';
import '../controllers/crosshair_controller.dart';
import '../drawing/chart_draw_controller.dart';
import '../drawing/drawing_builder_controller.dart';
import '../drawing/drawing_hit_tester.dart';
import '../drawing/drawing_models.dart';
import '../drawing/drawing_types.dart';
import '../drawing/magnet_resolver.dart';
import '../drawing/step_strategy.dart';
import '../indicators/indicator_controller.dart';
import '../models/candle.dart';
import '../models/chart_theme.dart';
import '../rendering/render_base_chart.dart';
import '../rendering/render_candle_chart.dart';
import '../rendering/render_chart_semantics.dart';
import '../rendering/render_crosshair.dart';
import '../rendering/render_drawings.dart';
import '../rendering/render_indicators.dart';
import '../rendering/render_trade_overlays.dart';
import '../trading/trade_models.dart';
import '../trading/trade_overlay_controller.dart';
import '../utils/chart_semantics_text.dart';
import 'chart_inline_ohlc.dart';
import 'chart_pointer_listener.dart';
import 'drawing_toolbar.dart';
import 'indicator_legend_overlay.dart';
import 'trade_execution_details_card.dart';
import 'two_finger_hold_gesture_recognizer.dart';

/// Custom entry appended to the chart right-click context menu.
class ChartContextMenuItem {
  /// Creates a [ChartContextMenuItem].
  const ChartContextMenuItem({
    required this.label,
    required this.onTap,
    this.icon,
    this.shortcut,
  });

  /// Display text for the menu item.
  final String label;

  /// Callback triggered when the item is clicked.
  final VoidCallback onTap;

  /// Optional leading glyph or text icon.
  final String? icon;

  /// Optional trailing keyboard shortcut hint.
  final String? shortcut;
}

/// Snapshot passed to [FintechCandleChart.overlayBuilder] for positioning custom
/// widgets directly over the plot surface.
class FintechChartOverlayContext {
  /// Creates a [FintechChartOverlayContext].
  const FintechChartOverlayContext({
    required this.controller,
    required this.crossHairController,
    required this.theme,
    required this.renderDetails,
    required this.size,
  });

  /// Active candlestick chart controller.
  final CandleChartController controller;

  /// Active crosshair controller.
  final CrossHairController crossHairController;

  /// Resolved visual theme.
  final FintechChartTheme theme;

  /// Most recently painted layout/coordinate geometry (may be null on frame 1).
  final CandleChartRenderDetails? renderDetails;

  /// Available size of the plot container (excluding X and Y axis gutters).
  final Size size;
}

/// Builder for placing custom UI widgets over the main chart plot.
typedef FintechChartOverlayBuilder = Widget Function(
  BuildContext context,
  FintechChartOverlayContext info,
);

/// Builder for replacing the inline OHLC readout bar cleanly.
typedef ChartInlineOhlcBuilder = Widget Function(
  BuildContext context,
  CandleChartController controller,
  CrossHairController crossHairController,
  FintechChartTheme theme,
);

/// Builder for appending extra items to the chart right-click context menu.
typedef ChartContextMenuItemsBuilder = List<ChartContextMenuItem> Function(
  BuildContext context,
  CandleChartRenderDetails? details,
);

/// High-performance interactive financial chart widget backed by
/// [RenderCandleChart], an optional [CandleChartDrawingsOverlay], and an
/// isolated [CrossHairOverlay].
///
/// Panning, momentum scrolling, focal X-zoom, Y/X axis drag-zoom, two-finger
/// hold crosshair, hover tracking, and drawing placement/dragging update
/// [RenderBox] layers directly without rebuilding the enclosing widget tree.
class FintechCandleChart extends StatefulWidget {
  /// Creates a [FintechCandleChart].
  const FintechCandleChart({
    super.key,
    required this.controller,
    this.crossHairController,
    this.crosshairSyncController,
    this.drawController,
    this.drawingBuilderController,
    this.indicatorController,
    this.tradeOverlayController,
    this.compareController,
    this.onQuickOrderRequested,
    this.onCreateAlertAtPrice,
    this.onOpenChartSettings,
    this.onOpenIndicators,
    this.enableTapAndTrade = false,
    this.showCrosshair = true,
    this.showCrosshairQuickOrderButton = true,
    this.showFloatingNavPill = true,
    this.showContextMenu = true,
    this.showIndicatorLegend = true,
    this.theme,
    this.onRenderDetails,
    this.enableGestures = true,
    this.enableWheelZoom = true,
    this.enablePinchZoom = true,
    this.enableAxisDragZoom = true,
    this.enableDoubleTapReset = true,
    this.showInlineOhlc = false,
    this.showDrawingStepBanner = true,
    this.showExecutionDetailsCard = true,
    this.symbolLabel,
    this.twoFingerHoldDuration = const Duration(milliseconds: 250),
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
  });

  /// Controller holding candle buffers, chart type, timeframe, and viewport.
  final CandleChartController controller;

  /// Optional external crosshair controller (an internal controller is created
  /// automatically when omitted).
  final CrossHairController? crossHairController;

  /// Optional multi-chart crosshair sync coordinator.
  final CrosshairSyncController? crosshairSyncController;

  /// Optional drawing collection controller enabling persisted drawings.
  final ChartDrawController? drawController;

  /// Optional interactive drawing tool builder controller.
  final ChartDrawingBuilderController? drawingBuilderController;

  /// Optional technical indicator controller rendering overlay indicators.
  final IndicatorController? indicatorController;

  /// Optional trading overlay controller rendering orders, positions, SL/TP,
  /// price alerts, basket legs, and execution markers.
  final TradeOverlayController? tradeOverlayController;

  /// Optional comparison symbol overlay controller.
  final CompareSymbolController? compareController;

  /// Optional callback invoked when the trader taps the crosshair Y-axis `+`
  /// badge (or taps empty plot space when [enableTapAndTrade] is true).
  final QuickOrderRequestCallback? onQuickOrderRequested;

  /// Optional callback for creating a price/super alert at a specific price
  /// (wired into the Crosshair `+` menu).
  final ValueChanged<double>? onCreateAlertAtPrice;

  /// Optional callback triggered by right-click context menu `'Chart Settings'`.
  final VoidCallback? onOpenChartSettings;

  /// Optional callback triggered by right-click context menu `'Indicators'`.
  final VoidCallback? onOpenIndicators;

  /// When `true`, tapping empty space on the plot fires [onQuickOrderRequested]
  /// at that Y coordinate's price ("Tap & Trade" mode).
  final bool enableTapAndTrade;

  /// Whether to paint crosshair lines and axis pills on hover/touch.
  final bool showCrosshair;

  /// Whether to show the `+` quick-order/alert action button beside the
  /// crosshair Y-axis pill when quick-order/alert callbacks are wired.
  final bool showCrosshairQuickOrderButton;

  /// Whether to reveal the floating bottom-center zoom/scroll/reset pill on
  /// hover or when the viewport is panned/zoomed away from latest.
  final bool showFloatingNavPill;

  /// Whether secondary-click (right-click) opens the pure-`widgets.dart`
  /// chart context menu.
  final bool showContextMenu;

  /// Whether to render interactive on-chart indicator legend pills (when
  /// [indicatorController] is attached).
  final bool showIndicatorLegend;

  /// Optional theme tokens (defaults to [FintechChartTheme.dark]).
  final FintechChartTheme? theme;

  /// Optional callback invoked after each paint with updated geometry.
  final CandleRenderDetailsCallback? onRenderDetails;

  /// Whether built-in pan/pinch/wheel/axis-drag/crosshair/drawing gestures
  /// are enabled.
  final bool enableGestures;

  /// Whether mouse-wheel / trackpad scroll zooms the X/Y axes.
  final bool enableWheelZoom;

  /// Whether multi-touch pinch or trackpad scale gestures zoom the X-axis.
  final bool enablePinchZoom;

  /// Whether dragging directly on the X or Y axis strips zooms that axis.
  final bool enableAxisDragZoom;

  /// Whether double-tapping resets auto Y-scale or viewport zoom.
  final bool enableDoubleTapReset;

  /// Whether to render the lightweight [ChartInlineOhlc] readout.
  final bool showInlineOhlc;

  /// Whether to render [ChartDrawingStepBanner] while placing a drawing.
  final bool showDrawingStepBanner;

  /// Whether to display [TradeExecutionDetailsCard] when an execution cluster
  /// is selected on the chart.
  final bool showExecutionDetailsCard;

  /// Optional symbol prefix displayed in [ChartInlineOhlc].
  final String? symbolLabel;

  /// Hold duration before two-finger touch enters crosshair tracking mode.
  final Duration twoFingerHoldDuration;

  /// Alignment of the inline OHLC readout inside the plot area.
  final AlignmentGeometry inlineOhlcAlignment;

  /// Inset padding around the inline OHLC readout inside the plot area.
  final EdgeInsetsGeometry inlineOhlcPadding;

  /// Alignment of [IndicatorLegendOverlay] inside the plot area.
  final AlignmentGeometry legendAlignment;

  /// Optional inset padding around [IndicatorLegendOverlay] inside the plot.
  /// Defaults to top `26` when [showInlineOhlc] is `true`, otherwise `8`.
  final EdgeInsetsGeometry? legendPadding;

  /// Alignment of the floating zoom/scroll/reset nav pill inside the plot area.
  final AlignmentGeometry navPillAlignment;

  /// Inset padding around the floating nav pill inside the plot area.
  final EdgeInsetsGeometry navPillPadding;

  /// Alignment of [ChartDrawingStepBanner] inside the plot area.
  final AlignmentGeometry drawingStepBannerAlignment;

  /// Inset padding around [ChartDrawingStepBanner] inside the plot area.
  final EdgeInsetsGeometry drawingStepBannerPadding;

  /// Alignment of [TradeExecutionDetailsCard] inside the plot area.
  final AlignmentGeometry executionCardAlignment;

  /// Inset padding around [TradeExecutionDetailsCard] inside the plot area.
  final EdgeInsetsGeometry executionCardPadding;

  /// Optional builder replacing the default [ChartInlineOhlc] widget.
  final ChartInlineOhlcBuilder? inlineOhlcBuilder;

  /// Optional custom overlay builder layered cleanly inside the plot bounds
  /// (for custom HUDs, watermarks, floating buy/sell buttons, or status badges).
  final FintechChartOverlayBuilder? overlayBuilder;

  /// Optional widget rendered inside the plot area when `controller.displayCandles`
  /// is empty (e.g., waiting for initial WebSocket snapshot).
  final WidgetBuilder? emptyStateBuilder;

  /// Optional callback appending custom entries to the right-click context menu.
  final ChartContextMenuItemsBuilder? extraContextMenuItems;

  @override
  State<FintechCandleChart> createState() => _FintechCandleChartState();
}

class _FintechCandleChartState extends State<FintechCandleChart>
    with TickerProviderStateMixin {
  final GlobalKey _renderKey = GlobalKey();
  final Object _syncOwner = Object();

  late AxisDragZoomController _axisDragZoom;
  CrossHairController? _ownedCrossHair;
  bool _applyingExternalSync = false;

  double _scaleStartSpacing = 0.0;
  Offset? _lastFocalPoint;
  Offset? _pointerDownLocal;
  double? _lastTrailingTickClose;
  Offset? _lastDoubleTapLocal;
  Offset? _lastTapLocal;
  DragAxisType _activeDragRegion = DragAxisType.plot;
  DragAxisType? _crosshairAxisDrag;
  int? _crosshairAxisPointer;
  bool _crosshairAxisDragMoved = false;
  bool _twoFingerHoldActive = false;
  bool _touchCrosshairPinned = false;
  bool _pinnedByStep = false;

  DrawingHitResult? _activeDrawingDrag;
  Offset _rawAnchorDragOffset = Offset.zero;
  bool _freehandStrokeActive = false;
  bool _touchDrawingCursorActive = false;
  bool _twoPointDragActive = false;
  bool _twoPointDragStartedEmpty = false;
  Offset? _twoPointDragOrigin;
  TradeOverlayHit? _activeTradeDrag;

  final ValueNotifier<MouseCursor> _cursorNotifier = ValueNotifier<MouseCursor>(
    SystemMouseCursors.precise,
  );
  final ValueNotifier<bool> _hoveringNotifier = ValueNotifier<bool>(false);
  late final ValueNotifier<bool> _isEmptyNotifier;
  CandleChartConfig? _builtConfig;
  MarketHours? _builtMarketHours;
  final Set<int> _activePointers = <int>{};
  Offset? _contextMenuPos;
  Offset? _crosshairActionPos;
  double? _crosshairActionPrice;

  CrossHairController get _crossHair =>
      widget.crossHairController ?? _ownedCrossHair!;

  RenderCandleChart? get _renderObject =>
      _renderKey.currentContext?.findRenderObject() as RenderCandleChart?;

  CandleChartRenderDetails? get _latestDetails =>
      _renderObject?.lastRenderDetails;

  Rect get _plotRect =>
      _latestDetails?.plotRect ??
      _renderObject?.computePlotRect() ??
      const Rect.fromLTWH(0, 0, 400, 300);

  Offset _clampToPlot(Offset point, Rect plotRect) {
    final maxX = math.max(plotRect.left + 1.0, plotRect.right - 1.0);
    final maxY = math.max(plotRect.top + 1.0, plotRect.bottom - 1.0);
    return Offset(
      point.dx.clamp(plotRect.left + 1.0, maxX).toDouble(),
      point.dy.clamp(plotRect.top + 1.0, maxY).toDouble(),
    );
  }

  void _syncUserInteracting() {
    widget.controller.setUserInteracting(
      _activePointers.isNotEmpty ||
          _axisDragZoom.isMomentumActive ||
          _touchCrosshairPinned,
    );
  }

  @override
  void initState() {
    super.initState();
    _isEmptyNotifier = ValueNotifier<bool>(
      widget.controller.displayCandles.isEmpty,
    );
    _axisDragZoom = AxisDragZoomController(
      controller: widget.controller,
      vsync: this,
      onMomentumEnded: _syncUserInteracting,
    );
    if (widget.crossHairController == null) {
      _ownedCrossHair = CrossHairController();
    }
    _crossHair.addListener(_onLocalCrossHairChanged);
    _crossHair.attachStepHandler(_stepCandle);
    widget.crosshairSyncController?.addListener(_onSyncCrossHairChanged);
    widget.controller.addListener(_onChartControllerTick);
    widget.drawingBuilderController?.addListener(_onBuilderModeChanged);
  }

  @override
  void didUpdateWidget(covariant FintechCandleChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(
      oldWidget.drawingBuilderController,
      widget.drawingBuilderController,
    )) {
      oldWidget.drawingBuilderController?.removeListener(_onBuilderModeChanged);
      widget.drawingBuilderController?.addListener(_onBuilderModeChanged);
    }
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.setUserInteracting(false);
      oldWidget.controller.removeListener(_onChartControllerTick);
      _axisDragZoom.dispose();
      _axisDragZoom = AxisDragZoomController(
        controller: widget.controller,
        vsync: this,
        onMomentumEnded: _syncUserInteracting,
      );
      widget.controller.addListener(_onChartControllerTick);
      _isEmptyNotifier.value = widget.controller.displayCandles.isEmpty;
      _syncUserInteracting();
    }

    if (!identical(oldWidget.crossHairController, widget.crossHairController)) {
      final prev = oldWidget.crossHairController ?? _ownedCrossHair;
      prev?.removeListener(_onLocalCrossHairChanged);
      prev?.detachStepHandler(_stepCandle);
      if (widget.crossHairController == null && _ownedCrossHair == null) {
        _ownedCrossHair = CrossHairController();
      } else if (widget.crossHairController != null &&
          _ownedCrossHair != null) {
        _ownedCrossHair!.dispose();
        _ownedCrossHair = null;
      }
      _crossHair.addListener(_onLocalCrossHairChanged);
      _crossHair.attachStepHandler(_stepCandle);
    }

    if (!identical(
      oldWidget.crosshairSyncController,
      widget.crosshairSyncController,
    )) {
      oldWidget.crosshairSyncController?.removeListener(
        _onSyncCrossHairChanged,
      );
      widget.crosshairSyncController?.addListener(_onSyncCrossHairChanged);
    }
  }

  @override
  void dispose() {
    _activePointers.clear();
    widget.controller.setUserInteracting(false);
    _cursorNotifier.dispose();
    _hoveringNotifier.dispose();
    _isEmptyNotifier.dispose();
    widget.controller.removeListener(_onChartControllerTick);
    widget.drawingBuilderController?.removeListener(_onBuilderModeChanged);
    widget.crosshairSyncController?.removeListener(_onSyncCrossHairChanged);
    _crossHair.removeListener(_onLocalCrossHairChanged);
    _crossHair.detachStepHandler(_stepCandle);
    _ownedCrossHair?.dispose();
    _axisDragZoom.dispose();
    super.dispose();
  }

  void _updateHoverCursor(MouseCursor next) {
    if (_cursorNotifier.value != next) {
      _cursorNotifier.value = next;
    }
  }

  void _onBuilderModeChanged() {
    final builder = widget.drawingBuilderController;
    final rd = _latestDetails;
    if (builder == null || rd == null) return;
    if (!builder.isBuilding) {
      if (!_hoveringNotifier.value && !_touchCrosshairPinned) {
        _crossHair.hide();
      }
      return;
    }
    if (!(builder.activeStrategy?.isFreehandStroke ?? false) &&
        !_hoveringNotifier.value &&
        !_crossHair.isActive) {
      final center = rd.plotRect.center;
      _crossHair.updateFromLocalPosition(center, rd);
      builder.updatePreview(center, rd);
    }
  }

  void _onChartControllerTick() {
    final nextEmpty = widget.controller.displayCandles.isEmpty;
    if (_isEmptyNotifier.value != nextEmpty) {
      _isEmptyNotifier.value = nextEmpty;
    }
    // Axis sizes and price formatting are read while building.
    if (mounted &&
        (!identical(widget.controller.config, _builtConfig) ||
            !identical(widget.controller.marketHours, _builtMarketHours))) {
      setState(() {});
    }
    final tradeCtrl = widget.tradeOverlayController;
    if (tradeCtrl == null) return;
    final close = widget.controller.latestCandle?.close;
    if (close == null || !close.isFinite || close == _lastTrailingTickClose) {
      return;
    }
    _lastTrailingTickClose = close;
    tradeCtrl.applyLivePriceTick(close);
  }

  bool _stepCandle(int delta, {bool announce = true}) {
    final rd = _latestDetails;
    final controller = widget.controller;
    final candles = controller.displayCandles;
    if (!widget.enableGestures ||
        rd == null ||
        candles.isEmpty ||
        _crossHair.trackingMode == CrossHairTrackingMode.none) {
      return false;
    }
    final current = _crossHair.resolveCandleIndex(candles);
    final index = (current + delta).clamp(0, candles.length - 1);
    if (index == current) return false;
    final candle = candles[index];

    _axisDragZoom.cancelMomentumScroll();
    final plotRect = rd.plotRect;
    final margin = math.min(controller.barSpacing * 2, plotRect.width / 4);
    final x = controller.buildViewport(plotRect).xForBarIndex(index.toDouble());
    if (x < plotRect.left + margin) {
      controller.scrollByPixels(
        plotRect.left + margin - x,
        plotWidth: plotRect.width,
      );
    } else if (x > plotRect.right - margin) {
      controller.scrollByPixels(
        plotRect.right - margin - x,
        plotWidth: plotRect.width,
      );
    }

    final viewport = controller.buildViewport(plotRect);
    _crossHair.showSteppedCandle(
      index: index,
      candle: candle,
      position: Offset(
        viewport
            .xForBarIndex(index.toDouble())
            .clamp(plotRect.left, plotRect.right),
        viewport.yForPrice(candle.close).clamp(plotRect.top, plotRect.bottom),
      ),
    );
    if (announce) _announceCandle(candle);
    return true;
  }

  void _announceCandle(Candle candle) {
    final view = View.maybeOf(context);
    if (view == null ||
        !SemanticsBinding.instance.semanticsEnabled ||
        !view.platformDispatcher.accessibilityFeatures.supportsAnnounce) {
      return;
    }
    unawaited(
      SemanticsService.sendAnnouncement(
        view,
        ChartSemanticsText.candle(widget.controller, candle),
        Directionality.maybeOf(context) ?? TextDirection.ltr,
      ),
    );
  }

  void _returnToLatestCandle() {
    _crossHair.hide();
    widget.controller.scrollToLatest();
  }

  /// Holds the viewport still while a candle is being inspected by stepping,
  /// like a long-press pinned crosshair.
  void _syncStepPin(CrossHairState state) {
    if (state.isStepped) {
      _pinnedByStep = true;
      _touchCrosshairPinned = true;
      _syncUserInteracting();
    } else if (_pinnedByStep) {
      _pinnedByStep = false;
      if (!state.isActive || state.isSynced) {
        _touchCrosshairPinned = false;
        _syncUserInteracting();
      }
    }
  }

  void _onLocalCrossHairChanged() {
    final st = _crossHair.state;
    _syncStepPin(st);
    final sync = widget.crosshairSyncController;
    if (sync == null || _applyingExternalSync) return;

    if (st.isActive) {
      sync.publish(
        owner: _syncOwner,
        timestampMs: st.snappedTimeMs,
        price: st.snappedPrice,
      );
    } else {
      sync.clear(owner: _syncOwner);
    }
  }

  void _onSyncCrossHairChanged() {
    final sync = widget.crosshairSyncController;
    if (sync == null || identical(sync.activeDriver, _syncOwner)) return;
    final details = _latestDetails;
    if (details == null) return;

    _applyingExternalSync = true;
    try {
      if (sync.isActive && sync.timestampMs != null) {
        _crossHair.updateFromSyncedTimestamp(
          timestampMs: sync.timestampMs!,
          details: details,
          price: sync.price,
        );
      } else {
        _crossHair.hide();
      }
    } finally {
      _applyingExternalSync = false;
    }
  }

  void _handlePointerEvent(ChartPointerEvent event) {
    final details = _latestDetails;
    if (event is ChartPointerDownEvent) {
      _activePointers.add(event.pointer);
      _syncUserInteracting();
      if ((event.buttons & kSecondaryMouseButton) != 0 &&
          widget.showContextMenu) {
        _axisDragZoom.cancelMomentumScroll();
        setState(() {
          _crosshairActionPos = null;
          _contextMenuPos = event.localPosition;
        });
        return;
      }
      if (_contextMenuPos != null || _crosshairActionPos != null) {
        setState(() {
          _contextMenuPos = null;
          _crosshairActionPos = null;
        });
      }
      _pointerDownLocal = event.localPosition;
      _axisDragZoom.cancelMomentumScroll();
      if (details != null &&
          _touchCrosshairPinned &&
          _crossHair.isActive &&
          !(widget.drawingBuilderController?.isBuilding ?? false)) {
        final quickRect = _crossHair.quickOrderButtonRect;
        final hitsQuick =
            quickRect != null &&
            quickRect.inflate(8.0).contains(event.localPosition);
        if (!hitsQuick) {
          final yPill = _crossHair.yAxisPillRect;
          if (yPill != null &&
              yPill.inflate(12.0).contains(event.localPosition)) {
            _crosshairAxisDrag = DragAxisType.yAxis;
            _crosshairAxisPointer = event.pointer;
            _crosshairAxisDragMoved = false;
            return;
          }
          final xPill = _crossHair.xAxisPillRect;
          if (xPill != null &&
              xPill.inflate(12.0).contains(event.localPosition)) {
            _crosshairAxisDrag = DragAxisType.xAxis;
            _crosshairAxisPointer = event.pointer;
            _crosshairAxisDragMoved = false;
            return;
          }
        }
      }
      return;
    }

    if (event is ChartPointerMoveEvent) {
      if (_crosshairAxisDrag != null &&
          event.pointer == _crosshairAxisPointer &&
          details != null) {
        _crosshairAxisDragMoved = true;
        if (_crosshairAxisDrag == DragAxisType.yAxis) {
          _crossHair.updateYAxisOnly(event.localPosition.dy, details);
        } else if (_crosshairAxisDrag == DragAxisType.xAxis) {
          _crossHair.updateXAxisOnly(event.localPosition.dx, details);
        }
      }
      return;
    }

    if (event is ChartPointerUpEvent || event is ChartPointerCancelEvent) {
      _activePointers.remove(event.pointer);
      if (event.pointer == _crosshairAxisPointer) {
        _crosshairAxisPointer = null;
        _crosshairAxisDrag = null;
      }
      _syncUserInteracting();
      return;
    }

    if (event is ChartPointerHoverEvent) {
      if (!_hoveringNotifier.value) {
        _hoveringNotifier.value = true;
      }
      if (event.kind == PointerDeviceKind.mouse) {
        _touchCrosshairPinned = false;
        _syncUserInteracting();
      }
      if (details != null) {
        final pos = event.localPosition;
        final builder = widget.drawingBuilderController;
        if (widget.showCrosshair || (builder?.isBuilding ?? false)) {
          _crossHair.updateFromLocalPosition(pos, details);
        }
        if (builder != null && builder.isBuilding) {
          builder.updatePreview(pos, details);
          _updateHoverCursor(SystemMouseCursors.precise);
        } else if (details.yAxisRect.contains(pos)) {
          _updateHoverCursor(SystemMouseCursors.resizeUpDown);
        } else if (details.xAxisRect.contains(pos)) {
          _updateHoverCursor(SystemMouseCursors.resizeLeftRight);
        } else {
          DrawingHitResult? hit;
          if (widget.drawController != null && details.plotRect.contains(pos)) {
            hit = widget.drawController!.hitTestAt(
              pos,
              details.mapper,
              kind: event.kind,
            );
            widget.drawController!.setHoveredDrawing(hit?.drawing.id);
          }
          final quickRect = _crossHair.quickOrderButtonRect;
          if (hit != null) {
            _updateHoverCursor(SystemMouseCursors.grab);
          } else if (quickRect != null &&
              quickRect.inflate(4.0).contains(pos)) {
            _updateHoverCursor(SystemMouseCursors.click);
          } else {
            _updateHoverCursor(SystemMouseCursors.precise);
          }
        }
      }
      return;
    }

    if (event is ChartPointerExitEvent) {
      _hoveringNotifier.value = false;
      _updateHoverCursor(SystemMouseCursors.precise);
      if (!_touchCrosshairPinned) {
        _crossHair.hide();
      }
      widget.drawController?.setHoveredDrawing(null);
      return;
    }

    if (event is ChartPointerScrollEvent) {
      if (details == null || !widget.enableWheelZoom) return;
      if (details.yAxisRect.contains(event.localPosition)) {
        if (!widget.enableAxisDragZoom) return;
        final factor = event.scrollDelta.dy < 0 ? 1.1 : 0.9;
        widget.controller.zoomY(factor, plotRect: details.plotRect);
      } else if (details.plotRect.contains(event.localPosition) ||
          details.xAxisRect.contains(event.localPosition)) {
        final factor = event.scrollDelta.dy < 0 ? 1.1 : 0.9;
        widget.controller.zoomX(
          factor,
          plotRect: details.plotRect,
          focalX: event.localPosition.dx,
        );
      }
      return;
    }

    if (event is ChartPointerPanZoomUpdateEvent && details != null) {
      if (widget.enablePinchZoom && (event.scale - 1.0).abs() > 1e-3) {
        widget.controller.zoomX(
          event.scale,
          plotRect: details.plotRect,
          focalX: event.localPosition.dx,
        );
      }
      if (event.panDelta.dx.abs() > 0) {
        widget.controller.scrollByPixels(
          event.panDelta.dx,
          plotWidth: details.plotRect.width,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    _builtConfig = widget.controller.config;
    _builtMarketHours = widget.controller.marketHours;
    final effectiveTheme = widget.theme ?? FintechChartTheme.dark();
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;

    final chartStack = Stack(
      fit: StackFit.expand,
      children: <Widget>[
        RepaintBoundary(
          child: ChartSemantics(
            controller: widget.controller,
            crossHairController: _crossHair,
            symbolLabel: widget.symbolLabel,
            onStep: widget.enableGestures
                ? (int delta) => _stepCandle(delta, announce: false)
                : null,
            onReturnToLatest: _returnToLatestCandle,
            child: _CandleChartLeaf(
              key: _renderKey,
              controller: widget.controller,
              theme: effectiveTheme,
              devicePixelRatio: dpr,
              compareController: widget.compareController,
              onRenderDetails: widget.onRenderDetails,
            ),
          ),
        ),
        if (widget.indicatorController != null)
          RepaintBoundary(
            child: MainChartIndicatorsOverlay(
              chartController: widget.controller,
              indicatorController: widget.indicatorController!,
              theme: effectiveTheme,
              detailsProvider: () => _latestDetails,
            ),
          ),
        if (widget.tradeOverlayController != null)
          RepaintBoundary(
            child: TradeOverlaysLayer(
              chartController: widget.controller,
              tradeController: widget.tradeOverlayController!,
              theme: effectiveTheme,
              devicePixelRatio: dpr,
              interactive: widget.enableGestures,
              detailsProvider: () => _latestDetails,
            ),
          ),
        if (widget.drawController != null)
          RepaintBoundary(
            child: CandleChartDrawingsOverlay(
              chartController: widget.controller,
              drawController: widget.drawController!,
              builderController: widget.drawingBuilderController,
              theme: effectiveTheme,
              detailsProvider: () => _latestDetails,
            ),
          ),
        if (widget.showCrosshair)
          RepaintBoundary(
            child: CrossHairOverlay(
              controller: _crossHair,
              theme: effectiveTheme,
              devicePixelRatio: dpr,
              detailsProvider: () => _latestDetails,
              decimalPlaces: widget.controller.config.decimalPlaces,
              priceFormatter: widget.controller.config.priceFormatter,
              utcOffsetMinutes:
                  widget.controller.marketHours?.utcOffsetMinutes ?? 0,
              showQuickOrderButton:
                  widget.showCrosshairQuickOrderButton &&
                  (widget.onQuickOrderRequested ??
                          widget
                              .tradeOverlayController
                              ?.onQuickOrderRequested ??
                          widget.onCreateAlertAtPrice) !=
                      null,
            ),
          ),
        if (widget.showInlineOhlc)
          Positioned(
            left: 0,
            top: 0,
            right: widget.controller.config.yAxisWidth,
            bottom: widget.controller.config.xAxisHeight,
            child: IgnorePointer(
              child: Padding(
                padding: widget.inlineOhlcPadding,
                child: Align(
                  alignment: widget.inlineOhlcAlignment,
                  child: Semantics(
                    container: true,
                    child: RepaintBoundary(
                      child: widget.inlineOhlcBuilder != null
                          ? ListenableBuilder(
                              listenable: widget.controller,
                              builder: (BuildContext context, _) =>
                                  widget.inlineOhlcBuilder!(
                                    context,
                                    widget.controller,
                                    _crossHair,
                                    effectiveTheme,
                                  ),
                            )
                          : ChartInlineOhlc(
                              chartController: widget.controller,
                              crossHairController: _crossHair,
                              theme: effectiveTheme,
                              symbolLabel: widget.symbolLabel,
                              decimalPlaces:
                                  widget.controller.config.decimalPlaces,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (widget.showDrawingStepBanner &&
            widget.drawingBuilderController != null)
          Positioned(
            left: 0,
            top: 0,
            right: widget.controller.config.yAxisWidth,
            bottom: widget.controller.config.xAxisHeight,
            child: Padding(
              padding: widget.drawingStepBannerPadding,
              child: Align(
                alignment: widget.drawingStepBannerAlignment,
                child: ChartDrawingStepBanner(
                  builderController: widget.drawingBuilderController!,
                ),
              ),
            ),
          ),
        if (widget.emptyStateBuilder != null)
          Positioned(
            left: 0,
            top: 0,
            right: widget.controller.config.yAxisWidth,
            bottom: widget.controller.config.xAxisHeight,
            child: ValueListenableBuilder<bool>(
              valueListenable: _isEmptyNotifier,
              builder: (BuildContext context, bool isEmpty, _) {
                if (!isEmpty) {
                  return const SizedBox.shrink();
                }
                return Center(child: widget.emptyStateBuilder!(context));
              },
            ),
          ),
      ],
    );

    Widget interactiveChart = chartStack;
    if (widget.enableGestures) {
      interactiveChart = ValueListenableBuilder<MouseCursor>(
        valueListenable: _cursorNotifier,
        builder:
            (BuildContext context, MouseCursor activeCursor, Widget? child) {
              return ChartPointerListener(
                cursor: activeCursor,
                onChartPointerEvent: _handlePointerEvent,
                child: child!,
              );
            },
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          // A synthesized semantic tap lands at the chart center, where Tap &
          // Trade would request an order the user never aimed. ChartSemantics
          // and TradeOverlaysLayer expose explicit actions instead.
          excludeFromSemantics: true,
          gestures: <Type, GestureRecognizerFactory>{
            LongPressGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  LongPressGestureRecognizer
                >(
                  () => LongPressGestureRecognizer(
                    duration: const Duration(milliseconds: 280),
                    postAcceptSlopTolerance: null,
                  ),
                  (LongPressGestureRecognizer instance) {
                    instance
                      ..onLongPressStart = (LongPressStartDetails d) {
                        final rd = _latestDetails;
                        if (rd == null ||
                            !rd.plotRect.contains(d.localPosition)) {
                          return;
                        }
                        if (widget.drawingBuilderController?.isBuilding ??
                            false) {
                          return;
                        }
                        _axisDragZoom.cancelMomentumScroll();
                        setState(() {
                          _contextMenuPos = null;
                          _crosshairActionPos = null;
                          _touchCrosshairPinned = true;
                        });
                        _syncUserInteracting();
                        _crossHair.updateFromLocalPosition(d.localPosition, rd);
                      }
                      ..onLongPressMoveUpdate = (LongPressMoveUpdateDetails d) {
                        if (!_touchCrosshairPinned) return;
                        final rd = _latestDetails;
                        if (rd == null) return;
                        final clamped = Offset(
                          d.localPosition.dx.clamp(
                            rd.plotRect.left,
                            rd.plotRect.right,
                          ),
                          d.localPosition.dy.clamp(
                            rd.plotRect.top,
                            rd.plotRect.bottom,
                          ),
                        );
                        _crossHair.updateFromLocalPosition(clamped, rd);
                      }
                      ..onLongPressEnd = (LongPressEndDetails d) {
                        // Keep crosshair pinned after finger lift for end-label
                        // X/Y scrubbing and `+` Super Alert / H-Line actions.
                      };
                  },
                ),
            TwoFingerHoldGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  TwoFingerHoldGestureRecognizer
                >(
                  () => TwoFingerHoldGestureRecognizer(
                    holdDuration: widget.twoFingerHoldDuration,
                  ),
                  (TwoFingerHoldGestureRecognizer instance) {
                    instance
                      ..onHoldStart = (TwoFingerHoldDetails d) {
                        _twoFingerHoldActive = true;
                        final details = _latestDetails;
                        if (details != null) {
                          _crossHair.updateFromLocalPosition(
                            d.localPosition,
                            details,
                          );
                        }
                      }
                      ..onHoldUpdate = (TwoFingerHoldDetails d) {
                        final details = _latestDetails;
                        if (details != null) {
                          _crossHair.updateFromLocalPosition(
                            d.localPosition,
                            details,
                          );
                        }
                      }
                      ..onHoldEnd = () {
                        _twoFingerHoldActive = false;
                        _crossHair.hide();
                      };
                  },
                ),
            ScaleGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  ScaleGestureRecognizer
                >(() => ScaleGestureRecognizer(), (
                  ScaleGestureRecognizer instance,
                ) {
                  instance
                    ..onStart = (ScaleStartDetails details) {
                      _axisDragZoom.cancelMomentumScroll();
                      _scaleStartSpacing = widget.controller.barSpacing;
                      _lastFocalPoint = details.localFocalPoint;
                      _activeDrawingDrag = null;
                      _crosshairAxisDrag = null;
                      _freehandStrokeActive = false;
                      _touchDrawingCursorActive = false;
                      _twoPointDragActive = false;
                      _twoPointDragOrigin = null;
                      _activeTradeDrag = null;

                      final rd = _latestDetails;
                      final builder = widget.drawingBuilderController;
                      final drawCtrl = widget.drawController;
                      final tradeCtrl = widget.tradeOverlayController;
                      final dragOrigin =
                          _pointerDownLocal ?? details.localFocalPoint;

                      if (_crosshairAxisDrag != null) {
                        return;
                      }
                      if (rd != null &&
                          builder != null &&
                          builder.isBuilding &&
                          (rd.plotRect.contains(dragOrigin) ||
                              details.kind == PointerDeviceKind.touch)) {
                        final strategy = builder.activeStrategy;
                        if (strategy?.isFreehandStroke ?? false) {
                          _freehandStrokeActive = true;
                          builder.startFreehandStroke(dragOrigin, rd);
                          return;
                        }
                        if (details.kind == PointerDeviceKind.touch &&
                            (strategy?.requiredPointCount ?? 0) > 2 &&
                            details.pointerCount == 1) {
                          _touchDrawingCursorActive = true;
                          final clamped = _clampToPlot(dragOrigin, rd.plotRect);
                          _crossHair.updateFromLocalPosition(clamped, rd);
                          builder.updatePreview(clamped, rd);
                          return;
                        }
                        if (strategy?.requiredPointCount == 2 &&
                            builder.draftAnchors.length < 2 &&
                            details.pointerCount == 1) {
                          _twoPointDragActive = true;
                          _twoPointDragStartedEmpty =
                              builder.draftAnchors.isEmpty;
                          _twoPointDragOrigin = dragOrigin;
                          if (_twoPointDragStartedEmpty) {
                            builder.placePoint(dragOrigin, rd);
                          }
                          builder.updatePreview(details.localFocalPoint, rd);
                          return;
                        }
                      }

                      if (rd != null &&
                          tradeCtrl != null &&
                          details.pointerCount == 1 &&
                          !(builder?.isBuilding ?? false) &&
                          rd.plotRect.contains(dragOrigin)) {
                        final tradeHit = tradeCtrl.hitTestAt(dragOrigin, rd);
                        if (tradeHit != null &&
                            (tradeHit.kind ==
                                    TradeOverlayTargetKind.orderLine ||
                                tradeHit.kind ==
                                    TradeOverlayTargetKind.positionStopLoss ||
                                tradeHit.kind ==
                                    TradeOverlayTargetKind.positionTakeProfit ||
                                tradeHit.kind ==
                                    TradeOverlayTargetKind.alertLine)) {
                          _activeTradeDrag = tradeHit;
                          tradeCtrl.beginTargetDrag(
                            tradeHit.kind,
                            tradeHit.targetId,
                          );
                          return;
                        }
                      }

                      if (rd != null &&
                          drawCtrl != null &&
                          details.pointerCount == 1 &&
                          !(builder?.isBuilding ?? false) &&
                          rd.plotRect.contains(dragOrigin)) {
                        final hit = drawCtrl.hitTestAt(
                          dragOrigin,
                          rd.mapper,
                          kind: details.kind ?? PointerDeviceKind.touch,
                          ignoreLocked: true,
                        );
                        if (hit != null) {
                          _activeDrawingDrag = hit;
                          _rawAnchorDragOffset = dragOrigin;
                          drawCtrl.selectDrawing(hit.drawing.id);
                          drawCtrl.beginEditTransaction();
                          return;
                        }
                      }

                      _activeDragRegion = rd != null
                          ? AxisDragZoomController.hitRegion(
                              localPosition: details.localFocalPoint,
                              plotRect: rd.plotRect,
                              yAxisRect: rd.yAxisRect,
                              xAxisRect: rd.xAxisRect,
                            )
                          : DragAxisType.plot;
                    }
                    ..onUpdate = (ScaleUpdateDetails details) {
                      if (_twoFingerHoldActive) return;
                      final rd = _latestDetails;
                      final plotRect = _plotRect;
                      final prevFocal = _lastFocalPoint;
                      _lastFocalPoint = details.localFocalPoint;

                      if (_freehandStrokeActive && rd != null) {
                        widget.drawingBuilderController?.updatePreview(
                          details.localFocalPoint,
                          rd,
                        );
                        return;
                      }

                      if ((_twoPointDragActive || _touchDrawingCursorActive) &&
                          rd != null) {
                        final clamped = _clampToPlot(
                          details.localFocalPoint,
                          rd.plotRect,
                        );
                        _crossHair.updateFromLocalPosition(clamped, rd);
                        widget.drawingBuilderController?.updatePreview(
                          clamped,
                          rd,
                        );
                        return;
                      }

                      if (_crosshairAxisDrag != null && rd != null) {
                        if (_crosshairAxisDrag == DragAxisType.yAxis) {
                          _crossHair.updateYAxisOnly(
                            details.localFocalPoint.dy,
                            rd,
                          );
                        } else if (_crosshairAxisDrag == DragAxisType.xAxis) {
                          _crossHair.updateXAxisOnly(
                            details.localFocalPoint.dx,
                            rd,
                          );
                        }
                        return;
                      }

                      final activeTrade = _activeTradeDrag;
                      if (activeTrade != null && rd != null) {
                        final tradeCtrl = widget.tradeOverlayController;
                        if (tradeCtrl != null) {
                          final clampedY = details.localFocalPoint.dy.clamp(
                            rd.plotRect.top,
                            rd.plotRect.bottom,
                          );
                          final nextPrice = rd.viewport.priceForY(clampedY);
                          tradeCtrl.dragTargetToPrice(
                            activeTrade.kind,
                            activeTrade.targetId,
                            nextPrice,
                          );
                        }
                        return;
                      }

                      final activeDrag = _activeDrawingDrag;
                      if (activeDrag != null && rd != null) {
                        final drawCtrl = widget.drawController!;
                        final delta = prevFocal != null
                            ? details.localFocalPoint - prevFocal
                            : Offset.zero;

                        if (activeDrag.part == DrawingHitPart.anchor &&
                            activeDrag.anchorIndex != null) {
                          _rawAnchorDragOffset += delta;
                          final magnetMode =
                              widget.drawingBuilderController?.magnetMode ??
                              ChartMagnetMode.off;
                          final resolved = ChartMagnetResolver.resolve(
                            rawLocalOffset: _rawAnchorDragOffset,
                            mapper: rd.mapper,
                            mode: magnetMode,
                            label: activeDrag
                                .drawing
                                .anchors[activeDrag.anchorIndex!]
                                .label,
                          );
                          drawCtrl.moveAnchor(
                            id: activeDrag.drawing.id,
                            anchorIndex: activeDrag.anchorIndex!,
                            newAnchor: resolved.anchor,
                          );
                        } else if (delta != Offset.zero) {
                          drawCtrl.translateDrawingByScreenDelta(
                            id: activeDrag.drawing.id,
                            deltaScreen: delta,
                            mapper: rd.mapper,
                          );
                        }
                        return;
                      }

                      if (widget.enablePinchZoom &&
                          (details.scale - 1.0).abs() > 1e-3 &&
                          details.pointerCount >= 2 &&
                          _scaleStartSpacing > 0) {
                        final targetSpacing =
                            _scaleStartSpacing * details.scale;
                        final factor =
                            targetSpacing / widget.controller.barSpacing;
                        widget.controller.zoomX(
                          factor,
                          plotRect: plotRect,
                          focalX: details.localFocalPoint.dx,
                        );
                      } else if (prevFocal != null) {
                        final delta = details.localFocalPoint - prevFocal;
                        if (delta != Offset.zero &&
                            (_activeDragRegion == DragAxisType.plot ||
                                widget.enableAxisDragZoom)) {
                          _axisDragZoom.applyDrag(
                            region: _activeDragRegion,
                            delta: delta,
                            plotRect: plotRect,
                          );
                        }
                      }
                    }
                    ..onEnd = (ScaleEndDetails details) {
                      final endFocal = _lastFocalPoint;
                      _lastFocalPoint = null;
                      if (_freehandStrokeActive) {
                        _freehandStrokeActive = false;
                        widget.drawingBuilderController?.finishMultiPoint();
                        return;
                      }
                      if (_twoPointDragActive) {
                        final origin = _twoPointDragOrigin;
                        final startedEmpty = _twoPointDragStartedEmpty;
                        final rd = _latestDetails;
                        _twoPointDragActive = false;
                        _twoPointDragStartedEmpty = false;
                        _twoPointDragOrigin = null;
                        final commitPos = endFocal ?? origin;
                        final shouldCommit =
                            commitPos != null &&
                            rd != null &&
                            (!startedEmpty ||
                                (origin != null &&
                                    (commitPos - origin).distance >= 6.0));
                        if (shouldCommit) {
                          final clamped = _clampToPlot(commitPos, rd.plotRect);
                          widget.drawingBuilderController?.placePoint(
                            clamped,
                            rd,
                          );
                        }
                        return;
                      }
                      if (_touchDrawingCursorActive) {
                        _touchDrawingCursorActive = false;
                        return;
                      }
                      if (_crosshairAxisDrag != null) {
                        _crosshairAxisDrag = null;
                        return;
                      }
                      if (_activeDrawingDrag != null) {
                        _activeDrawingDrag = null;
                        widget.drawController?.endEditTransaction();
                        return;
                      }
                      if (_activeTradeDrag != null) {
                        final finished = _activeTradeDrag!;
                        _activeTradeDrag = null;
                        widget.tradeOverlayController?.endTargetDrag(
                          finished.kind,
                          finished.targetId,
                        );
                        return;
                      }
                      if (!_twoFingerHoldActive &&
                          _activeDragRegion == DragAxisType.plot) {
                        _axisDragZoom.startMomentumScroll(
                          velocityPxPerSec: details.velocity.pixelsPerSecond.dx,
                          plotWidth: _plotRect.width,
                        );
                      }
                    };
                }),
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  () => TapGestureRecognizer(),
                  (TapGestureRecognizer instance) {
                    instance
                      ..onTapDown = (TapDownDetails d) {
                        _lastTapLocal = d.localPosition;
                      }
                      ..onTapUp = (TapUpDetails d) {
                        _lastTapLocal = d.localPosition;
                      }
                      ..onTap = () {
                        final rd = _latestDetails;
                        final pos = _lastTapLocal;
                        if (rd == null || pos == null) return;

                        final builder = widget.drawingBuilderController;
                        if (builder != null && builder.isBuilding) {
                          if (!(builder.activeStrategy?.isFreehandStroke ??
                              false)) {
                            final clamped = _clampToPlot(pos, rd.plotRect);
                            builder.placePoint(clamped, rd);
                            if (!builder.isBuilding &&
                                !_hoveringNotifier.value &&
                                !_touchCrosshairPinned) {
                              _crossHair.hide();
                            }
                          }
                          return;
                        }

                        final quickCallback =
                            widget.onQuickOrderRequested ??
                            widget
                                .tradeOverlayController
                                ?.onQuickOrderRequested;
                        final quickRect = _crossHair.quickOrderButtonRect;
                        if ((quickCallback != null ||
                                widget.onCreateAlertAtPrice != null) &&
                            _crossHair.isActive &&
                            quickRect != null &&
                            quickRect.inflate(8.0).contains(pos)) {
                          final price = _crossHair.state.snappedPrice;
                          if (widget.onCreateAlertAtPrice != null) {
                            setState(() {
                              _crosshairActionPos = pos;
                              _crosshairActionPrice = price;
                            });
                          } else if (quickCallback != null) {
                            final ltp = widget.controller.latestCandle?.close;
                            final suggested = (ltp != null && price > ltp)
                                ? TradeSide.sell
                                : TradeSide.buy;
                            quickCallback(price, suggested);
                          }
                          return;
                        }

                        if (_crosshairAxisDrag != null ||
                            _crosshairAxisDragMoved) {
                          _crosshairAxisDragMoved = false;
                          return;
                        }
                        if (_touchCrosshairPinned) {
                          setState(() {
                            _touchCrosshairPinned = false;
                            _crosshairActionPos = null;
                          });
                          _syncUserInteracting();
                          _crossHair.hide();
                          return;
                        }

                        final tradeCtrl = widget.tradeOverlayController;
                        if (tradeCtrl != null && rd.plotRect.contains(pos)) {
                          final tradeHit = tradeCtrl.hitTestAt(pos, rd);
                          if (tradeHit != null) {
                            if (tradeHit.kind ==
                                TradeOverlayTargetKind.orderCancel) {
                              tradeCtrl.cancelOrder(tradeHit.targetId);
                              return;
                            }
                            if (tradeHit.kind ==
                                TradeOverlayTargetKind.executionGroup) {
                              tradeCtrl.selectExecutionGroup(
                                tradeHit.executionGroup,
                              );
                              return;
                            }
                          } else if (tradeCtrl.selectedExecutionGroup != null) {
                            tradeCtrl.selectExecutionGroup(null);
                          }
                        }

                        final drawCtrl = widget.drawController;
                        if (drawCtrl != null && rd.plotRect.contains(pos)) {
                          final hit = drawCtrl.hitTestAt(pos, rd.mapper);
                          drawCtrl.selectDrawing(hit?.drawing.id);
                          if (hit != null) return;
                        }

                        final directTapEnabled =
                            widget.enableTapAndTrade ||
                            (tradeCtrl?.tapAndTradeEnabled ?? false);
                        if (directTapEnabled &&
                            quickCallback != null &&
                            rd.plotRect.contains(pos)) {
                          final price = rd.viewport.priceForY(pos.dy);
                          final ltp = widget.controller.latestCandle?.close;
                          final suggested = (ltp != null && price > ltp)
                              ? TradeSide.sell
                              : TradeSide.buy;
                          quickCallback(price, suggested);
                        }
                      };
                  },
                ),
            _GuardedDoubleTapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  _GuardedDoubleTapGestureRecognizer
                >(
                  () => _GuardedDoubleTapGestureRecognizer(
                    shouldAllowPointer: (PointerDownEvent event) {
                      final builder = widget.drawingBuilderController;
                      if (builder != null && builder.isBuilding) {
                        // Only MultiPointDrawingStepStrategy (Path) uses double-tap;
                        // rejecting here lets TapGestureRecognizer place points with 0ms delay.
                        return builder.activeStrategy
                                is MultiPointDrawingStepStrategy &&
                            !(builder.activeStrategy?.isFreehandStroke ??
                                false);
                      }
                      if (_touchCrosshairPinned) {
                        return false;
                      }
                      final rd = _latestDetails;
                      final drawCtrl = widget.drawController;
                      if (rd != null &&
                          drawCtrl != null &&
                          rd.plotRect.contains(event.localPosition)) {
                        final hit = drawCtrl.hitTestAt(
                          event.localPosition,
                          rd.mapper,
                          kind: event.kind,
                        );
                        if (hit != null) return false;
                      }
                      return true;
                    },
                  ),
                  (_GuardedDoubleTapGestureRecognizer instance) {
                    instance
                      ..onDoubleTapDown = (TapDownDetails details) {
                        _lastDoubleTapLocal = details.localPosition;
                      }
                      ..onDoubleTap = () {
                        final rd = _latestDetails;
                        final tapPos = _lastDoubleTapLocal;
                        final builder = widget.drawingBuilderController;

                        if (rd != null &&
                            tapPos != null &&
                            builder != null &&
                            builder.isBuilding) {
                          final strategy = builder.activeStrategy;
                          if (strategy is MultiPointDrawingStepStrategy &&
                              !strategy.isFreehandStroke) {
                            builder.finishMultiPoint();
                          } else if (!(strategy?.isFreehandStroke ?? false)) {
                            // Treat rapid second tap during placement as placing the
                            // next anchor rather than resetting the chart.
                            builder.placePoint(tapPos, rd);
                          }
                          return;
                        }

                        if (widget.enableDoubleTapReset) {
                          if (rd != null &&
                              tapPos != null &&
                              rd.yAxisRect.contains(tapPos)) {
                            widget.controller.resetAutoScaleY();
                          } else {
                            widget.controller.resetView();
                          }
                        }
                      };
                  },
                ),
          },
          child: chartStack,
        ),
      );
    }

    final hasExecCard =
        widget.showExecutionDetailsCard &&
        widget.tradeOverlayController != null;
    final hasNavPill = widget.enableGestures && widget.showFloatingNavPill;
    final hasLegend =
        widget.showIndicatorLegend && widget.indicatorController != null;
    final hasPopupMenu = _contextMenuPos != null || _crosshairActionPos != null;
    final hasCustomOverlay = widget.overlayBuilder != null;

    if (!hasExecCard &&
        !hasNavPill &&
        !hasLegend &&
        !hasPopupMenu &&
        !hasCustomOverlay) {
      return interactiveChart;
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final maxW = box.maxWidth.isFinite ? box.maxWidth : 800.0;
        final maxH = box.maxHeight.isFinite ? box.maxHeight : 500.0;
        final yAxisW = widget.controller.config.yAxisWidth;
        final xAxisH = widget.controller.config.xAxisHeight;
        final plotW = math.max(1.0, maxW - yAxisW);
        final plotH = math.max(1.0, maxH - xAxisH);

        final surfaceBg = effectiveTheme.surfaceBackgroundColor;
        final surfaceFg = effectiveTheme.surfaceTextColor;

        return CallbackShortcuts(
          bindings: hasPopupMenu
              ? <ShortcutActivator, VoidCallback>{
                  const SingleActivator(LogicalKeyboardKey.escape): () {
                    setState(() {
                      _contextMenuPos = null;
                      _crosshairActionPos = null;
                    });
                  },
                }
              : const <ShortcutActivator, VoidCallback>{},
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              interactiveChart,
              if (hasLegend)
                Positioned(
                  left: 0,
                  top: 0,
                  right: yAxisW,
                  bottom: xAxisH,
                  child: Padding(
                    padding:
                        widget.legendPadding ??
                        EdgeInsets.fromLTRB(
                          10,
                          widget.showInlineOhlc ? 26 : 8,
                          10,
                          8,
                        ),
                    child: Align(
                      alignment: widget.legendAlignment,
                      child: IndicatorLegendOverlay(
                        indicatorController: widget.indicatorController!,
                        theme: effectiveTheme,
                      ),
                    ),
                  ),
                ),
              if (hasCustomOverlay)
                Positioned(
                  left: 0,
                  top: 0,
                  right: yAxisW,
                  bottom: xAxisH,
                  child: ListenableBuilder(
                    listenable: widget.controller,
                    builder: (BuildContext context, _) =>
                        widget.overlayBuilder!(
                          context,
                          FintechChartOverlayContext(
                            controller: widget.controller,
                            crossHairController: _crossHair,
                            theme: effectiveTheme,
                            renderDetails: _latestDetails,
                            size: Size(plotW, plotH),
                          ),
                        ),
                  ),
                ),
              if (hasNavPill)
                Positioned(
                  left: 0,
                  top: 0,
                  right: yAxisW,
                  bottom: xAxisH,
                  child: Padding(
                    padding: widget.navPillPadding,
                    child: Align(
                      alignment: widget.navPillAlignment,
                      child: _FloatingNavPill(
                        hoveringNotifier: _hoveringNotifier,
                        controller: widget.controller,
                        plotWidth: math.max(100.0, plotW),
                        backgroundColor: surfaceBg,
                        borderColor: effectiveTheme.axisBorderColor,
                        foregroundColor: surfaceFg,
                        accentColor: effectiveTheme.ltpLineColor,
                      ),
                    ),
                  ),
                ),
              if (hasExecCard)
                Positioned(
                  left: 0,
                  top: 0,
                  right: yAxisW,
                  bottom: xAxisH,
                  child: Padding(
                    padding: widget.executionCardPadding,
                    child: Align(
                      alignment: widget.executionCardAlignment,
                      child: TradeExecutionDetailsCard(
                        tradeController: widget.tradeOverlayController!,
                        decimalPlaces: widget.controller.config.decimalPlaces,
                        backgroundColor: surfaceBg,
                        borderColor: effectiveTheme.axisBorderColor,
                        foregroundColor: surfaceFg,
                        buyColor: effectiveTheme.bullishColor,
                        sellColor: effectiveTheme.bearishColor,
                      ),
                    ),
                  ),
                ),
              if (hasPopupMenu)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () => setState(() {
                      _contextMenuPos = null;
                      _crosshairActionPos = null;
                    }),
                  ),
                ),
              if (_contextMenuPos != null)
                Positioned(
                  left: _contextMenuPos!.dx.clamp(
                    8.0,
                    math.max(8.0, maxW - 220.0),
                  ),
                  top: _contextMenuPos!.dy.clamp(
                    8.0,
                    math.max(8.0, maxH - 220.0),
                  ),
                  child: _ChartContextMenuCard(
                    key: const ValueKey<String>('chart_context_menu'),
                    backgroundColor: surfaceBg,
                    borderColor: effectiveTheme.axisBorderColor,
                    foregroundColor: surfaceFg,
                    items: <_MenuEntry>[
                      if (widget.onOpenChartSettings != null)
                        _MenuEntry(
                          icon: '⚙',
                          label: 'Chart Settings',
                          onTap: () {
                            setState(() => _contextMenuPos = null);
                            widget.onOpenChartSettings!();
                          },
                        ),
                      if (widget.onOpenIndicators != null)
                        _MenuEntry(
                          icon: 'fx',
                          label: 'Indicators',
                          shortcut: '/',
                          onTap: () {
                            setState(() => _contextMenuPos = null);
                            widget.onOpenIndicators!();
                          },
                        ),
                      _MenuEntry(
                        icon: '⇅',
                        label: 'Auto Fit Price Scale',
                        onTap: () {
                          setState(() => _contextMenuPos = null);
                          widget.controller.resetAutoScaleY();
                        },
                      ),
                      _MenuEntry(
                        icon: '↺',
                        label: 'Reset Chart View',
                        shortcut: 'Alt+R',
                        onTap: () {
                          setState(() => _contextMenuPos = null);
                          widget.controller.resetView();
                        },
                      ),
                      if (widget.drawController != null &&
                          widget.drawController!.length > 0)
                        _MenuEntry(
                          icon: '✕',
                          label:
                              'Remove Drawings (${widget.drawController!.length})',
                          onTap: () {
                            setState(() => _contextMenuPos = null);
                            widget.drawController!.clearDrawings();
                          },
                        ),
                      if (widget.extraContextMenuItems != null)
                        for (final custom in widget.extraContextMenuItems!(
                          context,
                          _latestDetails,
                        ))
                          _MenuEntry(
                            icon: custom.icon,
                            label: custom.label,
                            shortcut: custom.shortcut,
                            onTap: () {
                              setState(() => _contextMenuPos = null);
                              custom.onTap();
                            },
                          ),
                    ],
                  ),
                ),
              if (_crosshairActionPos != null && _crosshairActionPrice != null)
                Positioned(
                  left: math.max(8.0, _crosshairActionPos!.dx - 220.0),
                  top: _crosshairActionPos!.dy.clamp(
                    8.0,
                    math.max(8.0, maxH - 130.0),
                  ),
                  child: _ChartContextMenuCard(
                    key: const ValueKey<String>('crosshair_action_menu'),
                    backgroundColor: surfaceBg,
                    borderColor: effectiveTheme.axisBorderColor,
                    foregroundColor: surfaceFg,
                    items: <_MenuEntry>[
                      if (widget.onCreateAlertAtPrice != null)
                        _MenuEntry(
                          icon: '⏰',
                          label:
                              'Create Alert @ ${_crosshairActionPrice!.toStringAsFixed(widget.controller.config.decimalPlaces)}',
                          onTap: () {
                            final p = _crosshairActionPrice!;
                            setState(() => _crosshairActionPos = null);
                            widget.onCreateAlertAtPrice!(p);
                          },
                        ),
                      if (widget.drawController != null)
                        _MenuEntry(
                          icon: '─',
                          label:
                              'Draw Horizontal Line @ ${_crosshairActionPrice!.toStringAsFixed(widget.controller.config.decimalPlaces)}',
                          onTap: () {
                            final p = _crosshairActionPrice!;
                            setState(() {
                              _crosshairActionPos = null;
                              _touchCrosshairPinned = false;
                            });
                            final ts = _crossHair.state.snappedTimeMs != 0
                                ? _crossHair.state.snappedTimeMs
                                : (widget
                                          .controller
                                          .latestCandle
                                          ?.timestampMs ??
                                      0);
                            _crossHair.hide();
                            widget.drawController!.addDrawing(
                              ChartDrawingData(
                                id: widget.drawController!.generateId(
                                  DrawingType.horizontalLine,
                                ),
                                type: DrawingType.horizontalLine,
                                anchors: <DrawingAnchorPoint>[
                                  DrawingAnchorPoint(timestampMs: ts, price: p),
                                ],
                                style:
                                    widget
                                        .drawingBuilderController
                                        ?.defaultStyle ??
                                    const DrawingStyle(),
                              ),
                            );
                          },
                        ),
                      if ((widget.onQuickOrderRequested ??
                              widget
                                  .tradeOverlayController
                                  ?.onQuickOrderRequested) !=
                          null)
                        _MenuEntry(
                          icon: '+',
                          label:
                              'Quick Order @ ${_crosshairActionPrice!.toStringAsFixed(widget.controller.config.decimalPlaces)}',
                          onTap: () {
                            final p = _crosshairActionPrice!;
                            setState(() => _crosshairActionPos = null);
                            final ltp = widget.controller.latestCandle?.close;
                            final side = (ltp != null && p > ltp)
                                ? TradeSide.sell
                                : TradeSide.buy;
                            (widget.onQuickOrderRequested ??
                                widget
                                    .tradeOverlayController!
                                    .onQuickOrderRequested!)(p, side);
                          },
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MenuEntry {
  const _MenuEntry({
    required this.label,
    required this.onTap,
    this.icon,
    this.shortcut,
  });
  final String label;
  final VoidCallback onTap;
  final String? icon;
  final String? shortcut;
}

class _ChartContextMenuCard extends StatelessWidget {
  const _ChartContextMenuCard({
    super.key,
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.items,
  });

  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;
  final List<_MenuEntry> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(minWidth: 196, maxWidth: 260),
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final item in items)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: item.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                child: Row(
                  children: <Widget>[
                    if (item.icon != null)
                      SizedBox(
                        width: 18,
                        child: Text(
                          item.icon!,
                          style: TextStyle(
                            color: foregroundColor.withValues(alpha: 0.78),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    Expanded(
                      child: Text(
                        item.label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: foregroundColor, fontSize: 12),
                      ),
                    ),
                    if (item.shortcut != null) ...<Widget>[
                      const SizedBox(width: 8),
                      Text(
                        item.shortcut!,
                        style: TextStyle(
                          color: foregroundColor.withValues(alpha: 0.45),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FloatingNavPill extends StatelessWidget {
  const _FloatingNavPill({
    required this.hoveringNotifier,
    required this.controller,
    required this.plotWidth,
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.accentColor,
  });

  final ValueNotifier<bool> hoveringNotifier;
  final CandleChartController controller;
  final double plotWidth;
  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[hoveringNotifier, controller]),
      builder: (BuildContext context, _) {
        final modified = controller.isViewportModified;
        final visible = hoveringNotifier.value || modified;
        if (!visible) return const SizedBox.shrink();

        // Shrinks to fit panes narrower than its buttons.
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            key: const ValueKey<String>('floating_nav_pill'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: backgroundColor.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _NavBtn(
                  key: const ValueKey<String>('nav_zoom_out'),
                  label: '−',
                  color: foregroundColor,
                  onTap: () => controller.zoomX(
                    0.8,
                    plotRect: Rect.fromLTWH(0, 0, plotWidth, 300),
                  ),
                ),
                _NavBtn(
                  key: const ValueKey<String>('nav_zoom_in'),
                  label: '+',
                  color: foregroundColor,
                  onTap: () => controller.zoomX(
                    1.25,
                    plotRect: Rect.fromLTWH(0, 0, plotWidth, 300),
                  ),
                ),
                _NavBtn(
                  key: const ValueKey<String>('nav_scroll_left'),
                  label: '<',
                  color: foregroundColor,
                  onTap: () => controller.scrollByPixels(
                    controller.barSpacing * 5,
                    plotWidth: plotWidth,
                  ),
                ),
                _NavBtn(
                  key: const ValueKey<String>('nav_scroll_right'),
                  label: '>',
                  color: foregroundColor,
                  onTap: () => controller.scrollByPixels(
                    -controller.barSpacing * 5,
                    plotWidth: plotWidth,
                  ),
                ),
                if (modified)
                  _NavBtn(
                    key: const ValueKey<String>('nav_reset'),
                    label: '↺',
                    color: accentColor,
                    onTap: controller.resetView,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _NavBtn extends StatelessWidget {
  const _NavBtn({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _CandleChartLeaf extends LeafRenderObjectWidget {
  const _CandleChartLeaf({
    super.key,
    required this.controller,
    required this.theme,
    required this.devicePixelRatio,
    this.compareController,
    this.onRenderDetails,
  });

  final CandleChartController controller;
  final FintechChartTheme theme;
  final double devicePixelRatio;
  final CompareSymbolController? compareController;
  final CandleRenderDetailsCallback? onRenderDetails;

  @override
  RenderCandleChart createRenderObject(BuildContext context) {
    return RenderCandleChart(
      controller: controller,
      theme: theme,
      devicePixelRatio: devicePixelRatio,
      compareController: compareController,
      onRenderDetails: onRenderDetails,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCandleChart renderObject,
  ) {
    renderObject
      ..controller = controller
      ..theme = theme
      ..devicePixelRatio = devicePixelRatio
      ..compareController = compareController
      ..onRenderDetails = onRenderDetails;
  }
}

class _GuardedDoubleTapGestureRecognizer extends DoubleTapGestureRecognizer {
  _GuardedDoubleTapGestureRecognizer({required this.shouldAllowPointer});

  final bool Function(PointerDownEvent event) shouldAllowPointer;

  @override
  bool isPointerAllowed(PointerDownEvent event) {
    if (!shouldAllowPointer(event)) return false;
    return super.isPointerAllowed(event);
  }
}
