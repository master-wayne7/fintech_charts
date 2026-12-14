import 'dart:math' as math;

import '../models/candle.dart';
import '../models/chart_type.dart';
import 'chart_coordinates.dart';

/// A formatted Y-axis price tick.
class YAxisTick {
  /// Creates a [YAxisTick].
  const YAxisTick({required this.price, required this.y, required this.label});

  /// Numeric price value.
  final double price;

  /// Screen Y position.
  final double y;

  /// Formatted display string.
  final String label;
}

/// A formatted X-axis timestamp tick.
class XAxisTick {
  /// Creates an [XAxisTick].
  const XAxisTick({
    required this.timestampMs,
    required this.x,
    required this.label,
    this.isMajorBoundary = false,
  });

  /// UTC timestamp in milliseconds.
  final int timestampMs;

  /// Screen X position.
  final double x;

  /// Formatted display string.
  final String label;

  /// Whether this tick marks a day/month/year boundary.
  final bool isMajorBoundary;
}

/// Computes clean, human-readable Y-axis and X-axis tick placements.
abstract final class AxisTickCalculator {
  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Computes "nice" `(1, 2, 2.5, 5) * 10^n` Y-axis price ticks for [viewport].
  ///
  /// When [targetTickCount] is omitted, it adapts dynamically to
  /// `viewport.plotRect.height` using [minTickSpacingPx] (~44 px) so tall
  /// desktop/web charts fill empty Y-axis space cleanly without overlapping.
  static List<YAxisTick> computeYTicks({
    required ChartViewport viewport,
    int? targetTickCount,
    double minTickSpacingPx = 44.0,
    int decimalPlaces = 2,
    String Function(double price)? formatter,
  }) {
    final span = viewport.maxPrice - viewport.minPrice;
    final resolvedTargetCount =
        targetTickCount ??
        math
            .max(4, (viewport.plotRect.height / minTickSpacingPx).round())
            .clamp(4, 24);
    if (span <= 0 || viewport.plotRect.height <= 0 || resolvedTargetCount < 2) {
      return const <YAxisTick>[];
    }

    final anchor = viewport.scaleAnchorPrice;
    if (anchor != null &&
        anchor > 1e-9 &&
        (viewport.scaleMode == PriceScaleMode.percentage ||
            viewport.scaleMode == PriceScaleMode.indexedTo100)) {
      final isPct = viewport.scaleMode == PriceScaleMode.percentage;
      double toDisplay(double p) =>
          isPct ? ((p - anchor) / anchor) * 100.0 : (p / anchor) * 100.0;
      double fromDisplay(double d) =>
          isPct ? anchor * (1.0 + d / 100.0) : anchor * (d / 100.0);

      final dMin = toDisplay(viewport.minPrice);
      final dMax = toDisplay(viewport.maxPrice);
      final dSpan = dMax - dMin;
      if (dSpan <= 0 || !dSpan.isFinite) return const <YAxisTick>[];

      final step = niceStep(dSpan / math.max(1, resolvedTargetCount - 1));
      if (step <= 0 || !step.isFinite) return const <YAxisTick>[];

      final firstVal = (dMin / step).ceil() * step;
      final ticks = <YAxisTick>[];
      var guard = 0;
      for (
        var v = firstVal;
        v <= dMax + step * 1e-6 && guard < 64;
        v += step, guard++
      ) {
        final price = fromDisplay(v);
        final y = viewport.yForPrice(price);
        if (y < viewport.plotRect.top - 1 || y > viewport.plotRect.bottom + 1) {
          continue;
        }
        final clean = v.abs() < 1e-6 ? 0.0 : v;
        final label = formatter != null
            ? formatter(price)
            : (isPct
                  ? '${clean > 0 ? '+' : ''}${clean.toStringAsFixed(2)}%'
                  : clean.toStringAsFixed(2));
        ticks.add(YAxisTick(price: price, y: y, label: label));
      }
      return ticks;
    }

    var step = niceStep(span / math.max(1, resolvedTargetCount - 1));
    if (step <= 0 || !step.isFinite) return const <YAxisTick>[];

    // If rounding up left too much empty space between ticks on tall plots,
    // step down one nice tier while maintaining >= 32 px label clearance.
    if (targetTickCount == null) {
      final pxPerUnit = viewport.plotRect.height / span;
      if (step * pxPerUnit > minTickSpacingPx * 1.65) {
        final finer = niceStep(step * 0.45);
        if (finer > 0 && finer < step && finer * pxPerUnit >= 32.0) {
          step = finer;
        }
      }
    }

    final firstTick = (viewport.minPrice / step).ceil() * step;
    final ticks = <YAxisTick>[];
    var guard = 0;
    for (
      var price = firstTick;
      price <= viewport.maxPrice + step * 1e-6 && guard < 64;
      price += step, guard++
    ) {
      final y = viewport.yForPrice(price);
      if (y < viewport.plotRect.top - 1 || y > viewport.plotRect.bottom + 1) {
        continue;
      }
      final label = formatter != null
          ? formatter(price)
          : formatPrice(price, decimalPlaces: decimalPlaces);
      ticks.add(YAxisTick(price: price, y: y, label: label));
    }
    return ticks;
  }

  /// Computes adaptive X-axis time ticks that never overlap horizontally.
  static List<XAxisTick> computeXTicks({
    required ChartCoordinateMapper mapper,
    double minTickSpacingPx = 72.0,
    int utcOffsetMinutes = 0,
  }) {
    final candles = mapper.candles;
    final viewport = mapper.viewport;
    if (candles.isEmpty || viewport.plotRect.width <= 0) {
      return const <XAxisTick>[];
    }

    final barStride = math.max(
      1,
      (minTickSpacingPx / viewport.barSpacing).ceil(),
    );
    final firstRaw = (viewport.leftBarIndex - 0.5).floor();
    final lastRaw = (viewport.rightBarIndex + 0.5).ceil();

    // Anchor stride to multiples of `barStride` so ticks slide smoothly with bars
    // instead of jumping as `firstRaw` changes.
    final startAnchor = (firstRaw / barStride).floor() * barStride;
    final ticks = <XAxisTick>[];
    DateTime? prevLocal;

    for (var barIdx = startAnchor; barIdx <= lastRaw; barIdx += barStride) {
      final x = viewport.xForBarIndex(barIdx.toDouble());
      if (x < viewport.plotRect.left - 8 || x > viewport.plotRect.right + 8) {
        continue;
      }

      final ts = barIdx >= 0 && barIdx < candles.length
          ? candles[barIdx].timestampMs
          : mapper.timeByXOffset(x);
      final local = DateTime.fromMillisecondsSinceEpoch(
        ts + utcOffsetMinutes * Duration.millisecondsPerMinute,
        isUtc: true,
      );

      final isNewDay =
          prevLocal == null ||
          local.year != prevLocal.year ||
          local.month != prevLocal.month ||
          local.day != prevLocal.day;

      final label = formatTimestamp(
        local: local,
        timeframe: mapper.timeframe,
        isDayBoundary: isNewDay,
      );
      ticks.add(
        XAxisTick(
          timestampMs: ts,
          x: x,
          label: label,
          isMajorBoundary: isNewDay,
        ),
      );
      prevLocal = local;
    }

    return ticks;
  }

  /// Rounds [rawStep] to a clean value from `{1, 2, 2.5, 5} * 10^n`.
  static double niceStep(double rawStep) {
    if (rawStep <= 0 || !rawStep.isFinite) return 1.0;
    final exp = (math.log(rawStep) / math.ln10).floor();
    final base = math.pow(10.0, exp).toDouble();
    final frac = rawStep / base;

    final double niceFrac;
    if (frac <= 1.0) {
      niceFrac = 1.0;
    } else if (frac <= 2.0) {
      niceFrac = 2.0;
    } else if (frac <= 2.5) {
      niceFrac = 2.5;
    } else if (frac <= 5.0) {
      niceFrac = 5.0;
    } else {
      niceFrac = 10.0;
    }
    return niceFrac * base;
  }

  /// Formats [price] with fixed [decimalPlaces] (stripping `-0.00` artifacts).
  static String formatPrice(double price, {int decimalPlaces = 2}) {
    final normalized = price.abs() < 1e-10 ? 0.0 : price;
    return normalized.toStringAsFixed(decimalPlaces);
  }

  /// Formats an exchange-local [DateTime] according to [timeframe].
  static String formatTimestamp({
    required DateTime local,
    required Timeframe timeframe,
    required bool isDayBoundary,
  }) {
    if (timeframe.unit == TimeframeUnit.month ||
        timeframe.unit == TimeframeUnit.week ||
        timeframe.unit == TimeframeUnit.day) {
      return '${local.day.toString().padLeft(2, '0')} ${_months[local.month - 1]}';
    }

    if (isDayBoundary) {
      return '${local.day.toString().padLeft(2, '0')} ${_months[local.month - 1]}';
    }

    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    if (timeframe.unit == TimeframeUnit.second) {
      final ss = local.second.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$hh:$mm';
  }
}
