import 'dart:ui';

/// Tool categories matching the drawing toolbar flyout groups.
enum DrawingToolGroup {
  /// Pointer selection and crosshair cursor modes.
  cursors('Cursors'),

  /// Lines, rays, arrows, and parallel channels.
  lines('Trend Line Tools'),

  /// Fibonacci retracements/extensions and Gann geometry tools.
  fibAndGann('Gann & Fibonacci'),

  /// Elliot Wave 3/5/combo wave counters.
  elliotWaves('Elliot Waves'),

  /// Geometric shapes and freehand paths.
  shapes('Geometric Shapes & Brush'),

  /// Text labels and arrow markers.
  annotations('Annotation Tools'),

  /// Measurement, range boxes, long/short R:R, and Anchored VWAP.
  measurementAndTrading('Forecasting & Measurement');

  const DrawingToolGroup(this.label);

  /// Human-readable group name.
  final String label;
}

/// Complete catalog of 37 chart drawing tools and cursor modes.
enum DrawingType {
  pointerCursor('Pointer', DrawingToolGroup.cursors),
  crosshair('Crosshair', DrawingToolGroup.cursors),

  trendline('Trendline', DrawingToolGroup.lines),
  horizontalLine('Horizontal Line', DrawingToolGroup.lines),
  horizontalRay('Horizontal Ray', DrawingToolGroup.lines),
  ray('Ray', DrawingToolGroup.lines),
  extendedLine('Extended Line', DrawingToolGroup.lines),
  verticalLine('Vertical Line', DrawingToolGroup.lines),
  arrow('Arrow', DrawingToolGroup.lines),
  parallelChannel('Parallel Channel', DrawingToolGroup.lines),

  fibonacciRetracement('Fib Retracement', DrawingToolGroup.fibAndGann),
  fibonacciExtension('Fib Extension', DrawingToolGroup.fibAndGann),
  gannBox('Gann Box', DrawingToolGroup.fibAndGann),
  gannFan('Gann Fan', DrawingToolGroup.fibAndGann),
  gannSquare('Gann Square', DrawingToolGroup.fibAndGann),
  gannSquareFixed('Gann Square Fixed', DrawingToolGroup.fibAndGann),

  elliotImpulse('Elliot Impulse Wave (12345)', DrawingToolGroup.elliotWaves),
  elliotCorrection('Elliot Correction Wave (ABC)', DrawingToolGroup.elliotWaves),
  elliotTriangle('Elliot Triangle Wave (ABCDE)', DrawingToolGroup.elliotWaves),
  elliotDoubleCombo('Elliot Double Combo (WXY)', DrawingToolGroup.elliotWaves),
  elliotTripleCombo('Elliot Triple Combo (WXYXZ)', DrawingToolGroup.elliotWaves),

  rectangle('Rectangle', DrawingToolGroup.shapes),
  circle('Circle', DrawingToolGroup.shapes),
  triangle('Triangle', DrawingToolGroup.shapes),
  brush('Brush', DrawingToolGroup.shapes),
  path('Path', DrawingToolGroup.shapes),

  text('Text', DrawingToolGroup.annotations),
  anchorText('Anchored Text', DrawingToolGroup.annotations),
  arrowMarkUp('Arrow Mark Up', DrawingToolGroup.annotations),
  arrowMarkDown('Arrow Mark Down', DrawingToolGroup.annotations),

  measure('Measure', DrawingToolGroup.measurementAndTrading),
  priceRange('Price Range', DrawingToolGroup.measurementAndTrading),
  dateRange('Date Range', DrawingToolGroup.measurementAndTrading),
  datePriceRange('Date & Price Range', DrawingToolGroup.measurementAndTrading),
  longPosition('Long Position', DrawingToolGroup.measurementAndTrading),
  shortPosition('Short Position', DrawingToolGroup.measurementAndTrading),
  anchoredVwap('Anchored VWAP', DrawingToolGroup.measurementAndTrading);

  const DrawingType(this.label, this.group);

  /// Human-readable tool name.
  final String label;

  /// Toolbar group this tool belongs to.
  final DrawingToolGroup group;

  /// Whether this entry is a cursor/navigation tool rather than a persisted drawing.
  bool get isCursorTool => group == DrawingToolGroup.cursors;
}

/// Magnet snapping intensity when placing or dragging drawing anchor points.
enum ChartMagnetMode {
  /// No snapping; uses exact pointer coordinates.
  off('Off'),

  /// Snaps to candle OHLC only when pointer is near an OHLC level.
  weak('Weak Magnet'),

  /// Always snaps to the nearest candle OHLC level at the pointer's bar.
  strong('Strong Magnet'),

  /// Snaps toward local swing high/low liquidity levels near the pointer.
  liquidity('Liquidity Magnet');

  const ChartMagnetMode(this.label);

  /// Display label.
  final String label;
}

/// Stroke dash styles supported by drawings.
enum ChartDrawLineStyle {
  solid,
  dashed,
  dotted,
}

/// Horizontal text alignment inside drawing labels.
enum ChartDrawHorizontalAlignment {
  left,
  center,
  right,
}

/// Vertical text alignment inside drawing labels.
enum ChartDrawVerticalAlignment {
  top,
  middle,
  bottom,
}

/// Immutable stroke and fill appearance attributes for a chart drawing.
class DrawingStyle {
  /// Creates a [DrawingStyle].
  const DrawingStyle({
    this.color = const Color(0xFF38BDF8),
    this.strokeWidth = 1.75,
    this.lineStyle = ChartDrawLineStyle.solid,
    this.fillColor = const Color(0x2238BDF8),
    this.showBackground = true,
    this.textColor = const Color(0xFFF8FAFC),
    this.fontSize = 12.0,
    this.bold = false,
    this.italic = false,
    this.horizontalAlignment = ChartDrawHorizontalAlignment.center,
    this.verticalAlignment = ChartDrawVerticalAlignment.middle,
  });

  /// Deserializes a [DrawingStyle] from JSON.
  factory DrawingStyle.fromJson(Map<String, dynamic> json) {
    return DrawingStyle(
      color: Color((json['color'] as num?)?.toInt() ?? 0xFF38BDF8),
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 1.75,
      lineStyle: ChartDrawLineStyle.values.byName(
        json['lineStyle'] as String? ?? ChartDrawLineStyle.solid.name,
      ),
      fillColor: Color((json['fillColor'] as num?)?.toInt() ?? 0x2238BDF8),
      showBackground: json['showBackground'] as bool? ?? true,
      textColor: Color((json['textColor'] as num?)?.toInt() ?? 0xFFF8FAFC),
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 12.0,
      bold: json['bold'] as bool? ?? false,
      italic: json['italic'] as bool? ?? false,
      horizontalAlignment: ChartDrawHorizontalAlignment.values.byName(
        json['horizontalAlignment'] as String? ??
            ChartDrawHorizontalAlignment.center.name,
      ),
      verticalAlignment: ChartDrawVerticalAlignment.values.byName(
        json['verticalAlignment'] as String? ??
            ChartDrawVerticalAlignment.middle.name,
      ),
    );
  }

  /// Primary stroke color.
  final Color color;

  /// Line thickness in logical pixels.
  final double strokeWidth;

  /// Solid, dashed, or dotted pattern.
  final ChartDrawLineStyle lineStyle;

  /// Interior fill color for shapes, channels, and range zones.
  final Color fillColor;

  /// Whether interior fill is painted.
  final bool showBackground;

  /// Label text color.
  final Color textColor;

  /// Label font size.
  final double fontSize;

  /// Whether label text is bold.
  final bool bold;

  /// Whether label text is italic.
  final bool italic;

  /// Label horizontal alignment.
  final ChartDrawHorizontalAlignment horizontalAlignment;

  /// Label vertical alignment.
  final ChartDrawVerticalAlignment verticalAlignment;

  /// Returns a copy with overridden properties.
  DrawingStyle copyWith({
    Color? color,
    double? strokeWidth,
    ChartDrawLineStyle? lineStyle,
    Color? fillColor,
    bool? showBackground,
    Color? textColor,
    double? fontSize,
    bool? bold,
    bool? italic,
    ChartDrawHorizontalAlignment? horizontalAlignment,
    ChartDrawVerticalAlignment? verticalAlignment,
  }) {
    return DrawingStyle(
      color: color ?? this.color,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      lineStyle: lineStyle ?? this.lineStyle,
      fillColor: fillColor ?? this.fillColor,
      showBackground: showBackground ?? this.showBackground,
      textColor: textColor ?? this.textColor,
      fontSize: fontSize ?? this.fontSize,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      horizontalAlignment: horizontalAlignment ?? this.horizontalAlignment,
      verticalAlignment: verticalAlignment ?? this.verticalAlignment,
    );
  }

  /// Serializes this style to JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'color': color.toARGB32(),
        'strokeWidth': strokeWidth,
        'lineStyle': lineStyle.name,
        'fillColor': fillColor.toARGB32(),
        'showBackground': showBackground,
        'textColor': textColor.toARGB32(),
        'fontSize': fontSize,
        'bold': bold,
        'italic': italic,
        'horizontalAlignment': horizontalAlignment.name,
        'verticalAlignment': verticalAlignment.name,
      };

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DrawingStyle &&
            other.color == color &&
            other.strokeWidth == strokeWidth &&
            other.lineStyle == lineStyle &&
            other.fillColor == fillColor &&
            other.showBackground == showBackground &&
            other.textColor == textColor &&
            other.fontSize == fontSize &&
            other.bold == bold &&
            other.italic == italic &&
            other.horizontalAlignment == horizontalAlignment &&
            other.verticalAlignment == verticalAlignment);
  }

  @override
  int get hashCode => Object.hash(
        color,
        strokeWidth,
        lineStyle,
        fillColor,
        showBackground,
        textColor,
        fontSize,
        bold,
        italic,
        horizontalAlignment,
        verticalAlignment,
      );
}
