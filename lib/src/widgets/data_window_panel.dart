import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../controllers/compare_symbol_controller.dart';
import '../controllers/crosshair_controller.dart';
import '../core/axis_calculator.dart';
import '../indicators/indicator_controller.dart';
import '../indicators/indicator_models.dart';

/// Pure-`widgets.dart` TradingView-style Data Window panel showing cursor-synced
/// (or latest) OHLCV, Change %, active Indicator series values, and Compare
/// Symbol values at the inspected candle index.
class DataWindowPanel extends StatelessWidget {
  /// Creates a [DataWindowPanel].
  const DataWindowPanel({
    super.key,
    required this.chartController,
    required this.crossHairController,
    required this.indicatorController,
    this.compareController,
    this.symbolLabel = 'INSTRUMENT',
    this.backgroundColor = const Color(0xFF141414),
    this.surfaceColor = const Color(0xFF222222),
    this.borderColor = const Color(0xFF282828),
    this.foregroundColor = const Color(0xFFEEEEEE),
    this.mutedColor = const Color(0xFF9CA3AF),
    this.bullColor = const Color(0xFF0B9981),
    this.bearColor = const Color(0xFFF23645),
  });

  /// Primary candlestick controller.
  final CandleChartController chartController;

  /// Crosshair controller supplying hovered bar snapshot.
  final CrossHairController crossHairController;

  /// Indicator controller supplying overlay + sub-chart values.
  final IndicatorController indicatorController;

  /// Optional comparison symbol overlay controller.
  final CompareSymbolController? compareController;

  /// Header instrument title.
  final String symbolLabel;

  /// Panel background color.
  final Color backgroundColor;

  /// Metric row surface fill color.
  final Color surfaceColor;

  /// Border stroke color.
  final Color borderColor;

  /// Primary text color.
  final Color foregroundColor;

  /// Muted field label color.
  final Color mutedColor;

  /// Positive change highlight color.
  final Color bullColor;

  /// Negative change highlight color.
  final Color bearColor;

  @override
  Widget build(BuildContext context) {
    final merged = Listenable.merge(<Listenable>[
      chartController,
      crossHairController,
      indicatorController,
      ?compareController,
    ]);

    return Container(
      key: const ValueKey<String>('data_window_panel'),
      color: backgroundColor,
      child: ListenableBuilder(
        listenable: merged,
        builder: (BuildContext context, _) {
          final candles = chartController.displayCandles;
          final state = crossHairController.state;
          final barIdx =
              (state.isActive &&
                  state.snappedCandleIndex >= 0 &&
                  state.snappedCandleIndex < candles.length)
              ? state.snappedCandleIndex
              : (candles.isNotEmpty ? candles.length - 1 : -1);
          final candle = barIdx >= 0 ? candles[barIdx] : null;
          final dp = chartController.config.decimalPlaces;

          final chg = candle != null ? candle.close - candle.open : 0.0;
          final chgPct = (candle != null && candle.open > 1e-6)
              ? (chg / candle.open) * 100.0
              : 0.0;
          final valColor = chg >= 0 ? bullColor : bearColor;

          final dateText = candle != null
              ? AxisTickCalculator.formatTimestamp(
                  local: DateTime.fromMillisecondsSinceEpoch(
                    candle.timestampMs +
                        (chartController.marketHours?.utcOffsetMinutes ?? 0) *
                            60000,
                    isUtc: true,
                  ),
                  timeframe: chartController.timeframe,
                  isDayBoundary: true,
                )
              : '—';

          final allIndOutputs = <IndicatorOutput>[
            ...indicatorController.overlayOutputs,
            for (final sc in indicatorController.subChartConfigs)
              if (indicatorController.outputFor(sc.id) != null)
                indicatorController.outputFor(sc.id)!,
          ];
          final compares =
              compareController?.series ?? const <CompareSymbolSeries>[];

          return ListView(
            padding: const EdgeInsets.all(10),
            children: <Widget>[
              Text(
                symbolLabel,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: foregroundColor,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                state.isActive
                    ? 'Cursor Bar • $dateText'
                    : 'Latest Bar • $dateText',
                style: TextStyle(color: mutedColor, fontSize: 10.5),
              ),
              const SizedBox(height: 8),
              _kvRow(
                'Open',
                candle != null ? candle.open.toStringAsFixed(dp) : '—',
                foregroundColor,
              ),
              _kvRow(
                'High',
                candle != null ? candle.high.toStringAsFixed(dp) : '—',
                bullColor,
              ),
              _kvRow(
                'Low',
                candle != null ? candle.low.toStringAsFixed(dp) : '—',
                bearColor,
              ),
              _kvRow(
                'Close',
                candle != null ? candle.close.toStringAsFixed(dp) : '—',
                valColor,
              ),
              _kvRow(
                'Change',
                candle != null
                    ? '${chg >= 0 ? '+' : ''}${chg.toStringAsFixed(dp)} (${chgPct.toStringAsFixed(2)}%)'
                    : '—',
                valColor,
              ),
              _kvRow(
                'Volume',
                candle != null ? _formatVol(candle.volume) : '—',
                foregroundColor,
              ),
              if (allIndOutputs.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  'INDICATORS',
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 6),
                for (final out in allIndOutputs)
                  for (final s in out.series)
                    if (barIdx >= 0 && barIdx < s.values.length)
                      _kvRow(
                        '${out.title} • ${s.label}',
                        s.values[barIdx] != null
                            ? s.values[barIdx]!.toStringAsFixed(dp)
                            : 'na',
                        s.color,
                      ),
              ],
              if (compares.isNotEmpty && candle != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  'COMPARE SYMBOLS',
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 6),
                for (final c in compares)
                  if (c.visible)
                    () {
                      final v = c.closeAtOrBefore(candle.timestampMs);
                      return _kvRow(
                        c.symbol,
                        v != null ? v.toStringAsFixed(dp) : '—',
                        c.color,
                      );
                    }(),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _kvRow(String label, String value, Color valColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(color: mutedColor, fontSize: 11),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              color: valColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  static String _formatVol(double vol) {
    if (vol >= 1e7) return '${(vol / 1e7).toStringAsFixed(2)}Cr';
    if (vol >= 1e5) return '${(vol / 1e5).toStringAsFixed(2)}L';
    if (vol >= 1e3) return '${(vol / 1e3).toStringAsFixed(1)}K';
    return vol.toStringAsFixed(0);
  }
}
