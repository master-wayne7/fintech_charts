import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../models/candle.dart';
import '../utils/frame_safe_notifier.dart';

/// Immutable comparison symbol series overlaid on `FintechCandleChart`.
class CompareSymbolSeries {
  /// Creates a [CompareSymbolSeries].
  const CompareSymbolSeries({
    required this.id,
    required this.symbol,
    required this.candles,
    this.color = const Color(0xFFA855F7),
    this.strokeWidth = 1.6,
    this.visible = true,
    this.normalizeToPercentage = true,
  });

  /// Unique series identifier.
  final String id;

  /// Human-readable ticker label shown on the chart legend & Data Window.
  final String symbol;

  /// Chronologically sorted comparison candles.
  final List<Candle> candles;

  /// Plot line color.
  final Color color;

  /// Plot line thickness in logical pixels.
  final double strokeWidth;

  /// Whether this comparison overlay is visible on the chart.
  final bool visible;

  /// When `true` (default), compares percentage return anchored to the first
  /// visible primary bar so differently priced instruments align cleanly.
  final bool normalizeToPercentage;

  /// Returns a copy with updated visual/state fields.
  CompareSymbolSeries copyWith({
    String? symbol,
    List<Candle>? candles,
    Color? color,
    double? strokeWidth,
    bool? visible,
    bool? normalizeToPercentage,
  }) {
    return CompareSymbolSeries(
      id: id,
      symbol: symbol ?? this.symbol,
      candles: candles ?? this.candles,
      color: color ?? this.color,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      visible: visible ?? this.visible,
      normalizeToPercentage:
          normalizeToPercentage ?? this.normalizeToPercentage,
    );
  }

  /// Looks up the close price at or immediately prior to [timestampMs] in
  /// $O(\log N)$ time, or `null` if [candles] is empty or starts later.
  double? closeAtOrBefore(int timestampMs) {
    if (candles.isEmpty) return null;
    if (timestampMs < candles.first.timestampMs) return candles.first.close;
    var lo = 0;
    var hi = candles.length - 1;
    var best = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final ts = candles[mid].timestampMs;
      if (ts == timestampMs) return candles[mid].close;
      if (ts < timestampMs) {
        best = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return best >= 0 ? candles[best].close : null;
  }
}

/// Manages one or more overlay comparison instruments on a candlestick chart.
class CompareSymbolController extends ChangeNotifier with FrameSafeNotifier {
  /// Creates a [CompareSymbolController].
  CompareSymbolController({
    List<CompareSymbolSeries> initialSeries = const <CompareSymbolSeries>[],
  }) : _series = List<CompareSymbolSeries>.of(initialSeries);

  final List<CompareSymbolSeries> _series;

  /// Unmodifiable list of attached comparison series.
  List<CompareSymbolSeries> get series =>
      List<CompareSymbolSeries>.unmodifiable(_series);

  /// Adds a comparison series or replaces an existing entry with the same `id`.
  void addOrUpdateSeries(CompareSymbolSeries item) {
    final idx = _series.indexWhere((s) => s.id == item.id);
    if (idx >= 0) {
      _series[idx] = item;
    } else {
      _series.add(item);
    }
    notifyListenersFrameSafe();
  }

  /// Removes comparison series [id].
  void removeSeries(String id) {
    final before = _series.length;
    _series.removeWhere((s) => s.id == id);
    if (_series.length != before) {
      notifyListenersFrameSafe();
    }
  }

  /// Toggles visibility of comparison series [id].
  void toggleVisibility(String id) {
    final idx = _series.indexWhere((s) => s.id == id);
    if (idx < 0) return;
    _series[idx] = _series[idx].copyWith(visible: !_series[idx].visible);
    notifyListenersFrameSafe();
  }

  /// Removes all comparison overlays.
  void clear() {
    if (_series.isEmpty) return;
    _series.clear();
    notifyListenersFrameSafe();
  }
}
