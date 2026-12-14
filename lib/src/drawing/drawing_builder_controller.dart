import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../core/chart_coordinates.dart';
import '../rendering/render_base_chart.dart';
import '../utils/frame_safe_notifier.dart';
import 'chart_draw_controller.dart';
import 'drawing_models.dart';
import 'drawing_types.dart';
import 'magnet_resolver.dart';
import 'step_strategy.dart';

/// Coordinates multi-step interactive drawing creation using
/// [DrawingBuilderStepStrategy], [ChartMagnetResolver], and [ChartDrawController].
class ChartDrawingBuilderController extends ChangeNotifier
    with FrameSafeNotifier {
  /// Creates a [ChartDrawingBuilderController].
  ChartDrawingBuilderController({
    required this.drawController,
    DrawingType initialTool = DrawingType.pointerCursor,
    this._magnetMode = ChartMagnetMode.off,
    this._defaultStyle = const DrawingStyle(),
  }) : _activeTool = initialTool;

  /// Target drawing store controller where completed drawings are committed.
  final ChartDrawController drawController;

  DrawingType _activeTool;
  ChartMagnetMode _magnetMode;
  DrawingStyle _defaultStyle;

  final List<DrawingAnchorPoint> _draftAnchors = <DrawingAnchorPoint>[];
  MagnetResolution? _previewResolution;
  bool _stayInTool = false;
  bool _freehandActive = false;
  Offset? _lastSampledBrushOffset;

  /// Active toolbar tool (`pointerCursor`, `crosshair`, or a drawing tool).
  DrawingType get activeTool => _activeTool;

  /// Active magnet snapping mode.
  ChartMagnetMode get magnetMode => _magnetMode;

  /// Default style applied to newly created drawings.
  DrawingStyle get defaultStyle => _defaultStyle;

  /// Whether a drawing tool (not a cursor tool) is currently selected.
  bool get isBuilding => !_activeTool.isCursorTool;

  /// Strategy for [_activeTool], or `null` when a cursor tool is active.
  DrawingBuilderStepStrategy? get activeStrategy =>
      DrawingStepStrategyRegistry.strategyFor(_activeTool);

  /// Anchors already placed for the in-progress drawing.
  List<DrawingAnchorPoint> get draftAnchors =>
      List<DrawingAnchorPoint>.unmodifiable(_draftAnchors);

  /// Current magnet-resolved preview point at pointer hover/drag.
  MagnetResolution? get previewResolution => _previewResolution;

  /// Whether to keep the tool active after committing instead of reverting to
  /// [DrawingType.pointerCursor].
  bool get stayInTool => _stayInTool;

  /// Human-readable guidance text for the active step, or `null` when idle.
  String? get stepPrompt => activeStrategy?.stepPrompt(_draftAnchors.length);

  /// Selects [tool] and clears any unfinished draft anchors.
  void selectTool(DrawingType tool) {
    if (_activeTool == tool && _draftAnchors.isEmpty) return;
    _activeTool = tool;
    _draftAnchors.clear();
    _previewResolution = null;
    _freehandActive = false;
    _lastSampledBrushOffset = null;
    if (!tool.isCursorTool) {
      drawController.selectDrawing(null);
    }
    notifyListenersFrameSafe();
  }

  /// Sets [magnetMode].
  void setMagnetMode(ChartMagnetMode mode) {
    if (_magnetMode == mode) return;
    _magnetMode = mode;
    notifyListenersFrameSafe();
  }

  /// Toggles whether placing a drawing stays in the current tool.
  void setStayInTool(bool value) {
    if (_stayInTool == value) return;
    _stayInTool = value;
    notifyListenersFrameSafe();
  }

  /// Updates the default style used for newly placed drawings.
  void setDefaultStyle(DrawingStyle style) {
    _defaultStyle = style;
    notifyListenersFrameSafe();
  }

  /// Updates the live preview anchor from [localPosition] (e.g. mouse hover
  /// or finger drag).
  void updatePreview(
    Offset localPosition,
    CandleChartRenderDetails details,
  ) {
    final strategy = activeStrategy;
    if (strategy == null || !details.plotRect.contains(localPosition)) {
      if (_previewResolution != null) {
        _previewResolution = null;
        notifyListenersFrameSafe();
      }
      return;
    }

    if (_freehandActive && strategy.isFreehandStroke) {
      _sampleBrushPoint(localPosition, details.mapper);
      return;
    }

    _previewResolution = ChartMagnetResolver.resolve(
      rawLocalOffset: localPosition,
      mapper: details.mapper,
      mode: _magnetMode,
    );
    notifyListenersFrameSafe();
  }

  /// Places an anchor point at [localPosition] for step-based tools.
  ///
  /// Returns the committed [ChartDrawingData] if this placement completed the
  /// drawing, or `null` if more steps remain.
  ChartDrawingData? placePoint(
    Offset localPosition,
    CandleChartRenderDetails details,
  ) {
    final strategy = activeStrategy;
    if (strategy == null || !details.plotRect.contains(localPosition)) {
      return null;
    }

    final resolved = ChartMagnetResolver.resolve(
      rawLocalOffset: localPosition,
      mapper: details.mapper,
      mode: _magnetMode,
    );
    _draftAnchors.add(resolved.anchor);
    _previewResolution = resolved;

    if (strategy.shouldCommitAfterAdd(_draftAnchors.length)) {
      return _commitDraft();
    }

    notifyListenersFrameSafe();
    return null;
  }

  /// Begins a freehand brush stroke at [localPosition].
  void startFreehandStroke(
    Offset localPosition,
    CandleChartRenderDetails details,
  ) {
    final strategy = activeStrategy;
    if (strategy == null ||
        !strategy.isFreehandStroke ||
        !details.plotRect.contains(localPosition)) {
      return;
    }
    _draftAnchors.clear();
    _freehandActive = true;
    _lastSampledBrushOffset = localPosition;
    _draftAnchors.add(
      DrawingBarCoordinates.fromScreenOffset(localPosition, details.mapper),
    );
    notifyListenersFrameSafe();
  }

  /// Completes a freehand brush stroke or an open-ended multi-point [DrawingType.path].
  ChartDrawingData? finishMultiPoint() {
    final strategy = activeStrategy;
    if (strategy == null) return null;
    _freehandActive = false;
    _lastSampledBrushOffset = null;

    final minPts =
        strategy is MultiPointDrawingStepStrategy ? strategy.minPoints : 2;
    if (_draftAnchors.length < minPts) {
      _draftAnchors.clear();
      _previewResolution = null;
      notifyListenersFrameSafe();
      return null;
    }
    return _commitDraft();
  }

  /// Removes the most recently placed draft anchor during multi-step placement.
  ///
  /// Returns `true` if a draft anchor was removed.
  bool undoDraftStep() {
    if (_draftAnchors.isEmpty) return false;
    _draftAnchors.removeLast();
    if (_draftAnchors.isEmpty) {
      _freehandActive = false;
      _lastSampledBrushOffset = null;
    }
    notifyListenersFrameSafe();
    return true;
  }

  /// Cancels any unfinished draft and returns to [DrawingType.pointerCursor].
  void cancel() {
    _draftAnchors.clear();
    _previewResolution = null;
    _freehandActive = false;
    _lastSampledBrushOffset = null;
    _activeTool = DrawingType.pointerCursor;
    notifyListenersFrameSafe();
  }

  /// Builds a temporary preview [ChartDrawingData] combining placed anchors and
  /// the current hover/drag preview point (if any).
  ChartDrawingData? buildPreviewDrawing() {
    if (!isBuilding || _draftAnchors.isEmpty) return null;
    final anchors = <DrawingAnchorPoint>[
      ..._draftAnchors,
      if (_previewResolution != null && !_freehandActive)
        _previewResolution!.anchor,
    ];
    return ChartDrawingData(
      id: '__preview__',
      type: _activeTool,
      anchors: anchors,
      style: _defaultStyle,
    );
  }

  void _sampleBrushPoint(
    Offset localPosition,
    ChartCoordinateMapper mapper,
  ) {
    final last = _lastSampledBrushOffset;
    if (last != null && (localPosition - last).distance < 4.0) return;
    _lastSampledBrushOffset = localPosition;
    _draftAnchors.add(
      DrawingBarCoordinates.fromScreenOffset(localPosition, mapper),
    );
    notifyListenersFrameSafe();
  }

  ChartDrawingData _commitDraft() {
    final committed = drawController.addDrawing(
      ChartDrawingData(
        id: drawController.generateId(_activeTool),
        type: _activeTool,
        anchors: List<DrawingAnchorPoint>.unmodifiable(_draftAnchors),
        style: _defaultStyle,
      ),
    );
    _draftAnchors.clear();
    _previewResolution = null;
    _freehandActive = false;
    _lastSampledBrushOffset = null;
    if (!_stayInTool) {
      _activeTool = DrawingType.pointerCursor;
    }
    notifyListenersFrameSafe();
    return committed;
  }
}
