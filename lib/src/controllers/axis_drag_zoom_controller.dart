import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../controllers/candle_chart_controller.dart';
import '../models/chart_theme.dart';

/// Active drag target region on the chart.
enum DragAxisType {
  /// Main candlestick plot area.
  plot,

  /// Right price Y-axis column.
  yAxis,

  /// Bottom time X-axis strip.
  xAxis,
}

/// Coordinates X/Y axis drag-zooming and inertial momentum scrolling for a
/// [CandleChartController].
class AxisDragZoomController {
  /// Creates an [AxisDragZoomController].
  AxisDragZoomController({
    required this.controller,
    required this._vsync,
    this.decelerationFriction = 0.035,
    this.onMomentumEnded,
  });

  /// Target chart controller.
  final CandleChartController controller;

  /// Exponential drag coefficient used by [FrictionSimulation].
  final double decelerationFriction;

  /// Optional callback invoked when active momentum scrolling stops.
  final VoidCallback? onMomentumEnded;

  final TickerProvider _vsync;
  Ticker? _momentumTicker;
  FrictionSimulation? _momentumSim;
  double _lastSimPosition = 0.0;
  double _activePlotWidth = 400.0;

  /// Whether an inertial momentum scroll is currently active.
  bool get isMomentumActive => _momentumTicker?.isActive ?? false;

  /// Determines which [DragAxisType] contains [localPosition].
  static DragAxisType hitRegion({
    required Offset localPosition,
    required Rect plotRect,
    required Rect yAxisRect,
    required Rect xAxisRect,
  }) {
    if (yAxisRect.contains(localPosition)) return DragAxisType.yAxis;
    if (xAxisRect.contains(localPosition)) return DragAxisType.xAxis;
    return DragAxisType.plot;
  }

  /// Applies an incremental drag delta [delta] on [region].
  void applyDrag({
    required DragAxisType region,
    required Offset delta,
    required Rect plotRect,
  }) {
    switch (region) {
      case DragAxisType.yAxis:
        // Dragging upward on Y-axis expands/zooms in price scale; downward
        // compresses price scale.
        final factor = math.exp(-delta.dy * 0.008);
        controller.zoomY(factor, plotRect: plotRect);
      case DragAxisType.xAxis:
        // Dragging left on X-axis zooms in (wider candles), right zooms out.
        final factor = math.exp(-delta.dx * 0.006);
        controller.zoomX(
          factor,
          plotRect: plotRect,
          focalX: plotRect.right,
        );
      case DragAxisType.plot:
        controller.scrollByPixels(delta.dx, plotWidth: plotRect.width);
        if (controller.config.panMode == ChartPanMode.free &&
            !controller.autoScaleY &&
            delta.dy.abs() > 0) {
          controller.panYByPixels(delta.dy, plotRect: plotRect);
        }
    }
  }

  /// Starts inertial horizontal deceleration from [velocityPxPerSec].
  void startMomentumScroll({
    required double velocityPxPerSec,
    required double plotWidth,
  }) {
    cancelMomentumScroll();
    if (!controller.config.enableMomentumScroll ||
        controller.config.panMode == ChartPanMode.locked ||
        velocityPxPerSec.abs() < 40.0 ||
        !velocityPxPerSec.isFinite) {
      return;
    }

    _activePlotWidth = math.max(1.0, plotWidth);
    _lastSimPosition = 0.0;
    _momentumSim = FrictionSimulation(
      decelerationFriction,
      0.0,
      velocityPxPerSec,
      tolerance: const Tolerance(velocity: 15.0),
    );
    _momentumTicker ??= _vsync.createTicker(_onMomentumTick);
    _momentumTicker!.start();
  }

  /// Immediately stops any active inertial scroll simulation.
  void cancelMomentumScroll() {
    final wasActive = _momentumTicker?.isActive ?? false;
    _momentumTicker?.stop();
    _momentumSim = null;
    if (wasActive) {
      onMomentumEnded?.call();
    }
  }

  void _onMomentumTick(Duration elapsed) {
    final sim = _momentumSim;
    if (sim == null) {
      cancelMomentumScroll();
      return;
    }

    final t = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final pos = sim.x(t);
    final dx = pos - _lastSimPosition;
    _lastSimPosition = pos;

    if (dx.abs() > 1e-4) {
      controller.scrollByPixels(dx, plotWidth: _activePlotWidth);
    }

    if (sim.isDone(t)) {
      cancelMomentumScroll();
    }
  }

  /// Releases the internal [Ticker].
  void dispose() {
    _momentumTicker?.dispose();
    _momentumTicker = null;
    _momentumSim = null;
  }
}
