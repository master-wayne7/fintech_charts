import 'package:flutter/painting.dart';

import 'chart_type.dart';

/// Custom price formatter for Y-axis ticks, LTP pill, and crosshair badge.
typedef PriceLabelFormatter = String Function(double price);

/// Pan interaction constraint modes for the main chart viewport.
enum ChartPanMode {
  /// Allows both horizontal panning and Y-axis dragging/zooming.
  free,

  /// Restricts panning to the horizontal time axis (auto-scales Y).
  horizontalOnly,

  /// Disables chart panning (useful while placing/editing drawings).
  locked,
}

/// Visual styling tokens for [FintechCandleChart].
class FintechChartTheme {
  /// Creates a [FintechChartTheme].
  const FintechChartTheme({
    required this.backgroundColor,
    required this.gridColor,
    required this.axisBorderColor,
    required this.axisTextStyle,
    required this.bullishColor,
    required this.bearishColor,
    required this.ltpLineColor,
    required this.ltpPillTextStyle,
    this.bullishWickColor,
    this.bearishWickColor,
    this.lineColor = const Color(0xFF38BDF8),
    this.areaTopColor = const Color(0x5538BDF8),
    this.areaBottomColor = const Color(0x0038BDF8),
    this.crosshairLineColor = const Color(0xFF94A3B8),
    this.crosshairPillColor = const Color(0xFF1E293B),
    this.crosshairPillTextStyle = const TextStyle(
      color: Color(0xFFF8FAFC),
      fontSize: 11,
      fontWeight: FontWeight.w500,
      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
    ),
    this.lineStrokeWidth = 1.75,
    this.hollowStrokeWidth = 1.25,
    this.wickStrokeWidth = 1.25,
    this.gridStrokeWidth = 0.75,
    this.ltpDashLength = 4.0,
    this.ltpGapLength = 4.0,
    this._surfaceBackgroundColor,
    this._surfaceTextColor,
  });

  /// High-contrast dark trading terminal theme.
  factory FintechChartTheme.dark() {
    return const FintechChartTheme(
      backgroundColor: Color(0xFF0B0E14),
      gridColor: Color(0xFF1A202C),
      axisBorderColor: Color(0xFF262E3D),
      axisTextStyle: TextStyle(
        color: Color(0xFF8A94A6),
        fontSize: 11,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
      bullishColor: Color(0xFF16A34A),
      bearishColor: Color(0xFFEF4444),
      ltpLineColor: Color(0xFF38BDF8),
      ltpPillTextStyle: TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 11,
        fontWeight: FontWeight.w600,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
      lineColor: Color(0xFF38BDF8),
      areaTopColor: Color(0x5538BDF8),
      areaBottomColor: Color(0x0038BDF8),
      crosshairLineColor: Color(0xFF64748B),
      crosshairPillColor: Color(0xFF1E293B),
      crosshairPillTextStyle: TextStyle(
        color: Color(0xFFF8FAFC),
        fontSize: 11,
        fontWeight: FontWeight.w500,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
  }

  /// Neutral charcoal dark theme (`#141414` canvas, `#0B9981`
  /// bullish, `#F23645` bearish, crisp white crosshair badges).
  factory FintechChartTheme.charcoalDark() {
    return const FintechChartTheme(
      backgroundColor: Color(0xFF141414),
      gridColor: Color(0xFF1F1F1F),
      axisBorderColor: Color(0xFF282828),
      axisTextStyle: TextStyle(
        color: Color(0xFF9CA3AF),
        fontSize: 11,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
      bullishColor: Color(0xFF0B9981),
      bearishColor: Color(0xFFF23645),
      ltpLineColor: Color(0xFF0B9981),
      ltpPillTextStyle: TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 11,
        fontWeight: FontWeight.w600,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
      lineColor: Color(0xFF38BDF8),
      areaTopColor: Color(0x4438BDF8),
      areaBottomColor: Color(0x0038BDF8),
      crosshairLineColor: Color(0xFF737373),
      crosshairPillColor: Color(0xFFFFFFFF),
      crosshairPillTextStyle: TextStyle(
        color: Color(0xFF0F172A),
        fontSize: 11,
        fontWeight: FontWeight.w600,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
  }

  /// Clean light theme.
  factory FintechChartTheme.light() {
    return const FintechChartTheme(
      backgroundColor: Color(0xFFFFFFFF),
      gridColor: Color(0xFFEDF0F5),
      axisBorderColor: Color(0xFFD5DCE6),
      axisTextStyle: TextStyle(
        color: Color(0xFF526075),
        fontSize: 11,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
      bullishColor: Color(0xFF15803D),
      bearishColor: Color(0xFFDC2626),
      ltpLineColor: Color(0xFF0284C7),
      ltpPillTextStyle: TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 11,
        fontWeight: FontWeight.w600,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
      lineColor: Color(0xFF0284C7),
      areaTopColor: Color(0x440284C7),
      areaBottomColor: Color(0x000284C7),
      crosshairLineColor: Color(0xFF94A3B8),
      crosshairPillColor: Color(0xFF0F172A),
      crosshairPillTextStyle: TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 11,
        fontWeight: FontWeight.w500,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
  }

  /// Canvas background fill color.
  final Color backgroundColor;

  /// Horizontal and vertical grid line color.
  final Color gridColor;

  /// Axis separator border color.
  final Color axisBorderColor;

  /// Typography for X and Y axis tick labels.
  final TextStyle axisTextStyle;

  /// Fill/border color for bullish candles (`close >= open`).
  final Color bullishColor;

  /// Fill/border color for bearish candles (`close < open`).
  final Color bearishColor;

  /// Optional override for bullish wicks (defaults to [bullishColor]).
  final Color? bullishWickColor;

  /// Optional override for bearish wicks (defaults to [bearishColor]).
  final Color? bearishWickColor;

  /// Stroke color for line, step-line, and area series.
  final Color lineColor;

  /// Top gradient color for [CandleChartType.area].
  final Color areaTopColor;

  /// Bottom gradient color for [CandleChartType.area].
  final Color areaBottomColor;

  /// Stroke color for dashed crosshair lines.
  final Color crosshairLineColor;

  /// Fill color for crosshair X/Y axis badges.
  final Color crosshairPillColor;

  /// Typography for crosshair X/Y axis badges.
  final TextStyle crosshairPillTextStyle;

  /// Stroke width for line/area/step-line series.
  final double lineStrokeWidth;

  /// Border stroke width for hollow candles.
  final double hollowStrokeWidth;

  /// Minimum wick thickness in logical pixels (snapped to device pixels).
  final double wickStrokeWidth;

  /// Grid line thickness in logical pixels.
  final double gridStrokeWidth;

  /// Dash length for the LTP reference line.
  final double ltpDashLength;

  /// Gap length for the LTP reference line.
  final double ltpGapLength;

  final Color? _surfaceBackgroundColor;
  final Color? _surfaceTextColor;

  /// Contrasting card/popup surface color derived from [backgroundColor] so
  /// white crosshair axis badges never make interactive popups white-on-white.
  /// Can be overridden via the `surfaceBackgroundColor` constructor parameter.
  Color get surfaceBackgroundColor =>
      _surfaceBackgroundColor ??
      (backgroundColor.computeLuminance() < 0.5
          ? const Color(0xEE222222)
          : const Color(0xF0FFFFFF));

  /// Contrasting foreground text color paired with [surfaceBackgroundColor].
  /// Can be overridden via the `surfaceTextColor` constructor parameter.
  Color get surfaceTextColor =>
      _surfaceTextColor ??
      (backgroundColor.computeLuminance() < 0.5
          ? const Color(0xFFF3F4F6)
          : const Color(0xFF0F172A));

  /// Color of the Last Traded Price (LTP) dashed line and axis pill.
  final Color ltpLineColor;

  /// Typography for the LTP axis badge.
  final TextStyle ltpPillTextStyle;

  /// Returns a copy with overridden visual tokens.
  FintechChartTheme copyWith({
    Color? backgroundColor,
    Color? gridColor,
    Color? axisBorderColor,
    TextStyle? axisTextStyle,
    Color? bullishColor,
    Color? bearishColor,
    Color? bullishWickColor,
    Color? bearishWickColor,
    Color? lineColor,
    Color? areaTopColor,
    Color? areaBottomColor,
    Color? crosshairLineColor,
    Color? crosshairPillColor,
    TextStyle? crosshairPillTextStyle,
    double? lineStrokeWidth,
    double? hollowStrokeWidth,
    double? wickStrokeWidth,
    double? gridStrokeWidth,
    double? ltpDashLength,
    double? ltpGapLength,
    Color? ltpLineColor,
    TextStyle? ltpPillTextStyle,
    Color? surfaceBackgroundColor,
    Color? surfaceTextColor,
  }) {
    return FintechChartTheme(
      backgroundColor: backgroundColor ?? this.backgroundColor,
      gridColor: gridColor ?? this.gridColor,
      axisBorderColor: axisBorderColor ?? this.axisBorderColor,
      axisTextStyle: axisTextStyle ?? this.axisTextStyle,
      bullishColor: bullishColor ?? this.bullishColor,
      bearishColor: bearishColor ?? this.bearishColor,
      bullishWickColor: bullishWickColor ?? this.bullishWickColor,
      bearishWickColor: bearishWickColor ?? this.bearishWickColor,
      lineColor: lineColor ?? this.lineColor,
      areaTopColor: areaTopColor ?? this.areaTopColor,
      areaBottomColor: areaBottomColor ?? this.areaBottomColor,
      crosshairLineColor: crosshairLineColor ?? this.crosshairLineColor,
      crosshairPillColor: crosshairPillColor ?? this.crosshairPillColor,
      crosshairPillTextStyle:
          crosshairPillTextStyle ?? this.crosshairPillTextStyle,
      lineStrokeWidth: lineStrokeWidth ?? this.lineStrokeWidth,
      hollowStrokeWidth: hollowStrokeWidth ?? this.hollowStrokeWidth,
      wickStrokeWidth: wickStrokeWidth ?? this.wickStrokeWidth,
      gridStrokeWidth: gridStrokeWidth ?? this.gridStrokeWidth,
      ltpDashLength: ltpDashLength ?? this.ltpDashLength,
      ltpGapLength: ltpGapLength ?? this.ltpGapLength,
      ltpLineColor: ltpLineColor ?? this.ltpLineColor,
      ltpPillTextStyle: ltpPillTextStyle ?? this.ltpPillTextStyle,
      surfaceBackgroundColor: surfaceBackgroundColor ?? _surfaceBackgroundColor,
      surfaceTextColor: surfaceTextColor ?? _surfaceTextColor,
    );
  }
}

/// Behavioral and layout configuration for a candlestick chart.
class CandleChartConfig {
  /// Creates a [CandleChartConfig].
  const CandleChartConfig({
    this.yAxisWidth = 64.0,
    this.xAxisHeight = 26.0,
    this.minBarSpacing = 2.0,
    this.maxBarSpacing = 48.0,
    this.defaultBarSpacing = 10.0,
    this.defaultRightWhitespaceBars = 4.0,
    this.verticalPaddingFraction = 0.08,
    this.showGrid = true,
    this.showHorizontalGrid = true,
    this.showVerticalGrid = true,
    this.showAxisBorders = true,
    this.showLtpLine = true,
    this.showWatermark = false,
    this.watermarkText,
    this.watermarkSecondaryText,
    this.watermarkColor,
    this.watermarkFontSize = 28.0,
    this.showHighLowLabels = true,
    this.showVolumeOverlay = false,
    this.volumeOverlayHeightFraction = 0.22,
    this.showVolumeProfile = false,
    this.volumeProfileBins = 24,
    this.volumeProfileWidthFraction = 0.24,
    this.showVolumeProfileValueArea = true,
    this.showSessionBreaks = true,
    this.showBarCountdown = false,
    this.useDirectionalLtpColor = false,
    this.decimalPlaces = 2,
    this.priceFormatter,
    this.historyLoadThresholdBars = 15,
    this.renkoBrickSize,
    this.panMode = ChartPanMode.free,
    this.enableMomentumScroll = true,
    this.autoFitLiveRange = true,
    this.enablePictureCache = true,
    this.priceScaleMode = PriceScaleMode.linear,
    this.invertedScale = false,
    this.baselinePrice,
  })  : assert(yAxisWidth > 0),
        assert(xAxisHeight > 0),
        assert(minBarSpacing > 0),
        assert(maxBarSpacing >= minBarSpacing),
        assert(watermarkFontSize > 0),
        assert(
          volumeOverlayHeightFraction > 0 &&
              volumeOverlayHeightFraction <= 0.6,
        );

  /// Width reserved for the right Y-axis label column.
  final double yAxisWidth;

  /// Height reserved for the bottom X-axis timestamp strip.
  final double xAxisHeight;

  /// Minimum logical pixel stride per candle slot when zoomed out.
  final double minBarSpacing;

  /// Maximum logical pixel stride per candle slot when zoomed in.
  final double maxBarSpacing;

  /// Initial logical pixel stride per candle slot.
  final double defaultBarSpacing;

  /// Default empty bars reserved to the right of the latest candle.
  final double defaultRightWhitespaceBars;

  /// Top/bottom price margin fraction inside the plot area.
  final double verticalPaddingFraction;

  /// Whether to paint background X/Y grid lines.
  final bool showGrid;

  /// Whether horizontal price grid lines are visible (when [showGrid] is true).
  final bool showHorizontalGrid;

  /// Whether vertical time grid lines are visible (when [showGrid] is true).
  final bool showVerticalGrid;

  /// Whether axis divider borders are drawn along plot edges.
  final bool showAxisBorders;

  /// Whether to paint the latest close/LTP horizontal dashed line and badge.
  final bool showLtpLine;

  /// Whether to paint a subtle centered watermark behind the series.
  final bool showWatermark;

  /// Primary watermark headline (e.g., symbol name). Defaults to timeframe
  /// label when omitted and [showWatermark] is true.
  final String? watermarkText;

  /// Optional secondary watermark subtitle (e.g., exchange/timeframe).
  final String? watermarkSecondaryText;

  /// Optional override color for the watermark text.
  final Color? watermarkColor;

  /// Primary watermark font size in logical pixels.
  final double watermarkFontSize;

  /// Whether to paint visible range High / Low dot callouts and price tags.
  final bool showHighLowLabels;

  /// Whether to paint translucent volume histogram bars along the bottom of the
  /// main price plot behind the candles.
  final bool showVolumeOverlay;

  /// Max fraction of `plotRect.height` occupied by in-plot volume bars.
  final double volumeOverlayHeightFraction;

  /// Whether to paint Visible Range Volume Profile (`VPVR`) horizontal bars,
  /// Point of Control (`POC`), and 70% Value Area (`VAH`/`VAL`).
  final bool showVolumeProfile;

  /// Number of horizontal price buckets computed for [showVolumeProfile].
  final int volumeProfileBins;

  /// Max horizontal width fraction of `plotRect.width` occupied by VPVR bars.
  final double volumeProfileWidthFraction;

  /// Whether to shade the 70% Value Area band (`VAH`/`VAL`) behind VPVR.
  final bool showVolumeProfileValueArea;

  /// Whether to draw vertical dashed dividers at intraday day/session boundaries.
  final bool showSessionBreaks;

  /// Whether to paint a remaining-time countdown badge below the LTP Y pill.
  final bool showBarCountdown;

  /// Whether the LTP line and Y-axis price pill dynamically color themselves
  /// using [FintechChartTheme.bullishColor] / [FintechChartTheme.bearishColor]
  /// according to the latest candle direction.
  final bool useDirectionalLtpColor;

  /// Price formatting decimal precision.
  final int decimalPlaces;

  /// Optional custom price formatter overriding default decimal formatting
  /// on Y-axis ticks, LTP pill, and crosshair price badge (when in linear/log
  /// modes).
  final PriceLabelFormatter? priceFormatter;

  /// Number of bars from the oldest loaded candle at which
  /// [CandleChartController.onLoadMoreHistory] triggers automatically.
  final int historyLoadThresholdBars;

  /// Optional fixed brick size for [CandleChartType.renko] (auto ATR if null).
  final double? renkoBrickSize;

  /// Active pan constraint mode.
  final ChartPanMode panMode;

  /// Whether horizontal fling gestures trigger inertial deceleration.
  final bool enableMomentumScroll;

  /// When `true` and the user is not actively interacting, incoming live
  /// candles advance the live edge horizontally and expand manual Y bounds if
  /// price moves out of the current vertical view.
  final bool autoFitLiveRange;

  /// When `true` (default), caches static gridlines, watermark, and historical
  /// bars into a GPU `ui.Picture` so intra-candle ticks replay history in one
  /// draw call.
  final bool enablePictureCache;

  /// Vertical Y-axis coordinate mode (linear, logarithmic, percentage, 100).
  final PriceScaleMode priceScaleMode;

  /// Whether the Y-axis is inverted vertically (low prices at top).
  final bool invertedScale;

  /// Optional explicit reference price for [CandleChartType.baseline] and
  /// percentage/indexed scale anchors (auto-derived from first visible bar
  /// when `null`).
  final double? baselinePrice;

  /// Returns a copy with overridden configuration options.
  CandleChartConfig copyWith({
    double? yAxisWidth,
    double? xAxisHeight,
    double? minBarSpacing,
    double? maxBarSpacing,
    double? defaultBarSpacing,
    double? defaultRightWhitespaceBars,
    double? verticalPaddingFraction,
    bool? showGrid,
    bool? showHorizontalGrid,
    bool? showVerticalGrid,
    bool? showAxisBorders,
    bool? showLtpLine,
    bool? showWatermark,
    String? watermarkText,
    String? watermarkSecondaryText,
    Color? watermarkColor,
    double? watermarkFontSize,
    bool? showHighLowLabels,
    bool? showVolumeOverlay,
    double? volumeOverlayHeightFraction,
    bool? showVolumeProfile,
    int? volumeProfileBins,
    double? volumeProfileWidthFraction,
    bool? showVolumeProfileValueArea,
    bool? showSessionBreaks,
    bool? showBarCountdown,
    bool? useDirectionalLtpColor,
    int? decimalPlaces,
    PriceLabelFormatter? priceFormatter,
    bool clearPriceFormatter = false,
    int? historyLoadThresholdBars,
    double? renkoBrickSize,
    ChartPanMode? panMode,
    bool? enableMomentumScroll,
    bool? autoFitLiveRange,
    bool? enablePictureCache,
    PriceScaleMode? priceScaleMode,
    bool? invertedScale,
    double? baselinePrice,
    bool clearBaselinePrice = false,
  }) {
    return CandleChartConfig(
      yAxisWidth: yAxisWidth ?? this.yAxisWidth,
      xAxisHeight: xAxisHeight ?? this.xAxisHeight,
      minBarSpacing: minBarSpacing ?? this.minBarSpacing,
      maxBarSpacing: maxBarSpacing ?? this.maxBarSpacing,
      defaultBarSpacing: defaultBarSpacing ?? this.defaultBarSpacing,
      defaultRightWhitespaceBars:
          defaultRightWhitespaceBars ?? this.defaultRightWhitespaceBars,
      verticalPaddingFraction:
          verticalPaddingFraction ?? this.verticalPaddingFraction,
      showGrid: showGrid ?? this.showGrid,
      showHorizontalGrid: showHorizontalGrid ?? this.showHorizontalGrid,
      showVerticalGrid: showVerticalGrid ?? this.showVerticalGrid,
      showAxisBorders: showAxisBorders ?? this.showAxisBorders,
      showLtpLine: showLtpLine ?? this.showLtpLine,
      showWatermark: showWatermark ?? this.showWatermark,
      watermarkText: watermarkText ?? this.watermarkText,
      watermarkSecondaryText:
          watermarkSecondaryText ?? this.watermarkSecondaryText,
      watermarkColor: watermarkColor ?? this.watermarkColor,
      watermarkFontSize: watermarkFontSize ?? this.watermarkFontSize,
      showHighLowLabels: showHighLowLabels ?? this.showHighLowLabels,
      showVolumeOverlay: showVolumeOverlay ?? this.showVolumeOverlay,
      volumeOverlayHeightFraction:
          volumeOverlayHeightFraction ?? this.volumeOverlayHeightFraction,
      showVolumeProfile: showVolumeProfile ?? this.showVolumeProfile,
      volumeProfileBins: volumeProfileBins ?? this.volumeProfileBins,
      volumeProfileWidthFraction:
          volumeProfileWidthFraction ?? this.volumeProfileWidthFraction,
      showVolumeProfileValueArea:
          showVolumeProfileValueArea ?? this.showVolumeProfileValueArea,
      showSessionBreaks: showSessionBreaks ?? this.showSessionBreaks,
      showBarCountdown: showBarCountdown ?? this.showBarCountdown,
      useDirectionalLtpColor:
          useDirectionalLtpColor ?? this.useDirectionalLtpColor,
      decimalPlaces: decimalPlaces ?? this.decimalPlaces,
      priceFormatter:
          clearPriceFormatter ? null : (priceFormatter ?? this.priceFormatter),
      historyLoadThresholdBars:
          historyLoadThresholdBars ?? this.historyLoadThresholdBars,
      renkoBrickSize: renkoBrickSize ?? this.renkoBrickSize,
      panMode: panMode ?? this.panMode,
      enableMomentumScroll: enableMomentumScroll ?? this.enableMomentumScroll,
      autoFitLiveRange: autoFitLiveRange ?? this.autoFitLiveRange,
      enablePictureCache: enablePictureCache ?? this.enablePictureCache,
      priceScaleMode: priceScaleMode ?? this.priceScaleMode,
      invertedScale: invertedScale ?? this.invertedScale,
      baselinePrice:
          clearBaselinePrice ? null : (baselinePrice ?? this.baselinePrice),
    );
  }
}
