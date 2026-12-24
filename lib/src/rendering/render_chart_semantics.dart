import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../controllers/crosshair_controller.dart';
import '../models/candle.dart';
import '../utils/chart_semantics_text.dart';

/// Limits semantics refreshes caused by live ticks and panning, so streaming
/// data does not flood the platform accessibility bridge every frame.
mixin ThrottledSemanticsUpdate on RenderBox {
  /// Minimum delay before a tick-driven change reaches assistive technology.
  static const Duration interval = Duration(seconds: 1);

  Timer? _semanticsTimer;

  /// Requests a semantics refresh within [interval]. No-op while no assistive
  /// technology is active.
  void scheduleSemanticsUpdate() {
    if (_semanticsTimer != null || owner?.semanticsOwner == null) return;
    _semanticsTimer = Timer(interval, () {
      _semanticsTimer = null;
      if (attached) markNeedsSemanticsUpdate();
    });
  }

  @override
  void detach() {
    _semanticsTimer?.cancel();
    _semanticsTimer = null;
    super.detach();
  }
}

/// Exposes the painted candle series as one adjustable semantics node: a
/// summary label, the current candle as its value, and increase/decrease
/// actions stepping through candles.
class ChartSemantics extends SingleChildRenderObjectWidget {
  /// Creates a [ChartSemantics].
  const ChartSemantics({
    super.key,
    required this.controller,
    required this.crossHairController,
    this.symbolLabel,
    this.onStep,
    this.onReturnToLatest,
    super.child,
  });

  /// Chart controller supplying the described series.
  final CandleChartController controller;

  /// Crosshair controller supplying the inspected candle.
  final CrossHairController crossHairController;

  /// Optional symbol name used in the summary.
  final String? symbolLabel;

  /// Moves the inspected candle by a signed bar count. `null` disables
  /// stepping.
  final ValueChanged<int>? onStep;

  /// Stops inspecting and returns to the live candle.
  final VoidCallback? onReturnToLatest;

  @override
  RenderChartSemantics createRenderObject(BuildContext context) {
    return RenderChartSemantics(
      controller: controller,
      crossHairController: crossHairController,
      symbolLabel: symbolLabel,
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      onStep: onStep,
      onReturnToLatest: onReturnToLatest,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderChartSemantics renderObject,
  ) {
    renderObject.update(
      controller: controller,
      crossHairController: crossHairController,
      symbolLabel: symbolLabel,
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      onStep: onStep,
      onReturnToLatest: onReturnToLatest,
    );
  }
}

/// Render object backing [ChartSemantics].
class RenderChartSemantics extends RenderProxyBox
    with ThrottledSemanticsUpdate {
  /// Creates a [RenderChartSemantics].
  RenderChartSemantics({
    required this._controller,
    required this._crossHairController,
    required this._textDirection,
    this._symbolLabel,
    this._onStep,
    this._onReturnToLatest,
  });

  CandleChartController _controller;
  CrossHairController _crossHairController;
  TextDirection _textDirection;
  String? _symbolLabel;
  ValueChanged<int>? _onStep;
  VoidCallback? _onReturnToLatest;

  Candle? _lastCandle;
  bool _lastStepped = false;

  /// Applies new widget configuration.
  void update({
    required CandleChartController controller,
    required CrossHairController crossHairController,
    required TextDirection textDirection,
    required String? symbolLabel,
    required ValueChanged<int>? onStep,
    required VoidCallback? onReturnToLatest,
  }) {
    if (!identical(_controller, controller)) {
      if (attached) {
        _controller.removeListener(scheduleSemanticsUpdate);
        controller.addListener(scheduleSemanticsUpdate);
      }
      _controller = controller;
    }
    if (!identical(_crossHairController, crossHairController)) {
      if (attached) {
        _crossHairController.removeListener(_onCrossHairChanged);
        crossHairController.addListener(_onCrossHairChanged);
      }
      _crossHairController = crossHairController;
    }
    _textDirection = textDirection;
    _symbolLabel = symbolLabel;
    _onStep = onStep;
    _onReturnToLatest = onReturnToLatest;
    markNeedsSemanticsUpdate();
  }

  void _onCrossHairChanged() {
    final state = _crossHairController.state;
    if (state.snappedCandle == _lastCandle && state.isStepped == _lastStepped) {
      return;
    }
    final immediate = state.isStepped || _lastStepped;
    _lastCandle = state.snappedCandle;
    _lastStepped = state.isStepped;
    // Pointer hover crosses many candles per second; stepping is deliberate.
    if (immediate) {
      markNeedsSemanticsUpdate();
    } else {
      scheduleSemanticsUpdate();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _controller.addListener(scheduleSemanticsUpdate);
    _crossHairController.addListener(_onCrossHairChanged);
  }

  @override
  void detach() {
    _controller.removeListener(scheduleSemanticsUpdate);
    _crossHairController.removeListener(_onCrossHairChanged);
    super.detach();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..textDirection = _textDirection
      ..label = ChartSemanticsText.summary(_controller, _symbolLabel);

    final candles = _controller.displayCandles;
    final index = _crossHairController.resolveCandleIndex(candles);
    if (index < 0) return;
    String read(int i) => ChartSemanticsText.candle(_controller, candles[i]);
    config.value = read(index);

    final onStep = _onStep;
    if (onStep == null ||
        _crossHairController.trackingMode == CrossHairTrackingMode.none) {
      return;
    }
    config.isSlider = true;
    if (index < candles.length - 1) {
      config
        ..increasedValue = read(index + 1)
        ..onIncrease = () => onStep(1);
    }
    if (index > 0) {
      config
        ..decreasedValue = read(index - 1)
        ..onDecrease = () => onStep(-1);
    }
    final onReturn = _onReturnToLatest;
    if (onReturn != null && _crossHairController.state.isStepped) {
      config.customSemanticsActions = <CustomSemanticsAction, VoidCallback>{
        const CustomSemanticsAction(label: 'Return to latest candle'): onReturn,
      };
    }
  }
}
