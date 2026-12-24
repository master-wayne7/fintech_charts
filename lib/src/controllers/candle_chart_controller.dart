import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../core/chart_coordinates.dart';
import '../models/candle.dart';
import '../models/chart_theme.dart';
import '../models/chart_type.dart';
import '../utils/buffer_list.dart';
import '../utils/frame_safe_notifier.dart';

/// State and viewport controller for a candlestick chart.
///
/// Uses [BufferList] to hold source candles without repeated reallocations on
/// live updates, caches derived series transforms (Heikin-Ashi / Renko), and
/// uses [FrameSafeNotifier] to avoid illegal synchronous notifications during
/// Flutter's build/layout/paint phases.
class CandleChartController extends ChangeNotifier with FrameSafeNotifier {
  /// Creates a [CandleChartController].
  CandleChartController({
    List<Candle> initialCandles = const <Candle>[],
    this._timeframe = Timeframe.m5,
    this._chartType = CandleChartType.candle,
    CandleChartConfig config = const CandleChartConfig(),
    this._marketHours,
    this.onLoadMoreHistory,
    int bufferCapacity = 8192,
  }) : _barSpacing = config.defaultBarSpacing,
       _config = config,
       _candles = BufferList<Candle>.from(
         initialCandles
             .where((Candle c) => c.isValid)
             .map((Candle c) => c.sanitized()),
         capacity: math.max(bufferCapacity, initialCandles.length + 64),
         overwriteOldest: true,
         growable: true,
       ) {
    _candlesView = UnmodifiableListView<Candle>(_candles);
    _rebuildDisplaySeries();
    _rightBarIndex = displayCandles.isEmpty
        ? _config.defaultRightWhitespaceBars
        : (displayCandles.length - 1) + _config.defaultRightWhitespaceBars;
  }

  final BufferList<Candle> _candles;
  late final UnmodifiableListView<Candle> _candlesView;
  List<Candle> _derivedCandles = <Candle>[];
  Timeframe _timeframe;
  CandleChartType _chartType;
  CandleChartConfig _config;

  MarketHours? _marketHours;
  int? _lastHistoryRequestFirstTs;
  double? _lastCumulativeVolume;
  final List<StreamSubscription<dynamic>> _boundSubscriptions =
      <StreamSubscription<dynamic>>[];

  /// Optional exchange trading calendar for session-aware time mapping.
  MarketHours? get marketHours => _marketHours;

  /// Optional callback invoked once per left-edge threshold breach when panning
  /// toward the oldest loaded candle (for lazy WebSocket/REST backfill).
  VoidCallback? onLoadMoreHistory;

  List<Candle> _displayCandles = const <Candle>[];
  double _rightBarIndex = 0.0;
  double _barSpacing;
  bool _autoScaleY = true;
  bool _isLogScale = false;
  bool _isUserInteracting = false;
  double _lastPlotWidth = 400.0;
  double? _manualMinPrice;
  double? _manualMaxPrice;
  List<Color?>? _barColorOverrides;

  /// Optional per-bar color overrides set by scripts (`barcolor(...)`).
  List<Color?>? get barColorOverrides => _barColorOverrides;

  /// Sets or clears per-bar candle/column/OHLC bar color overrides.
  void setBarColorOverrides(List<Color?>? colors) {
    if (listEquals(colors, _barColorOverrides)) return;
    _barColorOverrides = colors == null
        ? null
        : List<Color?>.unmodifiable(colors);
    notifyListenersFrameSafe();
  }

  /// Read-only view of raw source candles ordered ascending by timestamp.
  List<Candle> get candles => List<Candle>.unmodifiable(_candles);

  /// Transformed series rendered by the active [chartType] (cached between
  /// source updates so panning/zooming stays zero-allocation).
  List<Candle> get displayCandles => _displayCandles;

  int _historyRevision = 0;

  /// Changes whenever bars before the live tail of [displayCandles] may have
  /// changed (replaced series, loaded history, late corrections, chart type).
  ///
  /// Updating the latest bar or appending new ones keeps it unchanged, so
  /// caches of older bars stay valid as long as this value does.
  int get historyRevision => _historyRevision;

  /// Direct length of raw source candles without allocating a copy.
  int get candleCount => _candles.length;

  /// Latest rendered candle or `null` when empty.
  Candle? get latestCandle =>
      _displayCandles.isEmpty ? null : _displayCandles.last;

  /// Active chart timeframe.
  Timeframe get timeframe => _timeframe;

  /// Active chart rendering style.
  CandleChartType get chartType => _chartType;

  /// Active chart configuration.
  CandleChartConfig get config => _config;

  /// Current fractional bar index aligned at the right edge of the plot.
  double get rightBarIndex => _rightBarIndex;

  /// Current logical pixel width per bar slot.
  double get barSpacing => _barSpacing;

  /// Whether Y bounds auto-fit to the visible candle range.
  bool get autoScaleY => _autoScaleY;

  /// Whether the user is currently dragging, pinching, flinging, or holding a
  /// pinned touch crosshair on the chart.
  bool get isUserInteracting => _isUserInteracting;

  /// Marks active user pointer/gesture interaction so incoming live stream
  /// updates avoid overriding viewport scroll or zoom mid-gesture.
  void setUserInteracting(bool interacting) {
    _isUserInteracting = interacting;
  }

  /// Whether Y axis uses logarithmic scaling.
  bool get isLogScale =>
      _isLogScale || _config.priceScaleMode == PriceScaleMode.logarithmic;

  /// Active vertical Y-axis projection mode.
  PriceScaleMode get priceScaleMode =>
      _isLogScale ? PriceScaleMode.logarithmic : _config.priceScaleMode;

  /// Whether Y-axis coordinates are inverted vertically.
  bool get invertedScale => _config.invertedScale;

  /// Whether the viewport has been panned, zoomed, or manually Y-scaled away
  /// from the default latest view (used to reveal the Reset Chart pill).
  bool get isViewportModified {
    final defaultRight = _displayCandles.isEmpty
        ? _config.defaultRightWhitespaceBars
        : (_displayCandles.length - 1) + _config.defaultRightWhitespaceBars;
    return !_autoScaleY ||
        (_barSpacing - _config.defaultBarSpacing).abs() > 0.25 ||
        (_rightBarIndex - defaultRight).abs() > 0.25;
  }

  /// Replaces the full candle series (filtering/sanitizing invalid ticks and
  /// sorting chronologically if needed) and optionally resets scroll to latest.
  void setCandles(List<Candle> candles, {bool resetViewport = true}) {
    final cleaned = <Candle>[
      for (final c in candles)
        if (c.isValid) c.sanitized(),
    ];
    for (var i = 1; i < cleaned.length; i++) {
      if (cleaned[i].timestampMs < cleaned[i - 1].timestampMs) {
        cleaned.sort(
          (Candle a, Candle b) => a.timestampMs.compareTo(b.timestampMs),
        );
        break;
      }
    }

    _candles.clear();
    _candles.addAll(cleaned);
    _lastHistoryRequestFirstTs = null;
    _lastCumulativeVolume = null;
    _rebuildDisplaySeries();
    if (resetViewport) {
      _rightBarIndex = _displayCandles.isEmpty
          ? _config.defaultRightWhitespaceBars
          : (_displayCandles.length - 1) + _config.defaultRightWhitespaceBars;
      _autoScaleY = true;
      _manualMinPrice = null;
      _manualMaxPrice = null;
    } else {
      _clampRightBarIndex();
    }
    notifyListenersFrameSafe();
  }

  /// Prepends older historical candles (e.g. during left-edge pagination)
  /// while keeping the visual viewport anchored on the same candles.
  void prependHistoricalCandles(List<Candle> olderCandles) {
    if (olderCandles.isEmpty) return;
    final cleaned = <Candle>[
      for (final c in olderCandles)
        if (c.isValid) c.sanitized(),
    ];
    if (cleaned.isEmpty) return;

    final previousDisplayCount = _displayCandles.length;
    _candles.prependAll(cleaned);
    _rebuildDisplaySeries();
    final added = _displayCandles.length - previousDisplayCount;
    if (added > 0) {
      _lastHistoryRequestFirstTs = null;
      _rightBarIndex += added;
      _clampRightBarIndex();
      notifyListenersFrameSafe();
    }
  }

  /// Resets or pre-seeds the cumulative session volume baseline used when
  /// ingesting ticks with [TickVolumeMode.cumulativeSession].
  void resetCumulativeVolumeBaseline([double? baseline]) {
    _lastCumulativeVolume = baseline;
  }

  /// Aggregates a single raw price/trade tick into the active [timeframe] bar
  /// (updating high/low/close/volume in-place when inside the latest bar bucket,
  /// or opening a new bar when crossing a bucket boundary).
  ///
  /// Ideal for raw WebSocket trade/quote streams where the backend sends tick
  /// prices instead of pre-built OHLCV candles. Set [volumeMode] to
  /// [TickVolumeMode.cumulativeSession] when the exchange packet reports total
  /// day volume rather than per-trade delta volume. When [coalesce] is `true`
  /// (default), high-frequency bursts coalesce to at most 1 repaint per frame.
  void ingestTradeTick({
    required double price,
    double volume = 0.0,
    int? timestampMs,
    TickVolumeMode volumeMode = TickVolumeMode.incremental,
    bool coalesce = true,
  }) {
    final ts = timestampMs ?? DateTime.now().millisecondsSinceEpoch;
    final tick = MarketTick(timestampMs: ts, price: price, volume: volume);
    ingestMarketTick(tick, volumeMode: volumeMode, coalesce: coalesce);
  }

  /// Aggregates a [MarketTick] into the active [timeframe] bar series.
  void ingestMarketTick(
    MarketTick tick, {
    TickVolumeMode volumeMode = TickVolumeMode.incremental,
    bool coalesce = true,
  }) {
    if (!tick.isValid) return;
    final candle = _aggregateTickToCandle(
      tick.timestampMs,
      tick.price,
      tick.volume,
      volumeMode,
    );
    if (coalesce) {
      enqueueLiveCandle(candle);
    } else {
      appendOrUpdateLiveCandle(candle);
    }
  }

  /// Zero-allocation batch ingestion for packed `Float64List` tick buffers
  /// (e.g., decoded in a background `Isolate` and transferred via
  /// `TransferableTypedData.materialize().asFloat64List()`).
  ///
  /// Expects [stride] doubles per tick in `[timestampMs, price, volume, ...]`
  /// order (if `stride == 2`, volume defaults to `0.0`). Returns the number of
  /// valid ticks ingested and emits at most one notification for the whole batch.
  int ingestPackedTicks(
    Float64List packed, {
    int stride = 3,
    TickVolumeMode volumeMode = TickVolumeMode.incremental,
    bool coalesce = true,
  }) {
    if (stride < 2) {
      throw ArgumentError.value(stride, 'stride', 'Must be >= 2');
    }
    var ingested = 0;
    var anyChanged = false;
    for (var i = 0; i + stride <= packed.length; i += stride) {
      final tsRaw = packed[i];
      final price = packed[i + 1];
      final volume = stride >= 3 ? packed[i + 2] : 0.0;
      if (!tsRaw.isFinite ||
          tsRaw < 0 ||
          !price.isFinite ||
          price <= 0.0 ||
          !volume.isFinite ||
          volume < 0.0) {
        continue;
      }
      final candle = _aggregateTickToCandle(
        tsRaw.round(),
        price,
        volume,
        volumeMode,
      );
      ingested++;
      if (_ingestSingleCandle(candle)) {
        anyChanged = true;
      }
    }
    if (anyChanged) {
      if (coalesce) {
        notifyListenersCoalesced();
      } else {
        notifyListenersFrameSafe();
      }
    }
    return ingested;
  }

  /// Zero-allocation batch ingestion for packed `Float64List` OHLCV candles
  /// in `[timestampMs, open, high, low, close, volume, ...]` order ([stride]
  /// >= 5; if `stride == 5`, volume defaults to `0.0`).
  int ingestPackedCandles(
    Float64List packed, {
    int stride = 6,
    bool coalesce = true,
  }) {
    if (stride < 5) {
      throw ArgumentError.value(stride, 'stride', 'Must be >= 5');
    }
    var ingested = 0;
    var anyChanged = false;
    for (var i = 0; i + stride <= packed.length; i += stride) {
      final tsRaw = packed[i];
      if (!tsRaw.isFinite || tsRaw < 0) continue;
      final candle = Candle(
        timestampMs: tsRaw.round(),
        open: packed[i + 1],
        high: packed[i + 2],
        low: packed[i + 3],
        close: packed[i + 4],
        volume: stride >= 6 ? packed[i + 5] : 0.0,
      );
      if (!candle.isValid) continue;
      ingested++;
      if (_ingestSingleCandle(candle)) {
        anyChanged = true;
      }
    }
    if (anyChanged) {
      if (coalesce) {
        notifyListenersCoalesced();
      } else {
        notifyListenersFrameSafe();
      }
    }
    return ingested;
  }

  Candle _aggregateTickToCandle(
    int timestampMs,
    double price,
    double rawVolume,
    TickVolumeMode volumeMode,
  ) {
    final double deltaVolume;
    switch (volumeMode) {
      case TickVolumeMode.incremental:
        deltaVolume = rawVolume;
      case TickVolumeMode.cumulativeSession:
        final prev = _lastCumulativeVolume;
        if (prev == null) {
          // Anchor on first observed cumulative volume to avoid spiking a bar.
          deltaVolume = 0.0;
        } else if (rawVolume < prev) {
          // Session counter rolled over at day/session reset.
          deltaVolume = rawVolume;
        } else {
          deltaVolume = rawVolume - prev;
        }
        _lastCumulativeVolume = rawVolume;
    }

    final bucketMs = _bucketStartForTick(timestampMs);
    if (_candles.isNotEmpty && _candles.last.timestampMs == bucketMs) {
      final cur = _candles.last;
      return cur.copyWith(
        high: math.max(cur.high, price),
        low: math.min(cur.low, price),
        close: price,
        volume: cur.volume + deltaVolume,
      );
    } else if (_candles.isNotEmpty && bucketMs < _candles.last.timestampMs) {
      final existingIdx = _findBarIndexByTimestamp(bucketMs);
      if (existingIdx >= 0) {
        final existing = _candles[existingIdx];
        return existing.copyWith(
          high: math.max(existing.high, price),
          low: math.min(existing.low, price),
          close: price,
          volume: existing.volume + deltaVolume,
        );
      }
    }
    return Candle(
      timestampMs: bucketMs,
      open: price,
      high: price,
      low: price,
      close: price,
      volume: deltaVolume,
    );
  }

  /// Binds any custom [Stream] (e.g. WebSocket messages, JSON maps, protobuf
  /// frames) via [mapper] to automatically feed live candles into this
  /// controller. Subscriptions are cancelled automatically on [dispose].
  StreamSubscription<T> bindStream<T>(
    Stream<T> stream, {
    required Candle Function(T event) mapper,
    bool coalesce = true,
    void Function(Object error, StackTrace stackTrace)? onError,
    bool cancelOnError = false,
  }) {
    final sub = stream.listen(
      (T event) {
        final c = mapper(event);
        if (coalesce) {
          enqueueLiveCandle(c);
        } else {
          appendOrUpdateLiveCandle(c);
        }
      },
      onError: onError,
      cancelOnError: cancelOnError,
    );
    _boundSubscriptions.add(sub);
    return sub;
  }

  /// Convenience adapter binding a `Stream<Candle>` directly to live ingestion.
  StreamSubscription<Candle> bindCandleStream(
    Stream<Candle> stream, {
    bool coalesce = true,
    void Function(Object error, StackTrace stackTrace)? onError,
    bool cancelOnError = false,
  }) {
    return bindStream<Candle>(
      stream,
      mapper: (Candle c) => c,
      coalesce: coalesce,
      onError: onError,
      cancelOnError: cancelOnError,
    );
  }

  /// Convenience adapter binding any raw tick [Stream] via [mapper] straight
  /// into [ingestMarketTick] for automatic OHLCV bar aggregation.
  StreamSubscription<T> bindTickStream<T>(
    Stream<T> stream, {
    required MarketTick Function(T event) mapper,
    TickVolumeMode volumeMode = TickVolumeMode.incremental,
    bool coalesce = true,
    void Function(Object error, StackTrace stackTrace)? onError,
    bool cancelOnError = false,
  }) {
    final sub = stream.listen(
      (T event) => ingestMarketTick(
        mapper(event),
        volumeMode: volumeMode,
        coalesce: coalesce,
      ),
      onError: onError,
      cancelOnError: cancelOnError,
    );
    _boundSubscriptions.add(sub);
    return sub;
  }

  /// Convenience adapter binding a `Stream<Float64List>` (for example from a
  /// background `Isolate`'s `TransferableTypedData.materialize().asFloat64List()`)
  /// straight into [ingestPackedTicks].
  StreamSubscription<Float64List> bindPackedTickStream(
    Stream<Float64List> stream, {
    int stride = 3,
    TickVolumeMode volumeMode = TickVolumeMode.incremental,
    bool coalesce = true,
    void Function(Object error, StackTrace stackTrace)? onError,
    bool cancelOnError = false,
  }) {
    final sub = stream.listen(
      (Float64List packed) => ingestPackedTicks(
        packed,
        stride: stride,
        volumeMode: volumeMode,
        coalesce: coalesce,
      ),
      onError: onError,
      cancelOnError: cancelOnError,
    );
    _boundSubscriptions.add(sub);
    return sub;
  }

  /// Updates the active [MarketHours] exchange schedule dynamically.
  void updateMarketHours(MarketHours? nextMarketHours) {
    if (_marketHours == nextMarketHours) return;
    _marketHours = nextMarketHours;
    notifyListenersFrameSafe();
  }

  int _bucketStartForTick(int timestampMs) {
    final mh = _marketHours;
    if (mh != null) {
      return mh.barBucketStartMs(timestampMs, _timeframe);
    }
    final tfMs = _timeframe.durationMs;
    if (tfMs <= 0) return timestampMs;
    return (timestampMs ~/ tfMs) * tfMs;
  }

  int _findBarIndexByTimestamp(int timestampMs) {
    var low = 0;
    var high = _candles.length - 1;
    while (low <= high) {
      final mid = low + ((high - low) >> 1);
      final ts = _candles[mid].timestampMs;
      if (ts == timestampMs) return mid;
      if (ts < timestampMs) {
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return -1;
  }

  /// Appends a new candle or updates an existing bar immediately, safely
  /// sanitizing invalid values and preserving ascending timestamp order even on
  /// out-of-order ticks.
  ///
  /// For very high-frequency streams (>60 ticks/sec), prefer
  /// [enqueueLiveCandle] or [appendLiveCandlesBatch] to coalesce notifications
  /// to one repaint per display frame.
  void appendOrUpdateLiveCandle(Candle candle) {
    if (_ingestSingleCandle(candle)) {
      notifyListenersFrameSafe();
    }
  }

  /// High-frequency ingestion path: updates buffers/derived tail in O(1) for
  /// live bars and coalesces listener notifications to at most 1 per frame
  /// even under bursts of thousands of ticks/sec.
  void enqueueLiveCandle(Candle candle) {
    if (_ingestSingleCandle(candle)) {
      notifyListenersCoalesced();
    }
  }

  /// Applies a batch of live/backfill ticks in one pass with a single frame
  /// notification.
  void appendLiveCandlesBatch(List<Candle> batch) {
    var anyChanged = false;
    for (final c in batch) {
      if (_ingestSingleCandle(c)) {
        anyChanged = true;
      }
    }
    if (anyChanged) {
      notifyListenersCoalesced();
    }
  }

  bool _ingestSingleCandle(Candle rawCandle) {
    if (!rawCandle.isValid) return false;
    final candle = rawCandle.sanitized();

    final prevDisplayLen = _displayCandles.length;
    final prevLast = prevDisplayLen - 1;
    final wasWatchingLive =
        _displayCandles.isEmpty || _rightBarIndex >= prevLast - 1.5;

    if (_candles.isEmpty) {
      _candles.add(candle);
      _rebuildDisplaySeries();
    } else if (_candles.last.timestampMs == candle.timestampMs) {
      if (_candles.last == candle) return false;
      _candles[_candles.length - 1] = candle;
      _updateDisplayTail(isAppend: false);
    } else if (candle.timestampMs > _candles.last.timestampMs) {
      final wasAtCapacity =
          _candles.length == _candles.capacity && _candles.overwriteOldest;
      _candles.add(candle);
      if (wasAtCapacity && _chartType == CandleChartType.heikinAshi) {
        _rebuildDisplaySeries();
      } else {
        _updateDisplayTail(isAppend: true);
      }
    } else {
      // Out-of-order timestamp: update matching bar or insert in sorted slot.
      if (!_insertOrReplaceSorted(candle)) return false;
      _rebuildDisplaySeries();
    }

    final deltaBars = _displayCandles.length - prevDisplayLen;
    if (_config.autoFitLiveRange && !_isUserInteracting && wasWatchingLive) {
      if (deltaBars > 0) {
        _rightBarIndex += deltaBars;
        final double minLiveRight =
            (_displayCandles.length - 1).toDouble() +
            math.min<double>(1.5, _config.defaultRightWhitespaceBars);
        if (_rightBarIndex < minLiveRight) {
          _rightBarIndex = minLiveRight;
        }
      }
      if (!_autoScaleY &&
          _manualMinPrice != null &&
          _manualMaxPrice != null &&
          _displayCandles.isNotEmpty) {
        final latest = _displayCandles.last;
        var nextMin = _manualMinPrice!;
        var nextMax = _manualMaxPrice!;
        final outHigh = latest.high > nextMax;
        final outLow = latest.low < nextMin;
        if (outHigh || outLow) {
          final span = math.max(
            1e-6,
            math.max(nextMax, latest.high) - math.min(nextMin, latest.low),
          );
          final pad = span * _config.verticalPaddingFraction;
          if (outHigh) nextMax = latest.high + pad;
          if (outLow) nextMin = latest.low - pad;
          _manualMinPrice = nextMin;
          _manualMaxPrice = nextMax;
        }
      }
    }
    _clampRightBarIndex();
    return true;
  }

  /// Returns `false` when an identical bar is already stored.
  bool _insertOrReplaceSorted(Candle candle) {
    var low = 0;
    var high = _candles.length - 1;
    while (low <= high) {
      final mid = low + ((high - low) >> 1);
      final midTs = _candles[mid].timestampMs;
      if (midTs == candle.timestampMs) {
        if (_candles[mid] == candle) return false;
        _candles[mid] = candle;
        return true;
      } else if (midTs < candle.timestampMs) {
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    // Insert at sorted index `low`
    final insertAt = low.clamp(0, _candles.length);
    final list = _candles.toList(growable: true)..insert(insertAt, candle);
    _candles
      ..clear()
      ..addAll(list);
    return true;
  }

  void _updateDisplayTail({required bool isAppend}) {
    switch (_chartType) {
      case CandleChartType.candle:
      case CandleChartType.hollowCandle:
      case CandleChartType.ohlcBars:
      case CandleChartType.line:
      case CandleChartType.stepLine:
      case CandleChartType.area:
      case CandleChartType.baseline:
      case CandleChartType.columns:
        // `_displayCandles` is already `_candlesView` (zero-copy!).
        return;

      case CandleChartType.heikinAshi:
        if (_derivedCandles.length != _candles.length - (isAppend ? 1 : 0)) {
          _rebuildDisplaySeries();
          return;
        }
        final c = _candles.last;
        final idx = _candles.length - 1;
        final haClose = c.ohlc4;
        final double haOpen;
        if (idx == 0) {
          haOpen = (c.open + c.close) * 0.5;
        } else {
          final prevHa = _derivedCandles[idx - 1];
          haOpen = (prevHa.open + prevHa.close) * 0.5;
        }
        final haCandle = Candle(
          timestampMs: c.timestampMs,
          open: haOpen,
          high: math.max(c.high, math.max(haOpen, haClose)),
          low: math.min(c.low, math.min(haOpen, haClose)),
          close: haClose,
          volume: c.volume,
        );
        if (isAppend) {
          _derivedCandles.add(haCandle);
        } else {
          _derivedCandles[idx] = haCandle;
        }
        return;

      case CandleChartType.renko:
        // Most ticks do not complete a brick and leave the series unchanged.
        final previous = _derivedCandles;
        final revision = _historyRevision;
        _rebuildDisplaySeries();
        if (listEquals(previous, _derivedCandles)) _historyRevision = revision;
        return;
    }
  }

  /// Updates the active [timeframe].
  void setTimeframe(Timeframe value) {
    if (_timeframe == value) return;
    _timeframe = value;
    notifyListenersFrameSafe();
  }

  /// Switches the active [chartType] (e.g. candle, hollow, heikinAshi, renko,
  /// line, stepLine, area).
  void setChartType(CandleChartType value) {
    if (_chartType == value) return;
    final prevWasRenko = _chartType == CandleChartType.renko;
    final nextIsRenko = value == CandleChartType.renko;
    _chartType = value;
    _rebuildDisplaySeries();
    if (prevWasRenko != nextIsRenko) {
      _rightBarIndex = _displayCandles.isEmpty
          ? _config.defaultRightWhitespaceBars
          : (_displayCandles.length - 1) + _config.defaultRightWhitespaceBars;
    } else {
      _clampRightBarIndex();
    }
    notifyListenersFrameSafe();
  }

  /// Updates [CandleChartConfig].
  void updateConfig(CandleChartConfig nextConfig) {
    final brickChanged = _config.renkoBrickSize != nextConfig.renkoBrickSize;
    _config = nextConfig;
    if (brickChanged && _chartType == CandleChartType.renko) {
      _rebuildDisplaySeries();
    }
    _barSpacing = _barSpacing.clamp(
      _config.minBarSpacing,
      _config.maxBarSpacing,
    );
    _clampRightBarIndex();
    notifyListenersFrameSafe();
  }

  /// Toggles logarithmic Y-axis scaling.
  void setLogScale(bool enabled) {
    final nextMode = enabled
        ? PriceScaleMode.logarithmic
        : (_config.priceScaleMode == PriceScaleMode.logarithmic
              ? PriceScaleMode.linear
              : _config.priceScaleMode);
    if (_isLogScale == enabled && _config.priceScaleMode == nextMode) return;
    _isLogScale = enabled;
    _config = _config.copyWith(priceScaleMode: nextMode);
    notifyListenersFrameSafe();
  }

  /// Sets vertical Y-axis projection mode (`linear`, `logarithmic`, `percentage`,
  /// `indexedTo100`).
  void setPriceScaleMode(PriceScaleMode mode) {
    final nextLog = mode == PriceScaleMode.logarithmic;
    if (_config.priceScaleMode == mode && _isLogScale == nextLog) return;
    _isLogScale = nextLog;
    _config = _config.copyWith(priceScaleMode: mode);
    notifyListenersFrameSafe();
  }

  /// Inverts or restores the vertical Y-axis orientation.
  void setInvertedScale(bool inverted) {
    if (_config.invertedScale == inverted) return;
    _config = _config.copyWith(invertedScale: inverted);
    notifyListenersFrameSafe();
  }

  /// Sets or clears explicit reference price for baseline / % / indexed scales.
  void setBaselinePrice(double? price) {
    if (_config.baselinePrice == price) return;
    _config = price == null
        ? _config.copyWith(clearBaselinePrice: true)
        : _config.copyWith(baselinePrice: price);
    notifyListenersFrameSafe();
  }

  /// Scrolls horizontally by [deltaPx] logical pixels (positive drags chart
  /// content right, revealing older bars on the left).
  void scrollByPixels(double deltaPx, {double plotWidth = 400.0}) {
    if (_config.panMode == ChartPanMode.locked) return;
    if (deltaPx == 0 || !deltaPx.isFinite) return;
    _rightBarIndex -= deltaPx / _barSpacing;
    _clampRightBarIndex(plotWidth: plotWidth);
    _maybeRequestMoreHistory(plotWidth);
    notifyListenersFrameSafe();
  }

  /// Pans vertically when [ChartPanMode.free] and manual Y-scaling is active,
  /// or locks manual bounds from the current auto-scaled viewport on first drag.
  void panYByPixels(double deltaPy, {required Rect plotRect}) {
    if (_config.panMode != ChartPanMode.free) return;
    if (deltaPy == 0 || !deltaPy.isFinite || plotRect.height <= 0) return;

    final vp = buildViewport(plotRect);
    final pricePerPx = (vp.maxPrice - vp.minPrice) / plotRect.height;
    final rawDelta = deltaPy * pricePerPx;
    final deltaPrice = _config.invertedScale ? -rawDelta : rawDelta;
    _autoScaleY = false;
    _manualMinPrice = vp.minPrice + deltaPrice;
    _manualMaxPrice = vp.maxPrice + deltaPrice;
    notifyListenersFrameSafe();
  }

  /// Zooms the X-axis by [scaleFactor] (>1 zooms in, <1 zooms out) anchored at
  /// [focalX] inside [plotRect].
  void zoomX(double scaleFactor, {required Rect plotRect, double? focalX}) {
    if (scaleFactor <= 0 || !scaleFactor.isFinite || plotRect.width <= 0) {
      return;
    }
    final anchorX = (focalX ?? plotRect.right).clamp(
      plotRect.left,
      plotRect.right,
    );
    final oldSpacing = _barSpacing;
    final newSpacing = (oldSpacing * scaleFactor).clamp(
      _config.minBarSpacing,
      _config.maxBarSpacing,
    );
    if ((newSpacing - oldSpacing).abs() < 1e-6) return;

    final anchorBarIndex =
        _rightBarIndex - (plotRect.right - anchorX) / oldSpacing + 0.5;
    _barSpacing = newSpacing;
    _rightBarIndex =
        anchorBarIndex + (plotRect.right - anchorX) / newSpacing - 0.5;
    _clampRightBarIndex(plotWidth: plotRect.width);
    notifyListenersFrameSafe();
  }

  /// Zooms the Y-axis manually around its midpoint, switching off [autoScaleY].
  void zoomY(double scaleFactor, {required Rect plotRect}) {
    if (scaleFactor <= 0 || !scaleFactor.isFinite) return;
    final vp = buildViewport(plotRect);
    final mid = (vp.minPrice + vp.maxPrice) * 0.5;
    final halfSpan = ((vp.maxPrice - vp.minPrice) * 0.5) / scaleFactor;
    if (halfSpan <= 1e-9 || !halfSpan.isFinite) return;

    _autoScaleY = false;
    _manualMinPrice = mid - halfSpan;
    _manualMaxPrice = mid + halfSpan;
    notifyListenersFrameSafe();
  }

  /// Re-enables automatic Y-axis price fitting.
  void resetAutoScaleY() {
    if (_autoScaleY && _manualMinPrice == null && _manualMaxPrice == null) {
      return;
    }
    _autoScaleY = true;
    _manualMinPrice = null;
    _manualMaxPrice = null;
    notifyListenersFrameSafe();
  }

  /// Directly sets horizontal viewport position and/or bar spacing (clamped).
  void setViewportPosition({double? rightBarIndex, double? barSpacing}) {
    var changed = false;
    if (barSpacing != null && barSpacing.isFinite) {
      final clamped = barSpacing.clamp(
        _config.minBarSpacing,
        _config.maxBarSpacing,
      );
      if ((clamped - _barSpacing).abs() > 1e-6) {
        _barSpacing = clamped;
        changed = true;
      }
    }
    if (rightBarIndex != null && rightBarIndex.isFinite) {
      if ((rightBarIndex - _rightBarIndex).abs() > 1e-6) {
        _rightBarIndex = rightBarIndex;
        _clampRightBarIndex();
        changed = true;
      }
    }
    if (changed) notifyListenersFrameSafe();
  }

  /// Scrolls immediately to the most recent bar with configured whitespace.
  void scrollToLatest() {
    final target = _displayCandles.isEmpty
        ? _config.defaultRightWhitespaceBars
        : (_displayCandles.length - 1) + _config.defaultRightWhitespaceBars;
    if ((target - _rightBarIndex).abs() < 1e-6) return;
    _rightBarIndex = target;
    notifyListenersFrameSafe();
  }

  /// Restores default zoom, right whitespace, and automatic Y scaling.
  void resetView() {
    _barSpacing = _config.defaultBarSpacing;
    _rightBarIndex = _displayCandles.isEmpty
        ? _config.defaultRightWhitespaceBars
        : (_displayCandles.length - 1) + _config.defaultRightWhitespaceBars;
    _autoScaleY = true;
    _manualMinPrice = null;
    _manualMaxPrice = null;
    notifyListenersFrameSafe();
  }

  /// Builds a [ChartViewport] for [plotRect] using current scroll, zoom, and
  /// auto/manual Y bounds.
  ChartViewport buildViewport(Rect plotRect) {
    final safeRect = plotRect.width > 0 && plotRect.height > 0
        ? plotRect
        : const Rect.fromLTWH(0, 0, 1, 1);
    if (plotRect.width > 0) {
      _lastPlotWidth = plotRect.width;
    }

    final activeMode = priceScaleMode;
    final provisional = ChartViewport(
      plotRect: safeRect,
      rightBarIndex: _rightBarIndex,
      barSpacing: _barSpacing,
      minPrice: 0.0,
      maxPrice: 100.0,
      isLogScale: isLogScale,
      scaleMode: activeMode,
      invertedScale: _config.invertedScale,
    );

    final provisionalMapper = ChartCoordinateMapper(
      candles: _displayCandles,
      viewport: provisional,
      timeframe: _timeframe,
      marketHours: marketHours,
    );

    final double minPrice;
    final double maxPrice;
    if (!_autoScaleY &&
        _manualMinPrice != null &&
        _manualMaxPrice != null &&
        _manualMaxPrice! > _manualMinPrice!) {
      minPrice = _manualMinPrice!;
      maxPrice = _manualMaxPrice!;
    } else {
      (minPrice, maxPrice) = provisionalMapper.computeVisibleHighLow(
        paddingFraction: _config.verticalPaddingFraction,
      );
    }

    double? anchorPrice = _config.baselinePrice;
    if (anchorPrice == null && _displayCandles.isNotEmpty) {
      if (activeMode == PriceScaleMode.percentage ||
          activeMode == PriceScaleMode.indexedTo100) {
        final range = provisionalMapper.visibleBarRange();
        anchorPrice = range != null
            ? _displayCandles[range.firstIndex].open
            : _displayCandles.first.open;
      } else if (_chartType == CandleChartType.baseline) {
        anchorPrice = (minPrice + maxPrice) * 0.5;
      }
    }

    return ChartViewport(
      plotRect: safeRect,
      rightBarIndex: _rightBarIndex,
      barSpacing: _barSpacing,
      minPrice: minPrice,
      maxPrice: maxPrice,
      isLogScale: isLogScale,
      scaleMode: activeMode,
      invertedScale: _config.invertedScale,
      scaleAnchorPrice: anchorPrice,
    );
  }

  /// Builds a [ChartCoordinateMapper] bound to [plotRect].
  ChartCoordinateMapper createMapper(Rect plotRect) {
    return ChartCoordinateMapper(
      candles: _displayCandles,
      viewport: buildViewport(plotRect),
      timeframe: _timeframe,
      marketHours: marketHours,
    );
  }

  void _rebuildDisplaySeries() {
    _historyRevision++;
    if (_candles.isEmpty) {
      _derivedCandles = <Candle>[];
      _displayCandles = const <Candle>[];
      return;
    }
    switch (_chartType) {
      case CandleChartType.heikinAshi:
        _derivedCandles = List<Candle>.of(
          CandleSeriesTransform.toHeikinAshi(_candlesView),
        );
        _displayCandles = UnmodifiableListView<Candle>(_derivedCandles);
      case CandleChartType.renko:
        _derivedCandles = CandleSeriesTransform.toRenko(
          _candlesView,
          brickSize: _config.renkoBrickSize,
        );
        _displayCandles = UnmodifiableListView<Candle>(_derivedCandles);
      case CandleChartType.candle ||
          CandleChartType.hollowCandle ||
          CandleChartType.ohlcBars ||
          CandleChartType.line ||
          CandleChartType.stepLine ||
          CandleChartType.area ||
          CandleChartType.baseline ||
          CandleChartType.columns:
        _derivedCandles = <Candle>[];
        _displayCandles = _candlesView;
    }
  }

  void _clampRightBarIndex({double? plotWidth}) {
    if (_displayCandles.isEmpty) {
      _rightBarIndex = _config.defaultRightWhitespaceBars;
      return;
    }
    final effWidth = (plotWidth != null && plotWidth > 0)
        ? plotWidth
        : _lastPlotWidth;
    final maxBarsVisible = math.max(2.0, effWidth / _barSpacing);
    const minRight = 1.0;
    final maxRight = (_displayCandles.length - 1) + maxBarsVisible - 1.0;
    _rightBarIndex = _rightBarIndex.clamp(
      minRight,
      math.max(minRight, maxRight),
    );
  }

  void _maybeRequestMoreHistory(double plotWidth) {
    final cb = onLoadMoreHistory;
    if (cb == null || _displayCandles.isEmpty) return;
    final effWidth = plotWidth > 0 ? plotWidth : _lastPlotWidth;
    final visibleBars = effWidth / _barSpacing;
    final firstVisibleApprox = _rightBarIndex - visibleBars;
    if (firstVisibleApprox <= _config.historyLoadThresholdBars) {
      final oldestTs = _candles.first.timestampMs;
      if (_lastHistoryRequestFirstTs != oldestTs) {
        _lastHistoryRequestFirstTs = oldestTs;
        scheduleMicrotask(cb);
      }
    }
  }

  @override
  void dispose() {
    for (final sub in _boundSubscriptions) {
      unawaited(sub.cancel());
    }
    _boundSubscriptions.clear();
    super.dispose();
  }
}
