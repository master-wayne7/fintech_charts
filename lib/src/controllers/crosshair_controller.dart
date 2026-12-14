import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../models/candle.dart';
import '../rendering/render_base_chart.dart';
import '../utils/frame_safe_notifier.dart';

/// How the crosshair tracks the pointer and snaps to candle OHLC values.
enum CrossHairTrackingMode {
  /// Crosshair is disabled.
  none,

  /// Snaps X to the nearest bar center and tracks raw Y price smoothly.
  free,

  /// Snaps X to the nearest bar center and Y to the nearest OHLC price
  /// (open, high, low, or close) of that bar.
  magnet,
}

/// Immutable crosshair state snapshot.
class CrossHairState {
  /// Creates a [CrossHairState].
  const CrossHairState({
    required this.isActive,
    this.position = Offset.zero,
    this.snappedCandleIndex = -1,
    this.snappedCandle,
    this.snappedPrice = 0.0,
    this.snappedTimeMs = 0,
    this.isSynced = false,
  });

  /// Inactive crosshair state.
  static const CrossHairState hidden = CrossHairState(isActive: false);

  /// Whether the crosshair should be painted.
  final bool isActive;

  /// Crosshair intersection coordinate in chart-local pixels.
  final Offset position;

  /// Index of the closest candle in `displayCandles`, or `-1`.
  final int snappedCandleIndex;

  /// Candle under the crosshair, if within loaded history.
  final Candle? snappedCandle;

  /// Price corresponding to [position.dy] (or snapped OHLC price in magnet mode).
  final double snappedPrice;

  /// UTC timestamp in milliseconds corresponding to [position.dx].
  final int snappedTimeMs;

  /// Whether this state originated from an external [CrosshairSyncController]
  /// (e.g. hovering a different pane). When synced, sub-panes paint vertical
  /// timestamp alignment without showing a foreign Y-axis price pill.
  final bool isSynced;
}

/// Controller for an isolated crosshair layer (`CrossHairRenderObject`).
///
/// Updates trigger only the crosshair render layer to repaint without invalidating
/// the underlying candlestick [RenderCandleChart].
class CrossHairController extends ChangeNotifier with FrameSafeNotifier {
  /// Creates a [CrossHairController].
  CrossHairController({
    this._trackingMode = CrossHairTrackingMode.free,
  });

  CrossHairTrackingMode _trackingMode;
  CrossHairState _state = CrossHairState.hidden;
  Rect? _quickOrderButtonRect;
  Rect? _xAxisPillRect;
  Rect? _yAxisPillRect;

  /// Screen bounds of the `+` quick-order badge next to the crosshair Y pill
  /// during the most recent paint pass, if visible.
  Rect? get quickOrderButtonRect => _quickOrderButtonRect;

  /// Screen bounds of the crosshair X-axis timestamp pill from the last paint.
  Rect? get xAxisPillRect => _xAxisPillRect;

  /// Screen bounds of the crosshair Y-axis price pill from the last paint.
  Rect? get yAxisPillRect => _yAxisPillRect;

  /// Records the painted `+` badge bounds for Tap & Trade hit-testing.
  void setQuickOrderButtonRect(Rect? rect) {
    _quickOrderButtonRect = rect;
  }

  /// Records rendered axis pill bounds for independent axis-label dragging.
  void setAxisPillRects({Rect? xAxisPillRect, Rect? yAxisPillRect}) {
    _xAxisPillRect = xAxisPillRect;
    _yAxisPillRect = yAxisPillRect;
  }

  /// Active tracking behavior.
  CrossHairTrackingMode get trackingMode => _trackingMode;

  /// Current crosshair snapshot.
  CrossHairState get state => _state;

  /// Whether the crosshair is currently visible.
  bool get isActive => _state.isActive;

  /// Updates [trackingMode]. If set to [CrossHairTrackingMode.none], hides
  /// the active crosshair.
  void setTrackingMode(CrossHairTrackingMode mode) {
    if (_trackingMode == mode) return;
    _trackingMode = mode;
    if (mode == CrossHairTrackingMode.none && _state.isActive) {
      _state = CrossHairState.hidden;
    }
    notifyListenersFrameSafe();
  }

  /// Updates crosshair position from a local pointer coordinate and latest
  /// [details].
  void updateFromLocalPosition(
    Offset localPosition,
    CandleChartRenderDetails details,
  ) {
    if (_trackingMode == CrossHairTrackingMode.none) return;
    final plotRect = details.plotRect;
    if (!plotRect.contains(localPosition)) {
      hide();
      return;
    }

    final mapper = details.mapper;
    final viewport = details.viewport;
    final candles = mapper.candles;

    var snappedX = localPosition.dx;
    var snappedY = localPosition.dy;
    var price = viewport.priceForY(localPosition.dy);
    var timeMs = mapper.timeByXOffset(localPosition.dx);
    Candle? candle;
    var idx = -1;

    if (candles.isNotEmpty) {
      final rawIdx = viewport.barIndexForX(localPosition.dx).round();
      if (rawIdx >= 0 && rawIdx < candles.length) {
        idx = rawIdx;
        candle = candles[idx];
        snappedX = viewport.xForBarIndex(idx.toDouble());
        timeMs = candle.timestampMs;

        if (_trackingMode == CrossHairTrackingMode.magnet) {
          price = _nearestOhlcPrice(candle, price);
          snappedY = viewport.yForPrice(price).clamp(
                plotRect.top,
                plotRect.bottom,
              );
        }
      } else {
        // Snap X to projected bar grid in whitespace.
        snappedX = viewport.xForBarIndex(rawIdx.toDouble());
        timeMs = mapper.timeByXOffset(snappedX);
      }
    }

    final nextPos = Offset(
      snappedX.clamp(plotRect.left, plotRect.right),
      snappedY.clamp(plotRect.top, plotRect.bottom),
    );

    _state = CrossHairState(
      isActive: true,
      position: nextPos,
      snappedCandleIndex: idx,
      snappedCandle: candle,
      snappedPrice: price,
      snappedTimeMs: timeMs,
    );
    notifyListenersFrameSafe();
  }

  /// Moves only the horizontal crosshair line / price value along Y while keeping
  /// the vertical bar/timestamp anchor unchanged (end-label Y scrubbing).
  void updateYAxisOnly(double localY, CandleChartRenderDetails details) {
    if (_trackingMode == CrossHairTrackingMode.none) return;
    final plotRect = details.plotRect;
    final clampedY = localY.clamp(plotRect.top, plotRect.bottom).toDouble();
    final price = details.viewport.priceForY(clampedY);
    final prev = _state;
    final dx = prev.isActive
        ? prev.position.dx.clamp(plotRect.left, plotRect.right).toDouble()
        : plotRect.center.dx;
    _state = CrossHairState(
      isActive: true,
      position: Offset(dx, clampedY),
      snappedCandleIndex: prev.snappedCandleIndex,
      snappedCandle: prev.snappedCandle,
      snappedPrice: price,
      snappedTimeMs: prev.snappedTimeMs != 0
          ? prev.snappedTimeMs
          : details.mapper.timeByXOffset(dx),
    );
    notifyListenersFrameSafe();
  }

  /// Moves only the vertical crosshair line / candle OHLC snapshot along X while
  /// keeping the horizontal price line anchored (end-label X scrubbing).
  void updateXAxisOnly(double localX, CandleChartRenderDetails details) {
    if (_trackingMode == CrossHairTrackingMode.none) return;
    final plotRect = details.plotRect;
    final clampedX = localX.clamp(plotRect.left, plotRect.right).toDouble();
    final mapper = details.mapper;
    final viewport = details.viewport;
    final candles = mapper.candles;

    var snappedX = clampedX;
    var timeMs = mapper.timeByXOffset(clampedX);
    Candle? candle;
    var idx = -1;
    if (candles.isNotEmpty) {
      final rawIdx = viewport.barIndexForX(clampedX).round();
      if (rawIdx >= 0 && rawIdx < candles.length) {
        idx = rawIdx;
        candle = candles[idx];
        snappedX = viewport.xForBarIndex(idx.toDouble());
        timeMs = candle.timestampMs;
      } else {
        snappedX = viewport.xForBarIndex(rawIdx.toDouble());
        timeMs = mapper.timeByXOffset(snappedX);
      }
    }

    final prev = _state;
    final dy = prev.isActive
        ? prev.position.dy.clamp(plotRect.top, plotRect.bottom).toDouble()
        : plotRect.center.dy;
    final price = prev.isActive ? prev.snappedPrice : viewport.priceForY(dy);
    _state = CrossHairState(
      isActive: true,
      position: Offset(
        snappedX.clamp(plotRect.left, plotRect.right).toDouble(),
        dy,
      ),
      snappedCandleIndex: idx,
      snappedCandle: candle,
      snappedPrice: price,
      snappedTimeMs: timeMs,
    );
    notifyListenersFrameSafe();
  }

  /// Updates crosshair from an external [CrosshairSyncController] timestamp
  /// without re-broadcasting.
  void updateFromSyncedTimestamp({
    required int timestampMs,
    required CandleChartRenderDetails details,
    double? price,
  }) {
    if (_trackingMode == CrossHairTrackingMode.none) return;
    final plotRect = details.plotRect;
    final mapper = details.mapper;
    final viewport = details.viewport;
    final candles = mapper.candles;

    final x = mapper.xOffsetByTime(timestampMs);
    if (x < plotRect.left || x > plotRect.right) {
      hide();
      return;
    }

    final idx = mapper.closestCandleIndexForX(x);
    final candle =
        (idx >= 0 && idx < candles.length) ? candles[idx] : null;
    final effectivePrice = price ?? candle?.close ?? viewport.priceForY(plotRect.center.dy);
    final y = viewport
        .yForPrice(effectivePrice)
        .clamp(plotRect.top, plotRect.bottom);

    _state = CrossHairState(
      isActive: true,
      position: Offset(x, y),
      snappedCandleIndex: idx,
      snappedCandle: candle,
      snappedPrice: effectivePrice,
      snappedTimeMs: timestampMs,
      isSynced: true,
    );
    notifyListenersFrameSafe();
  }

  /// Hides the crosshair if currently active.
  void hide() {
    _quickOrderButtonRect = null;
    _xAxisPillRect = null;
    _yAxisPillRect = null;
    if (!_state.isActive) return;
    _state = CrossHairState.hidden;
    notifyListenersFrameSafe();
  }

  static double _nearestOhlcPrice(Candle candle, double target) {
    final candidates = <double>[
      candle.open,
      candle.high,
      candle.low,
      candle.close,
    ];
    var best = candidates.first;
    var bestDist = (best - target).abs();
    for (var i = 1; i < candidates.length; i++) {
      final d = (candidates[i] - target).abs();
      if (d < bestDist) {
        best = candidates[i];
        bestDist = d;
      }
    }
    return best;
  }
}

/// Synchronizes crosshair timestamps across multiple charts (e.g. dual-chart or
/// sub-chart panes) with driver-claiming to prevent circular feedback.
class CrosshairSyncController extends ChangeNotifier with FrameSafeNotifier {
  Object? _driver;
  int? _timestampMs;
  double? _price;
  bool _isActive = false;

  /// Current active sync driver token.
  Object? get activeDriver => _driver;

  /// Broadcasted timestamp in milliseconds, if active.
  int? get timestampMs => _timestampMs;

  /// Optional broadcasted price value.
  double? get price => _price;

  /// Whether any synced chart has an active crosshair.
  bool get isActive => _isActive;

  /// Claims the sync driver role for [owner] and publishes [timestampMs].
  void publish({
    required Object owner,
    required int timestampMs,
    double? price,
  }) {
    _driver = owner;
    _timestampMs = timestampMs;
    _price = price;
    _isActive = true;
    notifyListenersFrameSafe();
  }

  /// Clears synced crosshair if [owner] is the active driver (or force-clears).
  void clear({Object? owner}) {
    if (owner != null && _driver != null && !identical(_driver, owner)) {
      return;
    }
    if (!_isActive) return;
    _driver = null;
    _timestampMs = null;
    _price = null;
    _isActive = false;
    notifyListenersFrameSafe();
  }
}
