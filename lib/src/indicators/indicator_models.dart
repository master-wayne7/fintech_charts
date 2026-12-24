import 'package:flutter/painting.dart';

import 'study_catalog.dart';

/// Placement target for a technical indicator.
enum IndicatorPlacement {
  /// Drawn directly over the main price candles using the price Y-axis.
  overlay,

  /// Drawn in its own resizable sub-pane with an independent Y-axis.
  subchart,
}

/// Visual plot geometry for an indicator series.
enum IndicatorPlotStyle { line, stepLine, histogram, dots }

/// Catalog of built-in technical indicators (overlays + sub-chart oscillators).
enum IndicatorType {
  sma('SMA', 'Simple Moving Average', IndicatorPlacement.overlay),
  ema('EMA', 'Exponential Moving Average', IndicatorPlacement.overlay),
  wma('WMA', 'Weighted Moving Average', IndicatorPlacement.overlay),
  dema('DEMA', 'Double Exponential MA', IndicatorPlacement.overlay),
  tema('TEMA', 'Triple Exponential MA', IndicatorPlacement.overlay),
  hma('HMA', 'Hull Moving Average', IndicatorPlacement.overlay),
  vwma('VWMA', 'Volume Weighted Moving Average', IndicatorPlacement.overlay),
  vwap('VWAP', 'Volume Weighted Average Price', IndicatorPlacement.overlay),
  bollingerBands('BB', 'Bollinger Bands', IndicatorPlacement.overlay),
  keltnerChannel('KC', 'Keltner Channel', IndicatorPlacement.overlay),
  donchianChannel('DC', 'Donchian Channel', IndicatorPlacement.overlay),
  supertrend('ST', 'Supertrend', IndicatorPlacement.overlay),
  parabolicSar('PSAR', 'Parabolic SAR', IndicatorPlacement.overlay),
  ichimoku('ICHI', 'Ichimoku Cloud', IndicatorPlacement.overlay),
  pivotPoints('PIVOT', 'Pivot Points (CPR)', IndicatorPlacement.overlay),
  autoFib('AFIB', 'Auto Fibonacci Levels', IndicatorPlacement.overlay),
  alma('ALMA', 'Arnaud Legoux Moving Average', IndicatorPlacement.overlay),
  dwma('DWMA', 'Double Weighted Moving Average', IndicatorPlacement.overlay),
  smma('SMMA', 'Smoothed Moving Average', IndicatorPlacement.overlay),
  lsma('LSMA', 'Least Squares Moving Average', IndicatorPlacement.overlay),
  zlema('ZLEMA', 'Zero Lag EMA', IndicatorPlacement.overlay),
  kama('KAMA', 'Kaufman Adaptive Moving Average', IndicatorPlacement.overlay),
  mcGinley('MD', 'McGinley Dynamic', IndicatorPlacement.overlay),
  maCross('MA Cross', 'Moving Average Cross', IndicatorPlacement.overlay),
  maRibbon('Ribbon', 'Moving Average Ribbon', IndicatorPlacement.overlay),
  guppy('GMMA', 'Guppy Multiple Moving Average', IndicatorPlacement.overlay),
  alligator('Alligator', 'Williams Alligator', IndicatorPlacement.overlay),
  envelope('ENV', 'Envelope', IndicatorPlacement.overlay),
  vwapBands('VWAP Bands', 'VWAP with Bands', IndicatorPlacement.overlay),
  chandelierExit('CE', 'Chandelier Exit', IndicatorPlacement.overlay),
  chandeKrollStop('CKS', 'Chande Kroll Stop', IndicatorPlacement.overlay),
  volatilityStop('VStop', 'Volatility Stop', IndicatorPlacement.overlay),
  centralPivotRange('CPR', 'Central Pivot Range', IndicatorPlacement.overlay),
  camarillaPivots('CAM', 'Camarilla Pivot Points', IndicatorPlacement.overlay),
  fibonacciPivots(
    'FIB PIVOT',
    'Fibonacci Pivot Points',
    IndicatorPlacement.overlay,
  ),
  previousDay('PDOHLC', 'Previous Day OHLC', IndicatorPlacement.overlay),
  previousWeek('PWOHLC', 'Previous Week OHLC', IndicatorPlacement.overlay),
  openingRange('ORB', 'Opening Range Breakout', IndicatorPlacement.overlay),
  week52('52W', '52 Week High/Low', IndicatorPlacement.overlay),
  fractals('Fractals', 'Williams Fractals', IndicatorPlacement.overlay),
  zigZag('ZigZag', 'Zig Zag', IndicatorPlacement.overlay),

  volume('VOL', 'Volume', IndicatorPlacement.subchart),
  rsi('RSI', 'Relative Strength Index', IndicatorPlacement.subchart),
  macd(
    'MACD',
    'Moving Average Convergence Divergence',
    IndicatorPlacement.subchart,
  ),
  stochastic('STOCH', 'Stochastic Oscillator', IndicatorPlacement.subchart),
  adx('ADX', 'Average Directional Index', IndicatorPlacement.subchart),
  atr('ATR', 'Average True Range', IndicatorPlacement.subchart),
  cci('CCI', 'Commodity Channel Index', IndicatorPlacement.subchart),
  mfi('MFI', 'Money Flow Index', IndicatorPlacement.subchart),
  obv('OBV', 'On-Balance Volume', IndicatorPlacement.subchart),
  cvd('CVD', 'Cumulative Volume Delta', IndicatorPlacement.subchart),
  williamsR('%R', 'Williams %R', IndicatorPlacement.subchart),
  stochasticRsi('STOCHRSI', 'Stochastic RSI', IndicatorPlacement.subchart),
  aroon('AROON', 'Aroon', IndicatorPlacement.subchart),
  chaikinMoneyFlow('CMF', 'Chaikin Money Flow', IndicatorPlacement.subchart),
  trix('TRIX', 'TRIX (Triple EMA Momentum)', IndicatorPlacement.subchart),
  awesomeOscillator('AO', 'Awesome Oscillator', IndicatorPlacement.subchart),
  rateOfChange('ROC', 'Rate of Change', IndicatorPlacement.subchart),
  standardDeviation('STDEV', 'Standard Deviation', IndicatorPlacement.subchart),
  choppiness('CHOP', 'Choppiness Index', IndicatorPlacement.subchart),
  accumulationDistribution(
    'A/D',
    'Accumulation/Distribution',
    IndicatorPlacement.subchart,
  ),
  advanceDecline(
    'ADR',
    'Advance/Decline Ratio (Bars)',
    IndicatorPlacement.subchart,
  ),
  balanceOfPower('BOP', 'Balance of Power', IndicatorPlacement.subchart),
  chaikinOscillator('CHO', 'Chaikin Oscillator', IndicatorPlacement.subchart),
  chandeMomentum(
    'CMO',
    'Chande Momentum Oscillator',
    IndicatorPlacement.subchart,
  ),
  connorsRsi('CRSI', 'Connors RSI', IndicatorPlacement.subchart),
  coppockCurve('Coppock', 'Coppock Curve', IndicatorPlacement.subchart),
  detrendedPrice(
    'DPO',
    'Detrended Price Oscillator',
    IndicatorPlacement.subchart,
  ),
  elderForce('EFI', 'Elder Force Index', IndicatorPlacement.subchart),
  fisherTransform('Fisher', 'Fisher Transform', IndicatorPlacement.subchart),
  historicalVolatility(
    'HV',
    'Historical Volatility',
    IndicatorPlacement.subchart,
  ),
  massIndex('Mass', 'Mass Index', IndicatorPlacement.subchart),
  momentum('MOM', 'Momentum', IndicatorPlacement.subchart),
  netVolume('NetVol', 'Net Volume', IndicatorPlacement.subchart),
  negativeVolume('NVI', 'Negative Volume Index', IndicatorPlacement.subchart),
  volumeOscillator(
    'PVO',
    'Percentage Volume Oscillator',
    IndicatorPlacement.subchart,
  ),
  priceVolumeTrend('PVT', 'Price Volume Trend', IndicatorPlacement.subchart),
  rankCorrelation('RCI', 'Rank Correlation Index', IndicatorPlacement.subchart),
  relativeVigor('RVGI', 'Relative Vigor Index', IndicatorPlacement.subchart),
  relativeVolatility(
    'RVI',
    'Relative Volatility Index',
    IndicatorPlacement.subchart,
  ),
  smiErgodic('SMI', 'SMI Ergodic Indicator', IndicatorPlacement.subchart),
  squeezeMomentum('SQZ', 'Squeeze Momentum', IndicatorPlacement.subchart),
  trendStrength('TSX', 'Trend Strength Index', IndicatorPlacement.subchart),
  trueStrength('TSI', 'True Strength Index', IndicatorPlacement.subchart),
  ultimateOscillator('UO', 'Ultimate Oscillator', IndicatorPlacement.subchart),
  vortex('VI', 'Vortex Indicator', IndicatorPlacement.subchart),
  waveTrend('WT', 'WaveTrend', IndicatorPlacement.subchart),
  zScore('Z', 'Z-Score', IndicatorPlacement.subchart);

  const IndicatorType(this.shortName, this.displayName, this.defaultPlacement);

  /// Short ticker-style badge label.
  final String shortName;

  /// Full human-readable name.
  final String displayName;

  /// Whether this indicator defaults to overlay or sub-chart placement.
  final IndicatorPlacement defaultPlacement;
}

/// Single calculated series within an [IndicatorOutput].
class IndicatorPlotSeries {
  /// Creates an [IndicatorPlotSeries].
  const IndicatorPlotSeries({
    required this.id,
    required this.label,
    required this.values,
    required this.color,
    this.negativeColor,
    this.style = IndicatorPlotStyle.line,
    this.strokeWidth = 1.5,
  });

  /// Series identifier within the indicator.
  final String id;

  /// Display label (e.g. `'Upper'`, `'RSI'`, `'Histogram'`).
  final String label;

  /// Values aligned 1:1 by index with `candles` (`null` where undefined).
  final List<double?> values;

  /// Primary stroke/fill color.
  final Color color;

  /// Optional negative-value color (used by histograms such as MACD/Volume).
  final Color? negativeColor;

  /// Plot rendering mode.
  final IndicatorPlotStyle style;

  /// Stroke width in logical pixels.
  final double strokeWidth;
}

/// Shaded cloud/channel band filled between two series indices in
/// [IndicatorOutput.series].
class IndicatorCloudBand {
  /// Creates an [IndicatorCloudBand].
  const IndicatorCloudBand({
    required this.upperSeriesIndex,
    required this.lowerSeriesIndex,
    required this.fillColor,
    this.bearishFillColor,
  });

  /// Index of the upper series in `output.series`.
  final int upperSeriesIndex;

  /// Index of the lower series in `output.series`.
  final int lowerSeriesIndex;

  /// Primary fill color (or bullish cloud color when `upper >= lower`).
  final Color fillColor;

  /// Optional bearish cloud fill when `lower > upper` (e.g. Ichimoku).
  final Color? bearishFillColor;
}

/// Horizontal reference threshold line in an indicator pane (e.g. RSI 70/30).
class IndicatorHorizontalLevel {
  /// Creates an [IndicatorHorizontalLevel].
  const IndicatorHorizontalLevel({
    required this.value,
    required this.color,
    this.label,
    this.dashed = true,
  });

  /// Reference Y value.
  final double value;

  /// Line color.
  final Color color;

  /// Optional level label.
  final String? label;

  /// Whether the line is dashed.
  final bool dashed;
}

/// Complete calculated output of one [IndicatorInstanceConfig] over a candle
/// series.
class IndicatorOutput {
  /// Creates an [IndicatorOutput].
  const IndicatorOutput({
    required this.instanceId,
    required this.type,
    required this.title,
    required this.placement,
    required this.series,
    this.bands = const <IndicatorCloudBand>[],
    this.levels = const <IndicatorHorizontalLevel>[],
    this.yMinHint,
    this.yMaxHint,
  });

  /// Owning indicator instance ID.
  final String instanceId;

  /// Indicator type.
  final IndicatorType type;

  /// Formatted legend title (e.g. `'EMA (20)'`).
  final String title;

  /// Target placement (`overlay` or `subchart`).
  final IndicatorPlacement placement;

  /// Computed plot series aligned to candle indices.
  final List<IndicatorPlotSeries> series;

  /// Shaded bands between series pairs.
  final List<IndicatorCloudBand> bands;

  /// Horizontal reference levels (e.g. `30`, `70`, `0`).
  final List<IndicatorHorizontalLevel> levels;

  /// Optional fixed/suggested Y minimum (e.g. `0` for RSI/Stochastic).
  final double? yMinHint;

  /// Optional fixed/suggested Y maximum (e.g. `100` for RSI/Stochastic).
  final double? yMaxHint;
}

/// User-configurable instance parameters for an indicator on a chart.
class IndicatorInstanceConfig {
  /// Creates an [IndicatorInstanceConfig].
  const IndicatorInstanceConfig({
    required this.id,
    required this.type,
    this.params = const <String, num>{},
    this.colors = const <Color>[],
    this.visible = true,
    this.subChartHeight = 110.0,
  });

  /// Deserializes from JSON.
  factory IndicatorInstanceConfig.fromJson(Map<String, dynamic> json) {
    final rawParams =
        (json['params'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final params = <String, num>{
      for (final e in rawParams.entries)
        if (e.value is num) e.key: e.value as num,
    };
    final rawColors = (json['colors'] as List<dynamic>?) ?? const <dynamic>[];
    final colors = rawColors
        .whereType<num>()
        .map((c) => Color(c.toInt()))
        .toList(growable: false);

    return IndicatorInstanceConfig(
      id: json['id'] as String,
      type: IndicatorType.values.byName(json['type'] as String),
      params: Map<String, num>.unmodifiable(params),
      colors: List<Color>.unmodifiable(colors),
      visible: json['visible'] as bool? ?? true,
      subChartHeight: (json['subChartHeight'] as num?)?.toDouble() ?? 110.0,
    );
  }

  /// Creates a default configuration for [type] with standard parameters.
  factory IndicatorInstanceConfig.defaults(
    IndicatorType type, {
    required String id,
  }) {
    return switch (type) {
      IndicatorType.sma => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 20},
        colors: const <Color>[Color(0xFF38BDF8)],
      ),
      IndicatorType.ema => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 20},
        colors: const <Color>[Color(0xFFF59E0B)],
      ),
      IndicatorType.wma ||
      IndicatorType.dema ||
      IndicatorType.tema ||
      IndicatorType.hma ||
      IndicatorType.vwma => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 20},
        colors: const <Color>[Color(0xFFA855F7)],
      ),
      IndicatorType.vwap => IndicatorInstanceConfig(
        id: id,
        type: type,
        colors: const <Color>[Color(0xFFEC4899)],
      ),
      IndicatorType.bollingerBands => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 20, 'stdDev': 2.0},
        colors: const <Color>[
          Color(0xFF38BDF8),
          Color(0xFFF59E0B),
          Color(0xFF38BDF8),
        ],
      ),
      IndicatorType.keltnerChannel => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 20, 'multiplier': 1.5},
        colors: const <Color>[
          Color(0xFF22D3EE),
          Color(0xFF94A3B8),
          Color(0xFF22D3EE),
        ],
      ),
      IndicatorType.donchianChannel => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 20},
        colors: const <Color>[
          Color(0xFF14B8A6),
          Color(0xFF94A3B8),
          Color(0xFF14B8A6),
        ],
      ),
      IndicatorType.supertrend => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 10, 'multiplier': 3.0},
        colors: const <Color>[Color(0xFF16A34A), Color(0xFFEF4444)],
      ),
      IndicatorType.parabolicSar => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'step': 0.02, 'maxStep': 0.2},
        colors: const <Color>[Color(0xFFFACC15)],
      ),
      IndicatorType.ichimoku => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'conversion': 9, 'base': 26, 'spanB': 52},
        colors: const <Color>[
          Color(0xFF38BDF8),
          Color(0xFFEF4444),
          Color(0xFF16A34A),
          Color(0xFFEF4444),
        ],
      ),
      IndicatorType.pivotPoints => IndicatorInstanceConfig(
        id: id,
        type: type,
        colors: const <Color>[
          Color(0xFFF59E0B),
          Color(0xFF16A34A),
          Color(0xFFEF4444),
        ],
      ),
      IndicatorType.autoFib => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'lookback': 50},
        colors: const <Color>[Color(0xFF38BDF8)],
      ),
      IndicatorType.volume => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'maPeriod': 20},
        colors: const <Color>[
          Color(0xFF16A34A),
          Color(0xFFEF4444),
          Color(0xFFF59E0B),
        ],
      ),
      IndicatorType.rsi => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 14},
        colors: const <Color>[Color(0xFFA855F7)],
      ),
      IndicatorType.macd => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'fast': 12, 'slow': 26, 'signal': 9},
        colors: const <Color>[
          Color(0xFF38BDF8),
          Color(0xFFF59E0B),
          Color(0xFF16A34A),
          Color(0xFFEF4444),
        ],
      ),
      IndicatorType.stochastic => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'kPeriod': 14, 'dPeriod': 3},
        colors: const <Color>[Color(0xFF38BDF8), Color(0xFFF59E0B)],
      ),
      IndicatorType.adx => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 14},
        colors: const <Color>[
          Color(0xFFF8FAFC),
          Color(0xFF16A34A),
          Color(0xFFEF4444),
        ],
      ),
      IndicatorType.atr ||
      IndicatorType.cci ||
      IndicatorType.mfi ||
      IndicatorType.williamsR ||
      IndicatorType.choppiness => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 14},
        colors: const <Color>[Color(0xFF38BDF8)],
      ),
      IndicatorType.obv || IndicatorType.cvd => IndicatorInstanceConfig(
        id: id,
        type: type,
        colors: const <Color>[Color(0xFF14B8A6), Color(0xFFEF4444)],
      ),
      IndicatorType.stochasticRsi => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{
          'period': 14,
          'stochPeriod': 14,
          'smoothK': 3,
          'smoothD': 3,
        },
        colors: const <Color>[Color(0xFF38BDF8), Color(0xFFF59E0B)],
      ),
      IndicatorType.aroon => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 14},
        colors: const <Color>[Color(0xFF16A34A), Color(0xFFEF4444)],
      ),
      IndicatorType.chaikinMoneyFlow ||
      IndicatorType.standardDeviation => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 20},
        colors: const <Color>[Color(0xFF14B8A6)],
      ),
      IndicatorType.trix => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 18, 'signal': 9},
        colors: const <Color>[Color(0xFF38BDF8), Color(0xFFF59E0B)],
      ),
      IndicatorType.awesomeOscillator => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'fast': 5, 'slow': 34},
        colors: const <Color>[Color(0xFF16A34A), Color(0xFFEF4444)],
      ),
      IndicatorType.rateOfChange => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: const <String, num>{'period': 9},
        colors: const <Color>[Color(0xFF38BDF8)],
      ),
      _ => IndicatorInstanceConfig(
        id: id,
        type: type,
        params: studyCatalog[type]!.params,
        colors: <Color>[for (final p in studyCatalog[type]!.plots) p.color],
      ),
    };
  }

  /// Unique instance ID.
  final String id;

  /// Indicator algorithm.
  final IndicatorType type;

  /// Numeric parameter map (e.g. `period`, `fast`, `slow`, `signal`).
  final Map<String, num> params;

  /// Custom color palette overrides.
  final List<Color> colors;

  /// Whether this indicator is currently painted.
  final bool visible;

  /// Preferred pane height when [type] places on
  /// [IndicatorPlacement.subchart].
  final double subChartHeight;

  /// Reads an integer parameter with [fallback].
  int intParam(String key, int fallback) => (params[key] ?? fallback).toInt();

  /// Reads a double parameter with [fallback].
  double doubleParam(String key, double fallback) =>
      (params[key] ?? fallback).toDouble();

  /// Reads color at [index] or returns [fallback].
  Color colorAt(int index, Color fallback) =>
      index >= 0 && index < colors.length ? colors[index] : fallback;

  /// Returns a copy with overridden fields.
  IndicatorInstanceConfig copyWith({
    String? id,
    IndicatorType? type,
    Map<String, num>? params,
    List<Color>? colors,
    bool? visible,
    double? subChartHeight,
  }) {
    return IndicatorInstanceConfig(
      id: id ?? this.id,
      type: type ?? this.type,
      params: params ?? this.params,
      colors: colors ?? this.colors,
      visible: visible ?? this.visible,
      subChartHeight: subChartHeight ?? this.subChartHeight,
    );
  }

  /// Serializes to JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'type': type.name,
    'params': params,
    'colors': colors.map((c) => c.toARGB32()).toList(growable: false),
    'visible': visible,
    'subChartHeight': subChartHeight,
  };
}

/// Reusable saved set of indicator configurations.
class IndicatorTemplate {
  /// Creates an [IndicatorTemplate].
  const IndicatorTemplate({
    required this.id,
    required this.name,
    required this.indicators,
  });

  /// Template identifier.
  final String id;

  /// Display name.
  final String name;

  /// Indicator configs bundled in this template.
  final List<IndicatorInstanceConfig> indicators;
}
