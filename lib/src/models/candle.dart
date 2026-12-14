import 'dart:math' as math;

/// Immutable OHLCV candlestick data point.
class Candle {
  /// Creates a [Candle] at [timestampMs] (milliseconds since Unix epoch).
  const Candle({
    required this.timestampMs,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    this.volume = 0.0,
  });

  /// Creates a [Candle] from a JSON map (optionally specifying custom keys for
  /// third-party REST/WebSocket payloads).
  factory Candle.fromJson(
    Map<String, dynamic> json, {
    String timestampKey = 'timestampMs',
    String openKey = 'open',
    String highKey = 'high',
    String lowKey = 'low',
    String closeKey = 'close',
    String volumeKey = 'volume',
  }) {
    double readDouble(Object? raw) =>
        raw is num ? raw.toDouble() : double.parse(raw.toString());
    int readInt(Object? raw) =>
        raw is num ? raw.toInt() : int.parse(raw.toString());
    return Candle(
      timestampMs: readInt(json[timestampKey]),
      open: readDouble(json[openKey]),
      high: readDouble(json[highKey]),
      low: readDouble(json[lowKey]),
      close: readDouble(json[closeKey]),
      volume: json[volumeKey] == null ? 0.0 : readDouble(json[volumeKey]),
    );
  }

  /// Bar open timestamp in UTC milliseconds since epoch.
  final int timestampMs;

  /// Opening price.
  final double open;

  /// Highest price during the bar.
  final double high;

  /// Lowest price during the bar.
  final double low;

  /// Closing (or current live) price.
  final double close;

  /// Traded volume during the bar.
  final double volume;

  /// UTC [DateTime] for [timestampMs].
  DateTime get dateTime =>
      DateTime.fromMillisecondsSinceEpoch(timestampMs, isUtc: true);

  /// Whether [close] is greater than or equal to [open].
  bool get isBullish => close >= open;

  /// Upper edge of the candle body.
  double get bodyHigh => math.max(open, close);

  /// Lower edge of the candle body.
  double get bodyLow => math.min(open, close);

  /// Midpoint of high and low.
  double get hl2 => (high + low) * 0.5;

  /// Typical price `(high + low + close) / 3`.
  double get hlc3 => (high + low + close) / 3.0;

  /// OHLC4 average price.
  double get ohlc4 => (open + high + low + close) * 0.25;

  /// Whether all timestamp and OHLCV fields are valid finite numbers.
  bool get isValid =>
      timestampMs >= 0 &&
      open.isFinite &&
      high.isFinite &&
      low.isFinite &&
      close.isFinite &&
      volume.isFinite &&
      volume >= 0.0;

  /// Returns a sanitized copy with `high >= max(low, open, close)` and
  /// `low <= min(high, open, close)` (recovering even if high/low arrive swapped).
  Candle sanitized() {
    final top = math.max(math.max(high, low), math.max(open, close));
    final bottom = math.min(math.min(high, low), math.min(open, close));
    if (top == high && bottom == low) return this;
    return Candle(
      timestampMs: timestampMs,
      open: open,
      high: top,
      low: bottom,
      close: close,
      volume: volume,
    );
  }

  /// Returns a copy with overridden fields (useful for live tick updates).
  Candle copyWith({
    int? timestampMs,
    double? open,
    double? high,
    double? low,
    double? close,
    double? volume,
  }) {
    return Candle(
      timestampMs: timestampMs ?? this.timestampMs,
      open: open ?? this.open,
      high: high ?? this.high,
      low: low ?? this.low,
      close: close ?? this.close,
      volume: volume ?? this.volume,
    );
  }

  /// Serializes this candle to a JSON-compatible map.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'timestampMs': timestampMs,
    'open': open,
    'high': high,
    'low': low,
    'close': close,
    'volume': volume,
  };

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Candle &&
            other.timestampMs == timestampMs &&
            other.open == open &&
            other.high == high &&
            other.low == low &&
            other.close == close &&
            other.volume == volume);
  }

  @override
  int get hashCode => Object.hash(timestampMs, open, high, low, close, volume);
}

/// Volume interpretation mode when aggregating raw ticks into candle bars.
enum TickVolumeMode {
  /// Each tick's `volume` represents traded quantity since the previous tick.
  incremental,

  /// Each tick's `volume` represents cumulative session/day volume (common in
  /// exchange binary WebSocket packets); bar deltas are derived automatically.
  cumulativeSession,
}

/// Immutable raw trade or quote tick for live stream aggregation.
class MarketTick {
  /// Creates a [MarketTick] at [timestampMs] (UTC milliseconds since epoch).
  const MarketTick({
    required this.timestampMs,
    required this.price,
    this.volume = 0.0,
  });

  /// Creates a [MarketTick] from a flexible JSON map (supports numeric strings
  /// and custom field names from external WebSocket feeds).
  factory MarketTick.fromJson(
    Map<String, dynamic> json, {
    String timestampKey = 'timestampMs',
    String priceKey = 'price',
    String volumeKey = 'volume',
  }) {
    final rawTs = json[timestampKey];
    final ts = rawTs is num ? rawTs.toInt() : int.parse(rawTs.toString());
    final rawPrice = json[priceKey];
    final price = rawPrice is num
        ? rawPrice.toDouble()
        : double.parse(rawPrice.toString());
    final rawVol = json[volumeKey];
    final vol = rawVol == null
        ? 0.0
        : (rawVol is num ? rawVol.toDouble() : double.parse(rawVol.toString()));
    return MarketTick(timestampMs: ts, price: price, volume: vol);
  }

  /// Tick timestamp in UTC milliseconds since epoch.
  final int timestampMs;

  /// Trade or last-traded price.
  final double price;

  /// Incremental tick volume (`0.0` for quote-only updates).
  final double volume;

  /// Whether all tick fields contain finite, non-negative values.
  bool get isValid =>
      timestampMs >= 0 &&
      price.isFinite &&
      price > 0.0 &&
      volume.isFinite &&
      volume >= 0.0;

  /// Converts this tick into a single-point OHLCV [Candle] at [barTimestampMs].
  Candle toCandle({int? barTimestampMs}) => Candle(
    timestampMs: barTimestampMs ?? timestampMs,
    open: price,
    high: price,
    low: price,
    close: price,
    volume: volume,
  );

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MarketTick &&
            other.timestampMs == timestampMs &&
            other.price == price &&
            other.volume == volume);
  }

  @override
  int get hashCode => Object.hash(timestampMs, price, volume);
}

/// Time unit for a chart [Timeframe].
enum TimeframeUnit { second, minute, hour, day, week, month }

/// Represents a candle bar interval (e.g., `1m`, `5m`, `1h`, `1D`).
class Timeframe {
  /// Creates a [Timeframe] from [value] and [unit].
  const Timeframe(this.value, this.unit) : assert(value > 0);

  /// 1-minute bars.
  static const Timeframe m1 = Timeframe(1, TimeframeUnit.minute);

  /// 3-minute bars.
  static const Timeframe m3 = Timeframe(3, TimeframeUnit.minute);

  /// 5-minute bars.
  static const Timeframe m5 = Timeframe(5, TimeframeUnit.minute);

  /// 15-minute bars.
  static const Timeframe m15 = Timeframe(15, TimeframeUnit.minute);

  /// 30-minute bars.
  static const Timeframe m30 = Timeframe(30, TimeframeUnit.minute);

  /// 1-hour bars.
  static const Timeframe h1 = Timeframe(1, TimeframeUnit.hour);

  /// 4-hour bars.
  static const Timeframe h4 = Timeframe(4, TimeframeUnit.hour);

  /// Daily bars.
  static const Timeframe d1 = Timeframe(1, TimeframeUnit.day);

  /// Weekly bars.
  static const Timeframe w1 = Timeframe(1, TimeframeUnit.week);

  /// Standard exchange preset timeframes ordered ascending.
  static const List<Timeframe> standardPresets = <Timeframe>[
    m1,
    m3,
    m5,
    m15,
    m30,
    h1,
    h4,
    d1,
    w1,
  ];

  /// Parses short timeframe notation such as `'1m'`, `'7m'`, `'2h'`, `'1D'`,
  /// `'1W'`, `'1M'`, or `'15s'`. Returns `null` if invalid.
  static Timeframe? tryParse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length < 2) return null;
    final unitChar = trimmed[trimmed.length - 1];
    final numPart = trimmed.substring(0, trimmed.length - 1);
    final value = int.tryParse(numPart);
    if (value == null || value <= 0) return null;

    final TimeframeUnit? unit = switch (unitChar) {
      's' || 'S' => TimeframeUnit.second,
      'm' => TimeframeUnit.minute,
      'h' || 'H' => TimeframeUnit.hour,
      'd' || 'D' => TimeframeUnit.day,
      'w' || 'W' => TimeframeUnit.week,
      'M' => TimeframeUnit.month,
      _ => null,
    };
    if (unit == null) return null;
    return Timeframe(value, unit);
  }

  /// Numeric multiplier for [unit].
  final int value;

  /// Time unit.
  final TimeframeUnit unit;

  /// Approximate bar duration in milliseconds.
  int get durationMs {
    return switch (unit) {
      TimeframeUnit.second => value * 1000,
      TimeframeUnit.minute => value * 60 * 1000,
      TimeframeUnit.hour => value * 60 * 60 * 1000,
      TimeframeUnit.day => value * 24 * 60 * 60 * 1000,
      TimeframeUnit.week => value * 7 * 24 * 60 * 60 * 1000,
      TimeframeUnit.month => value * 30 * 24 * 60 * 60 * 1000,
    };
  }

  /// Human-readable short label (e.g., `5m`, `1h`, `1D`).
  String get label {
    return switch (unit) {
      TimeframeUnit.second => '${value}s',
      TimeframeUnit.minute => '${value}m',
      TimeframeUnit.hour => '${value}h',
      TimeframeUnit.day => '${value}D',
      TimeframeUnit.week => '${value}W',
      TimeframeUnit.month => '${value}M',
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Timeframe && other.value == value && other.unit == unit);

  @override
  int get hashCode => Object.hash(value, unit);
}

/// Defines exchange trading hours used when projecting timestamps into past or
/// future whitespace across non-trading gaps and weekends.
class MarketHours {
  /// Creates [MarketHours] in the exchange's local timezone offset.
  ///
  /// Defaults to Indian equity market hours (NSE/BSE: 09:15–15:30 IST,
  /// UTC+05:30, Monday–Friday).
  const MarketHours({
    this.openMinutesFromMidnight = 9 * 60 + 15,
    this.closeMinutesFromMidnight = 15 * 60 + 30,
    this.utcOffsetMinutes = 330,
    this.tradingWeekdays = const <int>{
      DateTime.monday,
      DateTime.tuesday,
      DateTime.wednesday,
      DateTime.thursday,
      DateTime.friday,
    },
  }) : assert(
         closeMinutesFromMidnight > openMinutesFromMidnight,
         'closeMinutesFromMidnight must exceed openMinutesFromMidnight',
       );

  /// Indian equity market hours (NSE/BSE: 09:15–15:30 IST, UTC+05:30, Mon–Fri).
  static const MarketHours indiaEquities = MarketHours();

  /// US equity regular market hours (NYSE/NASDAQ: 09:30–16:00 EST, UTC-05:00, Mon–Fri).
  static const MarketHours usEquities = MarketHours(
    openMinutesFromMidnight: 9 * 60 + 30,
    closeMinutesFromMidnight: 16 * 60,
    utcOffsetMinutes: -300,
  );

  /// Continuous 24/7 market hours (e.g. crypto / FX).
  static const MarketHours continuous24x7 = MarketHours(
    openMinutesFromMidnight: 0,
    closeMinutesFromMidnight: 24 * 60,
    utcOffsetMinutes: 0,
    tradingWeekdays: <int>{
      DateTime.monday,
      DateTime.tuesday,
      DateTime.wednesday,
      DateTime.thursday,
      DateTime.friday,
      DateTime.saturday,
      DateTime.sunday,
    },
  );

  /// Session open time in minutes since exchange-local midnight.
  final int openMinutesFromMidnight;

  /// Session close time in minutes since exchange-local midnight.
  final int closeMinutesFromMidnight;

  /// Exchange timezone offset from UTC in minutes.
  final int utcOffsetMinutes;

  /// Active ISO weekdays (`1` = Monday .. `7` = Sunday).
  final Set<int> tradingWeekdays;

  /// Total trading minutes in one regular session.
  int get sessionDurationMinutes =>
      closeMinutesFromMidnight - openMinutesFromMidnight;

  /// Number of bars of [timeframe] inside a single session.
  int sessionCandleCount(Timeframe timeframe) {
    final tfMs = timeframe.durationMs;
    if (tfMs >= Duration.millisecondsPerDay) return 1;
    final sessionMs = sessionDurationMinutes * Duration.millisecondsPerMinute;
    return math.max(1, (sessionMs / tfMs).ceil());
  }

  /// Whether [timestampMs] falls on a trading weekday and within session open
  /// `[openMinutesFromMidnight, closeMinutesFromMidnight)`.
  bool isWithinSession(int timestampMs) {
    final local = DateTime.fromMillisecondsSinceEpoch(
      timestampMs + utcOffsetMinutes * Duration.millisecondsPerMinute,
      isUtc: true,
    );
    if (!tradingWeekdays.contains(local.weekday)) return false;
    final mins = local.hour * 60 + local.minute;
    return mins >= openMinutesFromMidnight && mins < closeMinutesFromMidnight;
  }

  /// Aligns [timestampMs] down to the start timestamp of the [timeframe] bar
  /// bucket containing it, anchored to session open for intraday bars.
  int barBucketStartMs(int timestampMs, Timeframe timeframe) {
    final tfMs = timeframe.durationMs;
    if (tfMs <= 0) return timestampMs;
    if (tradingWeekdays.length == 7 && sessionDurationMinutes == 24 * 60) {
      return (timestampMs ~/ tfMs) * tfMs;
    }

    final local = _toExchangeLocal(timestampMs);
    final dayStartUtcMs =
        DateTime.utc(
          local.year,
          local.month,
          local.day,
        ).millisecondsSinceEpoch -
        utcOffsetMinutes * Duration.millisecondsPerMinute;

    if (tfMs >= Duration.millisecondsPerDay) {
      return dayStartUtcMs;
    }

    final sessOpenMs =
        dayStartUtcMs +
        openMinutesFromMidnight * Duration.millisecondsPerMinute;
    if (timestampMs >= sessOpenMs) {
      final offset = timestampMs - sessOpenMs;
      return sessOpenMs + (offset ~/ tfMs) * tfMs;
    }
    return (timestampMs ~/ tfMs) * tfMs;
  }

  /// Steps [barDelta] trading bars from [anchorTimestampMs] using [timeframe],
  /// skipping non-trading minutes and closed weekdays when intraday.
  int timestampAfterTradingBars({
    required int anchorTimestampMs,
    required double barDelta,
    required Timeframe timeframe,
  }) {
    final tfMs = timeframe.durationMs;
    if (barDelta == 0) return anchorTimestampMs;

    // For daily+ bars or 24/7 continuous markets, avoid per-bar stepping if
    // tradingWeekdays includes all 7 days; for 5-day daily bars, skip weekends.
    if (tradingWeekdays.length == 7 && sessionDurationMinutes == 24 * 60) {
      return anchorTimestampMs + (barDelta * tfMs).round();
    }

    final wholeBars = barDelta.truncate();
    final frac = barDelta - wholeBars;
    final stepSign = wholeBars >= 0 ? 1 : -1;
    var remaining = wholeBars.abs();
    var currentMs = anchorTimestampMs;

    if (tfMs >= Duration.millisecondsPerDay) {
      // Step day/week bars across trading weekdays.
      while (remaining > 0) {
        currentMs += stepSign * tfMs;
        final local = _toExchangeLocal(currentMs);
        if (tradingWeekdays.contains(local.weekday)) {
          remaining--;
        }
      }
      return currentMs + (frac * tfMs).round();
    }

    // Intraday session-aware stepping with bounded fast-forward by full sessions.
    final barsPerSession = sessionCandleCount(timeframe);
    var guard = 0;
    while (remaining > 0 && guard < 100000) {
      guard++;
      final candidate = currentMs + stepSign * tfMs;
      if (isWithinSession(candidate)) {
        currentMs = candidate;
        remaining--;
      } else {
        // Jump directly to next/previous session boundary.
        currentMs = _jumpToAdjacentSessionEdge(
          currentMs,
          forward: stepSign > 0,
          tfMs: tfMs,
        );
        if (remaining > barsPerSession && isWithinSession(currentMs)) {
          // Consumed 1 bar landing on session edge.
          remaining--;
        } else if (isWithinSession(currentMs)) {
          remaining--;
        }
      }
    }

    return currentMs + (frac * tfMs).round();
  }

  /// Estimates the fractional number of trading bars between [fromMs] and
  /// [toMs] for [timeframe].
  double tradingBarsBetween({
    required int fromMs,
    required int toMs,
    required Timeframe timeframe,
  }) {
    if (fromMs == toMs) return 0.0;
    final tfMs = timeframe.durationMs;
    if (tradingWeekdays.length == 7 && sessionDurationMinutes == 24 * 60) {
      return (toMs - fromMs) / tfMs;
    }

    final sign = toMs >= fromMs ? 1.0 : -1.0;
    final start = math.min(fromMs, toMs);
    final end = math.max(fromMs, toMs);

    if (tfMs >= Duration.millisecondsPerDay) {
      var count = 0.0;
      var cursor = start;
      // Fast-path for long ranges > 400 bars to stay O(1) bounded.
      final rawDays = (end - start) / tfMs;
      if (rawDays > 400) {
        return sign * rawDays * (tradingWeekdays.length / 7.0);
      }
      while (cursor + tfMs <= end) {
        cursor += tfMs;
        if (tradingWeekdays.contains(_toExchangeLocal(cursor).weekday)) {
          count += 1.0;
        }
      }
      count += (end - cursor) / tfMs;
      return sign * count;
    }

    // Intraday: count full trading days and intra-day overlap.
    final totalDays = (end - start) / Duration.millisecondsPerDay;
    if (totalDays > 120) {
      final barsPerDay =
          sessionCandleCount(timeframe) * (tradingWeekdays.length / 7.0);
      return sign * totalDays * barsPerDay;
    }

    var bars = 0.0;
    var cursor = start;
    while (cursor < end) {
      final local = _toExchangeLocal(cursor);
      final dayStartUtcMs =
          DateTime.utc(
            local.year,
            local.month,
            local.day,
          ).millisecondsSinceEpoch -
          utcOffsetMinutes * Duration.millisecondsPerMinute;
      final sessOpen =
          dayStartUtcMs +
          openMinutesFromMidnight * Duration.millisecondsPerMinute;
      final sessClose =
          dayStartUtcMs +
          closeMinutesFromMidnight * Duration.millisecondsPerMinute;
      final nextDayStart = dayStartUtcMs + Duration.millisecondsPerDay;

      if (tradingWeekdays.contains(local.weekday)) {
        final overlapStart = math.max(cursor, sessOpen);
        final overlapEnd = math.min(end, sessClose);
        if (overlapEnd > overlapStart) {
          bars += (overlapEnd - overlapStart) / tfMs;
        }
      }
      cursor = nextDayStart;
    }
    return sign * bars;
  }

  DateTime _toExchangeLocal(int utcMs) {
    return DateTime.fromMillisecondsSinceEpoch(
      utcMs + utcOffsetMinutes * Duration.millisecondsPerMinute,
      isUtc: true,
    );
  }

  int _jumpToAdjacentSessionEdge(
    int utcMs, {
    required bool forward,
    required int tfMs,
  }) {
    final local = _toExchangeLocal(utcMs);
    for (var dayShift = 0; dayShift < 14; dayShift++) {
      final baseDay = DateTime.utc(
        local.year,
        local.month,
        local.day,
      ).add(Duration(days: forward ? dayShift : -dayShift));
      if (!tradingWeekdays.contains(baseDay.weekday)) continue;

      final dayUtcMs =
          baseDay.millisecondsSinceEpoch -
          utcOffsetMinutes * Duration.millisecondsPerMinute;
      final openMs =
          dayUtcMs + openMinutesFromMidnight * Duration.millisecondsPerMinute;
      final closeEdgeMs =
          dayUtcMs +
          closeMinutesFromMidnight * Duration.millisecondsPerMinute -
          tfMs;

      if (forward && openMs > utcMs) return openMs;
      if (!forward && closeEdgeMs < utcMs) return closeEdgeMs;
    }
    return utcMs + (forward ? tfMs : -tfMs);
  }
}
