import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../controllers/candle_chart_controller.dart';
import '../models/candle.dart';
import '../models/chart_type.dart';
import '../utils/frame_safe_notifier.dart';
import 'indicator_calculator.dart';
import 'indicator_models.dart';

/// Manages active chart indicators, caches their calculated [IndicatorOutput]s
/// across pan/zoom frames, and recomputes cleanly when source candles or
/// indicator configurations change.
class IndicatorController extends ChangeNotifier with FrameSafeNotifier {
  /// Creates an [IndicatorController] bound to [chartController].
  IndicatorController({
    required this._chartController,
    List<IndicatorInstanceConfig> initialIndicators =
        const <IndicatorInstanceConfig>[],
  }) {
    _configs.addAll(initialIndicators);
    _chartController.addListener(_onChartChanged);
    _captureCandleSignature();
    _recomputeAll();
  }

  CandleChartController _chartController;
  final List<IndicatorInstanceConfig> _configs = <IndicatorInstanceConfig>[];
  final Map<String, IndicatorOutput> _outputs = <String, IndicatorOutput>{};
  final Map<String, Object?> _incrementalStates = <String, Object?>{};
  final Map<String, IndicatorOutput> _customOutputs =
      <String, IndicatorOutput>{};
  final Map<String, double> _customSubChartHeights = <String, double>{};

  int _idCounter = 1;

  /// Beyond this many new bars, one full recompute beats replaying each bar.
  static const int _maxReplayedBars = 16;

  int _lastCandleCount = -1;
  int _lastHistoryRevision = -1;
  Candle? _lastTailCandle;
  Candle? _lastHeadCandle;
  CandleChartType? _lastChartType;
  int _incrementalUpdateCount = 0;
  int _fullRecomputeCount = 0;

  /// Diagnostic counter of $O(1)$ / $O(P)$ incremental tail updates.
  int get incrementalUpdateCount => _incrementalUpdateCount;

  /// Diagnostic counter of full-series indicator recomputes.
  int get fullRecomputeCount => _fullRecomputeCount;

  /// Bound chart controller.
  CandleChartController get chartController => _chartController;

  /// Replaces the bound [CandleChartController].
  void attachChartController(CandleChartController controller) {
    if (identical(_chartController, controller)) return;
    _chartController.removeListener(_onChartChanged);
    _chartController = controller;
    _chartController.addListener(_onChartChanged);
    _captureCandleSignature();
    _recomputeAll();
    notifyListenersFrameSafe();
  }

  /// All configured indicators (visible and hidden).
  List<IndicatorInstanceConfig> get configs =>
      List<IndicatorInstanceConfig>.unmodifiable(_configs);

  /// Total active built-in configs and custom script outputs.
  int get totalCount => _configs.length + _customOutputs.length;

  /// Active overlay indicator outputs (`visible == true`), including custom
  /// script overlays.
  List<IndicatorOutput> get overlayOutputs {
    final result = <IndicatorOutput>[];
    for (final c in _configs) {
      if (!c.visible || c.type.defaultPlacement != IndicatorPlacement.overlay) {
        continue;
      }
      final out = _outputs[c.id];
      if (out != null) result.add(out);
    }
    for (final custom in _customOutputs.values) {
      if (custom.placement == IndicatorPlacement.overlay) {
        result.add(custom);
      }
    }
    return List<IndicatorOutput>.unmodifiable(result);
  }

  /// Active sub-chart indicator configs (`visible == true`), including custom
  /// script sub-panes.
  List<IndicatorInstanceConfig> get subChartConfigs {
    final list = <IndicatorInstanceConfig>[
      ..._configs.where(
        (c) =>
            c.visible && c.type.defaultPlacement == IndicatorPlacement.subchart,
      ),
      for (final custom in _customOutputs.values)
        if (custom.placement == IndicatorPlacement.subchart)
          IndicatorInstanceConfig(
            id: custom.instanceId,
            type: custom.type,
            subChartHeight: _customSubChartHeights[custom.instanceId] ?? 110.0,
          ),
    ];
    return List<IndicatorInstanceConfig>.unmodifiable(list);
  }

  /// Cached [IndicatorOutput] for [id], or `null`.
  IndicatorOutput? outputFor(String id) => _outputs[id] ?? _customOutputs[id];

  /// Registers or updates a custom [IndicatorOutput] (e.g. from `ScriptEngine`).
  void setCustomOutput(
    IndicatorOutput output, {
    double subChartHeight = 110.0,
  }) {
    _customOutputs[output.instanceId] = output;
    if (output.placement == IndicatorPlacement.subchart) {
      _customSubChartHeights.putIfAbsent(
        output.instanceId,
        () => subChartHeight.clamp(60.0, 360.0).toDouble(),
      );
    }
    notifyListenersFrameSafe();
  }

  /// Removes a previously registered custom script output [id].
  void removeCustomOutput(String id) {
    final removed = _customOutputs.remove(id) != null;
    _customSubChartHeights.remove(id);
    if (removed) notifyListenersFrameSafe();
  }

  /// Generates a unique indicator instance ID.
  String generateId(IndicatorType type) =>
      '${type.name}_${_idCounter++}_${DateTime.now().microsecondsSinceEpoch}';

  /// Adds an indicator with default settings for [type] and computes it.
  IndicatorInstanceConfig addIndicator(IndicatorType type) {
    final cfg = IndicatorInstanceConfig.defaults(type, id: generateId(type));
    _configs.add(cfg);
    _outputs[cfg.id] = IndicatorCalculator.compute(
      config: cfg,
      candles: _chartController.displayCandles,
      incrementalCache: _incrementalStates,
    );
    notifyListenersFrameSafe();
    return cfg;
  }

  /// Adds a pre-built [config].
  void addConfig(IndicatorInstanceConfig config) {
    _configs.add(config);
    _outputs[config.id] = IndicatorCalculator.compute(
      config: config,
      candles: _chartController.displayCandles,
      incrementalCache: _incrementalStates,
    );
    notifyListenersFrameSafe();
  }

  /// Updates an existing indicator configuration and recomputes its output.
  void updateIndicator(IndicatorInstanceConfig updated) {
    final idx = _configs.indexWhere((c) => c.id == updated.id);
    if (idx < 0) return;
    _configs[idx] = updated;
    _incrementalStates.remove(updated.id);
    _outputs[updated.id] = IndicatorCalculator.compute(
      config: updated,
      candles: _chartController.displayCandles,
      incrementalCache: _incrementalStates,
    );
    notifyListenersFrameSafe();
  }

  /// All main-pane overlay configs (including temporarily hidden ones).
  List<IndicatorInstanceConfig> get overlayConfigs =>
      List<IndicatorInstanceConfig>.unmodifiable(
        _configs.where(
          (c) => c.type.defaultPlacement == IndicatorPlacement.overlay,
        ),
      );

  /// Removes indicator [id].
  void removeIndicator(String id) {
    final removed = _configs.any((c) => c.id == id);
    if (removed) {
      _configs.removeWhere((c) => c.id == id);
      _outputs.remove(id);
      _incrementalStates.remove(id);
      notifyListenersFrameSafe();
      return;
    }
    removeCustomOutput(id);
  }

  /// Toggles visibility of indicator [id].
  void toggleVisibility(String id) {
    final idx = _configs.indexWhere((c) => c.id == id);
    if (idx < 0) return;
    _configs[idx] = _configs[idx].copyWith(visible: !_configs[idx].visible);
    notifyListenersFrameSafe();
  }

  /// Reorders an overlay indicator [id] up (`delta > 0`, forward) or down
  /// (`delta < 0`, backward) in visual paint order.
  bool moveOverlayOrder(String id, int delta) {
    final overlayIndices = <int>[
      for (var i = 0; i < _configs.length; i++)
        if (_configs[i].type.defaultPlacement == IndicatorPlacement.overlay) i,
    ];
    final pos = overlayIndices.indexWhere((idx) => _configs[idx].id == id);
    if (pos < 0) return false;
    final targetPos = (pos + delta).clamp(0, overlayIndices.length - 1);
    if (targetPos == pos) return false;
    final fromIdx = overlayIndices[pos];
    final toIdx = overlayIndices[targetPos];
    final item = _configs[fromIdx];
    _configs[fromIdx] = _configs[toIdx];
    _configs[toIdx] = item;
    notifyListenersFrameSafe();
    return true;
  }

  /// Reorders a visible sub-chart pane [id] up (`delta < 0`) or down (`delta > 0`).
  bool moveSubChart(String id, int delta) {
    final subIndices = <int>[
      for (var i = 0; i < _configs.length; i++)
        if (_configs[i].visible &&
            _configs[i].type.defaultPlacement == IndicatorPlacement.subchart)
          i,
    ];
    final pos = subIndices.indexWhere((idx) => _configs[idx].id == id);
    if (pos < 0) return false;
    final targetPos = (pos + delta).clamp(0, subIndices.length - 1);
    if (targetPos == pos) return false;
    final fromIdx = subIndices[pos];
    final toIdx = subIndices[targetPos];
    final item = _configs[fromIdx];
    _configs[fromIdx] = _configs[toIdx];
    _configs[toIdx] = item;
    notifyListenersFrameSafe();
    return true;
  }

  /// Updates the height of sub-chart [id], clamped to `[60, 360]`.
  void resizeSubChart(String id, double height) {
    final clamped = height.clamp(60.0, 360.0).toDouble();
    final idx = _configs.indexWhere((c) => c.id == id);
    if (idx >= 0) {
      if ((_configs[idx].subChartHeight - clamped).abs() < 0.25) return;
      _configs[idx] = _configs[idx].copyWith(subChartHeight: clamped);
      notifyListenersFrameSafe();
      return;
    }
    if (_customOutputs[id]?.placement == IndicatorPlacement.subchart) {
      final prev = _customSubChartHeights[id] ?? 110.0;
      if ((prev - clamped).abs() < 0.25) return;
      _customSubChartHeights[id] = clamped;
      notifyListenersFrameSafe();
    }
  }

  /// Applies [template], replacing existing indicators.
  void applyTemplate(IndicatorTemplate template) {
    _configs
      ..clear()
      ..addAll(template.indicators);
    _recomputeAll();
    notifyListenersFrameSafe();
  }

  /// Removes all built-in indicators and custom script outputs.
  void clearAll() {
    if (_configs.isEmpty && _customOutputs.isEmpty) return;
    _configs.clear();
    _outputs.clear();
    _incrementalStates.clear();
    _customOutputs.clear();
    _customSubChartHeights.clear();
    notifyListenersFrameSafe();
  }

  /// Serializes active indicator configs to JSON.
  String exportJson() =>
      jsonEncode(_configs.map((c) => c.toJson()).toList(growable: false));

  /// Restores indicator configs from JSON.
  void importJson(String jsonStr) {
    final decoded = jsonDecode(jsonStr) as List<dynamic>;
    _configs
      ..clear()
      ..addAll(
        decoded.cast<Map<String, dynamic>>().map(
          IndicatorInstanceConfig.fromJson,
        ),
      );
    _recomputeAll();
    notifyListenersFrameSafe();
  }

  void _onChartChanged() {
    if (!_hasCandleDataChanged()) return;

    final list = _chartController.displayCandles;
    final canIncrement =
        _configs.isNotEmpty &&
        list.isNotEmpty &&
        _lastCandleCount > 0 &&
        _chartController.chartType == _lastChartType &&
        _lastHeadCandle == list.first &&
        _chartController.historyRevision == _lastHistoryRevision &&
        _lastTailCandle != null &&
        list.length >= _lastCandleCount &&
        list.length <= _lastCandleCount + _maxReplayedBars &&
        list[_lastCandleCount - 1].timestampMs == _lastTailCandle!.timestampMs;

    if (canIncrement) {
      // Several changes can arrive in one frame. Settle the previous tail at
      // its final value first, then add each new bar in order.
      if (list[_lastCandleCount - 1] != _lastTailCandle) {
        _updateTail(list, _lastCandleCount, isAppend: false);
      }
      for (var n = _lastCandleCount + 1; n <= list.length; n++) {
        _updateTail(list, n, isAppend: true);
      }
      _incrementalUpdateCount++;
      _captureCandleSignature();
      notifyListenersFrameSafe();
      return;
    }

    _captureCandleSignature();
    _recomputeAll();
    notifyListenersFrameSafe();
  }

  /// Updates every output for the first [length] bars of [list].
  void _updateTail(List<Candle> list, int length, {required bool isAppend}) {
    final candles = length == list.length ? list : _CandlePrefix(list, length);
    for (final c in _configs) {
      final prev = _outputs[c.id];
      _outputs[c.id] = prev == null
          ? IndicatorCalculator.compute(
              config: c,
              candles: candles,
              incrementalCache: _incrementalStates,
            )
          : IndicatorCalculator.updateLastTick(
              config: c,
              candles: candles,
              previous: prev,
              isAppend: isAppend,
              incrementalCache: _incrementalStates,
            );
    }
  }

  bool _hasCandleDataChanged() {
    final list = _chartController.displayCandles;
    final tail = list.isEmpty ? null : list.last;
    final head = list.isEmpty ? null : list.first;
    return _chartController.historyRevision != _lastHistoryRevision ||
        list.length != _lastCandleCount ||
        tail != _lastTailCandle ||
        head != _lastHeadCandle ||
        _chartController.chartType != _lastChartType;
  }

  void _captureCandleSignature() {
    final list = _chartController.displayCandles;
    _lastCandleCount = list.length;
    _lastHistoryRevision = _chartController.historyRevision;
    _lastTailCandle = list.isEmpty ? null : list.last;
    _lastHeadCandle = list.isEmpty ? null : list.first;
    _lastChartType = _chartController.chartType;
  }

  void _recomputeAll() {
    _outputs.clear();
    _incrementalStates.clear();
    _fullRecomputeCount++;
    final candles = _chartController.displayCandles;
    for (final c in _configs) {
      _outputs[c.id] = IndicatorCalculator.compute(
        config: c,
        candles: candles,
        incrementalCache: _incrementalStates,
      );
    }
  }

  @override
  void dispose() {
    _chartController.removeListener(_onChartChanged);
    super.dispose();
  }
}

/// Read-only view of the first [length] candles, without copying.
class _CandlePrefix extends ListBase<Candle> {
  _CandlePrefix(this._source, this.length);

  final List<Candle> _source;

  @override
  final int length;

  @override
  Candle operator [](int index) =>
      _source[RangeError.checkValidIndex(index, this)];

  @override
  set length(int value) => throw UnsupportedError('Read-only view');

  @override
  void operator []=(int index, Candle value) =>
      throw UnsupportedError('Read-only view');
}
