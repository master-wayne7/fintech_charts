import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../controllers/crosshair_controller.dart';
import '../core/axis_calculator.dart';
import '../models/candle.dart';
import '../models/chart_theme.dart';
import 'live_readout.dart';

/// Lightweight live OHLCV readout strip listening to [chartController] and
/// [crossHairController] that only rebuilds when the displayed candle or
/// crosshair-active state actually changes (ignoring pixel-by-pixel hover moves
/// within the same candle). Live ticks update it at most 10 times a second;
/// crosshair moves and new bars show at once.
class ChartInlineOhlc extends StatefulWidget {
  /// Creates a [ChartInlineOhlc].
  const ChartInlineOhlc({
    super.key,
    required this.chartController,
    required this.crossHairController,
    required this.theme,
    this.symbolLabel,
    this.decimalPlaces = 2,
  });

  /// Chart controller supplying fallback latest candle.
  final CandleChartController chartController;

  /// Crosshair controller supplying hovered candle when active.
  final CrossHairController crossHairController;

  /// Theme colors and typography.
  final FintechChartTheme theme;

  /// Optional ticker/symbol prefix label.
  final String? symbolLabel;

  /// Price formatting precision.
  final int decimalPlaces;

  @override
  State<ChartInlineOhlc> createState() => _ChartInlineOhlcState();
}

class _ChartInlineOhlcState extends State<ChartInlineOhlc> {
  Candle? _displayedCandle;
  Candle? _previousCandle;
  bool _crosshairActive = false;
  late final LiveReadoutThrottle _throttle = LiveReadoutThrottle(() {
    if (mounted) setState(_syncSnapshot);
  });

  @override
  void initState() {
    super.initState();
    _syncSnapshot();
    widget.chartController.addListener(_onSourceChanged);
    widget.crossHairController.addListener(_onSourceChanged);
  }

  @override
  void didUpdateWidget(covariant ChartInlineOhlc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.chartController, widget.chartController)) {
      oldWidget.chartController.removeListener(_onSourceChanged);
      widget.chartController.addListener(_onSourceChanged);
    }
    if (!identical(oldWidget.crossHairController, widget.crossHairController)) {
      oldWidget.crossHairController.removeListener(_onSourceChanged);
      widget.crossHairController.addListener(_onSourceChanged);
    }
    _syncSnapshot();
  }

  @override
  void dispose() {
    widget.chartController.removeListener(_onSourceChanged);
    widget.crossHairController.removeListener(_onSourceChanged);
    _throttle.dispose();
    super.dispose();
  }

  (Candle?, Candle?) _resolvePair() {
    final candles = widget.chartController.displayCandles;
    final cross = widget.crossHairController.state;
    if (cross.isActive && cross.snappedCandle != null) {
      final idx = cross.snappedCandleIndex;
      final prev = (idx > 0 && idx - 1 < candles.length)
          ? candles[idx - 1]
          : null;
      return (cross.snappedCandle, prev);
    }
    if (candles.isEmpty) return (null, null);
    final prev = candles.length >= 2 ? candles[candles.length - 2] : null;
    return (candles.last, prev);
  }

  void _syncSnapshot() {
    _crosshairActive = widget.crossHairController.state.isActive;
    final (cur, prev) = _resolvePair();
    _displayedCandle = cur;
    _previousCandle = prev;
  }

  void _onSourceChanged() {
    final nextActive = widget.crossHairController.state.isActive;
    final (nextCandle, nextPrev) = _resolvePair();

    if (nextActive == _crosshairActive &&
        nextCandle == _displayedCandle &&
        nextPrev == _previousCandle) {
      return;
    }
    // Another bar, whether new or under the crosshair, shows without delay.
    _throttle.request(
      immediate: nextCandle?.timestampMs != _displayedCandle?.timestampMs,
    );
  }

  static String _formatVolume(double vol) {
    if (!vol.isFinite || vol <= 0) return '0';
    if (vol >= 10000000) return '${(vol / 10000000).toStringAsFixed(2)}Cr';
    if (vol >= 100000) return '${(vol / 100000).toStringAsFixed(2)}L';
    if (vol >= 1000) return '${(vol / 1000).toStringAsFixed(1)}K';
    return vol.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    final active = _displayedCandle;
    if (active == null) {
      return const SizedBox.shrink();
    }

    final valueColor = active.isBullish
        ? widget.theme.bullishColor
        : widget.theme.bearishColor;
    final labelStyle = widget.theme.axisTextStyle;
    final valueStyle = labelStyle.copyWith(color: valueColor);

    String fmt(double v) =>
        AxisTickCalculator.formatPrice(v, decimalPlaces: widget.decimalPlaces);

    final basePrice = _previousCandle?.close ?? active.open;
    final diff = active.close - basePrice;
    final pct = basePrice.abs() > 1e-9 ? (diff / basePrice) * 100.0 : 0.0;
    final chgSign = diff >= 0 ? '+' : '';
    final chgStr =
        '$chgSign${diff.toStringAsFixed(widget.decimalPlaces)} ($chgSign${pct.toStringAsFixed(2)}%)';
    final chgStyle = labelStyle.copyWith(
      color: diff >= 0 ? widget.theme.bullishColor : widget.theme.bearishColor,
    );

    final items = <Widget>[
      if (widget.symbolLabel != null && widget.symbolLabel!.isNotEmpty)
        Text(
          widget.symbolLabel!,
          style: labelStyle.copyWith(fontWeight: FontWeight.w600),
        ),
      _OhlcItem(
        tag: 'O',
        value: fmt(active.open),
        labelStyle: labelStyle,
        valueStyle: valueStyle,
      ),
      _OhlcItem(
        tag: 'H',
        value: fmt(active.high),
        labelStyle: labelStyle,
        valueStyle: valueStyle,
      ),
      _OhlcItem(
        tag: 'L',
        value: fmt(active.low),
        labelStyle: labelStyle,
        valueStyle: valueStyle,
      ),
      _OhlcItem(
        tag: 'C',
        value: fmt(active.close),
        labelStyle: labelStyle,
        valueStyle: valueStyle,
      ),
      if (active.volume > 0)
        _OhlcItem(
          tag: 'V',
          value: _formatVolume(active.volume),
          labelStyle: labelStyle,
          valueStyle: labelStyle.copyWith(
            color: widget.theme.surfaceTextColor.withValues(alpha: 0.85),
          ),
        ),
      _OhlcItem(
        tag: '%chg',
        value: chgStr,
        labelStyle: labelStyle,
        valueStyle: chgStyle,
      ),
    ];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < 460) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (var i = 0; i < items.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 8.0),
                  items[i],
                ],
              ],
            ),
          );
        }
        return Wrap(
          spacing: 8.0,
          runSpacing: 2.0,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: items,
        );
      },
    );
  }
}

class _OhlcItem extends StatelessWidget {
  const _OhlcItem({
    required this.tag,
    required this.value,
    required this.labelStyle,
    required this.valueStyle,
  });

  final String tag;
  final String value;
  final TextStyle labelStyle;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          TextSpan(text: '$tag:', style: labelStyle),
          TextSpan(text: value, style: valueStyle),
        ],
      ),
    );
  }
}
