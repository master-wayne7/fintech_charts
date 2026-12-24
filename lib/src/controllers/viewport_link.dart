import 'dart:math' as math;
import 'dart:ui';

import '../core/chart_coordinates.dart';
import 'candle_chart_controller.dart';

/// Keeps the horizontal position and zoom of several charts aligned by date.
///
/// When one linked chart is panned or zoomed, the others move so the same date
/// sits at their right edge, regardless of how much history each has loaded.
class ViewportLink {
  final Map<CandleChartController, VoidCallback> _listeners =
      <CandleChartController, VoidCallback>{};
  final Map<CandleChartController, _ViewportPosition> _positions =
      <CandleChartController, _ViewportPosition>{};
  bool _enabled = false;
  bool _applying = false;

  /// Sets the linked [controllers]. Aligns them to [source] when linking is
  /// switched on or a chart joins.
  void update({
    required Iterable<CandleChartController> controllers,
    required bool enabled,
    required CandleChartController? source,
  }) {
    final next = controllers.toSet();
    for (final old in _listeners.keys.toList()) {
      if (next.contains(old)) continue;
      old.removeListener(_listeners.remove(old)!);
      _positions.remove(old);
    }
    var joined = false;
    for (final controller in next) {
      if (_listeners.containsKey(controller)) continue;
      void listener() => _onChanged(controller);
      controller.addListener(listener);
      _listeners[controller] = listener;
      _positions[controller] = _ViewportPosition.of(controller);
      joined = true;
    }
    final realign = enabled && (joined || !_enabled);
    _enabled = enabled;
    if (realign && source != null) _alignTo(source);
  }

  /// Stops listening to all charts.
  void dispose() {
    for (final entry in _listeners.entries) {
      entry.key.removeListener(entry.value);
    }
    _listeners.clear();
    _positions.clear();
  }

  void _onChanged(CandleChartController source) {
    if (_applying) return;
    final previous = _positions[source];
    final current = _ViewportPosition.of(source);
    _positions[source] = current;
    // Live ticks and loaded history also notify. Only a real move may steer
    // the other charts.
    if (!_enabled || (previous != null && !current.movedFrom(previous))) return;
    _alignTo(source);
  }

  void _alignTo(CandleChartController source) {
    _applying = true;
    try {
      for (final target in _listeners.keys) {
        if (identical(target, source)) continue;
        target.setViewportPosition(
          rightBarIndex: alignedRightBarIndex(source, target),
          barSpacing: source.barSpacing,
        );
        _positions[target] = _ViewportPosition.of(target);
      }
    } finally {
      _applying = false;
    }
  }

  /// Right-edge bar index at which [target] shows the same date as [source],
  /// or `null` when either chart is empty.
  static double? alignedRightBarIndex(
    CandleChartController source,
    CandleChartController target,
  ) {
    final candles = target.displayCandles;
    final edge = _ViewportPosition.of(source);
    final timeMs = edge.timeMs;
    if (timeMs == null || candles.isEmpty) return null;

    // Prices are irrelevant here; only the X mapping is used.
    const viewport = ChartViewport(
      plotRect: Rect.fromLTWH(0, 0, 100, 100),
      rightBarIndex: 0,
      barSpacing: 1,
      minPrice: 0,
      maxPrice: 1,
    );
    final mapper = ChartCoordinateMapper(
      candles: candles,
      viewport: viewport,
      timeframe: target.timeframe,
      marketHours: target.marketHours,
    );
    // Whitespace is carried over as bars, since charts may disagree on which
    // future hours are tradable.
    return viewport.barIndexForX(mapper.xOffsetByTime(timeMs)) +
        edge.whitespaceBars *
            source.timeframe.durationMs /
            target.timeframe.durationMs;
  }
}

/// Where a chart's right edge sits, as a date plus bars past the last candle.
class _ViewportPosition {
  const _ViewportPosition({
    required this.rightBarIndex,
    required this.barSpacing,
    required this.timeMs,
    required this.whitespaceBars,
  });

  factory _ViewportPosition.of(CandleChartController chart) {
    final candles = chart.displayCandles;
    final right = chart.rightBarIndex;
    int? timeMs;
    var whitespace = 0.0;
    if (candles.isNotEmpty) {
      final edge = right.clamp(0.0, candles.length - 1.0);
      final index = edge.floor();
      final from = candles[index].timestampMs;
      final to = candles[math.min(index + 1, candles.length - 1)].timestampMs;
      timeMs = from + ((to - from) * (edge - index)).round();
      whitespace = right - edge;
    }
    return _ViewportPosition(
      rightBarIndex: right,
      barSpacing: chart.barSpacing,
      timeMs: timeMs,
      whitespaceBars: whitespace,
    );
  }

  final double rightBarIndex;
  final double barSpacing;
  final int? timeMs;
  final double whitespaceBars;

  bool movedFrom(_ViewportPosition other) {
    if ((barSpacing - other.barSpacing).abs() > 1e-6) return true;
    // Prepending history shifts the index but not the date; appending a bar
    // while scrolled back changes neither.
    return (rightBarIndex - other.rightBarIndex).abs() > 1e-6 &&
        (timeMs != other.timeMs ||
            (whitespaceBars - other.whitespaceBars).abs() > 1e-6);
  }
}
