import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../controllers/candle_chart_controller.dart';
import '../core/candle_pixel_grid.dart';
import '../core/chart_coordinates.dart';
import '../models/chart_theme.dart';

/// Snapshot of geometry and coordinate state produced by `RenderCandleChart`
/// during each paint pass for downstream overlays (crosshair, drawings, trade
/// markers).
class CandleChartRenderDetails {
  /// Creates [CandleChartRenderDetails].
  const CandleChartRenderDetails({
    required this.size,
    required this.plotRect,
    required this.yAxisRect,
    required this.xAxisRect,
    required this.viewport,
    required this.mapper,
    required this.pixelLayout,
  });

  /// Total render box size.
  final Size size;

  /// Plot area excluding right Y-axis and bottom X-axis.
  final Rect plotRect;

  /// Right Y-axis rectangle.
  final Rect yAxisRect;

  /// Bottom X-axis rectangle.
  final Rect xAxisRect;

  /// Active coordinate viewport.
  final ChartViewport viewport;

  /// Bound coordinate mapper.
  final ChartCoordinateMapper mapper;

  /// Device-pixel-snapped candle geometry metrics.
  final CandlePixelLayout pixelLayout;
}

/// Base [RenderBox] for chart canvases that repaint directly via controller
/// listeners without triggering widget-tree rebuilds.
abstract class RenderBaseChart extends RenderBox {
  /// Creates a [RenderBaseChart].
  RenderBaseChart({
    required this._controller,
    required this._theme,
    required this._devicePixelRatio,
  });

  CandleChartController _controller;
  FintechChartTheme _theme;
  double _devicePixelRatio;

  /// Active chart controller.
  CandleChartController get controller => _controller;
  set controller(CandleChartController value) {
    if (identical(_controller, value)) return;
    if (attached) {
      _controller.removeListener(onControllerChanged);
    }
    _controller = value;
    if (attached) {
      _controller.addListener(onControllerChanged);
    }
    markNeedsPaint();
  }

  /// Active chart theme.
  FintechChartTheme get theme => _theme;
  set theme(FintechChartTheme value) {
    if (_theme == value) return;
    _theme = value;
    markNeedsPaint();
  }

  /// Effective device pixel ratio for pixel-grid alignment.
  double get devicePixelRatio => _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  /// Called when [controller] notifies listeners.
  @protected
  void onControllerChanged() {
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _controller.addListener(onControllerChanged);
  }

  @override
  void detach() {
    _controller.removeListener(onControllerChanged);
    super.detach();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
  }

  @override
  bool hitTestSelf(Offset position) => true;
}
