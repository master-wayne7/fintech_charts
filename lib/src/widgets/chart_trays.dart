import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../models/candle.dart';
import '../models/chart_type.dart';

/// Pure-`widgets.dart` top action tray with symbol badge, preset + custom
/// timeframe switcher, chart-type cycle button, and optional toolbar triggers
/// (Indicators, Canvas Settings, Export Snapshot, Dual Layout).
class ChartTopTray extends StatefulWidget {
  /// Creates a [ChartTopTray].
  const ChartTopTray({
    super.key,
    required this.controller,
    this.symbolLabel = 'SYMBOL',
    this.availableTimeframes = const <Timeframe>[
      Timeframe.m1,
      Timeframe.m5,
      Timeframe.m15,
      Timeframe.h1,
      Timeframe.d1,
    ],
    this.allowCustomTimeframe = true,
    this.onTimeframeSelected,
    this.onOpenIndicators,
    this.onOpenCanvasSettings,
    this.onExportSnapshot,
    this.onToggleDualChart,
    this.onSymbolTap,
    this.isDualChartActive = false,
    this.backgroundColor = const Color(0xFF0F1622),
    this.surfaceColor = const Color(0xFF1E293B),
    this.borderColor = const Color(0xFF262E3D),
    this.accentColor = const Color(0xFF38BDF8),
    this.foregroundColor = const Color(0xFFE2E8F0),
    this.mutedColor = const Color(0xFF94A3B8),
  });

  /// Main chart controller.
  final CandleChartController controller;

  /// Symbol label displayed at the left edge of the tray.
  final String symbolLabel;

  /// Ordered preset timeframes rendered as direct selector pills.
  final List<Timeframe> availableTimeframes;

  /// Whether users can add/activate custom intervals (e.g. `7m`, `45m`, `2h`).
  final bool allowCustomTimeframe;

  /// Optional callback invoked when a preset or custom timeframe is chosen
  /// (useful when the app resamples or fetches candles for that interval).
  final ValueChanged<Timeframe>? onTimeframeSelected;

  /// Optional callback for an Indicators panel button.
  final VoidCallback? onOpenIndicators;

  /// Optional callback for a Canvas Settings sheet button.
  final VoidCallback? onOpenCanvasSettings;

  /// Optional callback for exporting an offscreen chart snapshot.
  final VoidCallback? onExportSnapshot;

  /// Optional callback for toggling dual-chart mode.
  final VoidCallback? onToggleDualChart;

  /// Optional callback when clicking the symbol label (opens Symbol Search).
  final VoidCallback? onSymbolTap;

  /// Active visual state for the dual-chart toggle pill.
  final bool isDualChartActive;

  /// Bar background color.
  final Color backgroundColor;

  /// Pill background color.
  final Color surfaceColor;

  /// Border color.
  final Color borderColor;

  /// Highlight color for active timeframe / active dual toggle.
  final Color accentColor;

  /// Primary text color.
  final Color foregroundColor;

  /// Secondary text color.
  final Color mutedColor;

  @override
  State<ChartTopTray> createState() => _ChartTopTrayState();
}

class _ChartTopTrayState extends State<ChartTopTray> {
  final List<Timeframe> _customTimeframes = <Timeframe>[];
  bool _showCustomCreator = false;
  int _customValue = 7;
  TimeframeUnit _customUnit = TimeframeUnit.minute;

  void _selectTimeframe(Timeframe tf) {
    widget.controller.setTimeframe(tf);
    widget.onTimeframeSelected?.call(tf);
  }

  void _applyCustomTimeframe() {
    final tf = Timeframe(_customValue, _customUnit);
    if (!widget.availableTimeframes.contains(tf) &&
        !_customTimeframes.contains(tf)) {
      _customTimeframes.add(tf);
    }
    _showCustomCreator = false;
    _selectTimeframe(tf);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, _) {
        final activeTf = widget.controller.timeframe;
        final combinedTimeframes = <Timeframe>[
          ...widget.availableTimeframes,
          ..._customTimeframes.where(
            (Timeframe t) => !widget.availableTimeframes.contains(t),
          ),
        ];
        if (!combinedTimeframes.contains(activeTf)) {
          combinedTimeframes.add(activeTf);
        }

        return Container(
          decoration: BoxDecoration(
            color: widget.backgroundColor,
            border: Border(bottom: BorderSide(color: widget.borderColor)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    if (widget.onSymbolTap != null)
                      GestureDetector(
                        key: const ValueKey<String>('tray_symbol_search'),
                        onTap: widget.onSymbolTap,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: widget.surfaceColor,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: widget.borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                'Q  ${widget.symbolLabel} ▾',
                                style: TextStyle(
                                  color: widget.foregroundColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Text(
                        widget.symbolLabel,
                        style: TextStyle(
                          color: widget.foregroundColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    const SizedBox(width: 10),
                    for (final tf in combinedTimeframes) ...<Widget>[
                      _TrayPill(
                        key: ValueKey<String>('tf_${tf.label}'),
                        label: tf.label,
                        active: tf == activeTf,
                        surfaceColor: widget.surfaceColor,
                        borderColor: widget.borderColor,
                        accentColor: widget.accentColor,
                        foregroundColor: widget.foregroundColor,
                        onTap: () => _selectTimeframe(tf),
                      ),
                      const SizedBox(width: 4),
                    ],
                    if (widget.allowCustomTimeframe) ...<Widget>[
                      _TrayPill(
                        key: const ValueKey<String>('tf_custom_toggle'),
                        label: '+TF',
                        active: _showCustomCreator,
                        surfaceColor: widget.surfaceColor,
                        borderColor: widget.borderColor,
                        accentColor: widget.accentColor,
                        foregroundColor: widget.mutedColor,
                        onTap: () {
                          setState(() {
                            _showCustomCreator = !_showCustomCreator;
                          });
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                    ChartStyleMenuButton(
                      currentType: widget.controller.chartType,
                      surfaceColor: widget.surfaceColor,
                      borderColor: widget.borderColor,
                      accentColor: widget.accentColor,
                      foregroundColor: widget.foregroundColor,
                      onSelectType: widget.controller.setChartType,
                    ),
                    if (widget.onOpenIndicators != null) ...<Widget>[
                      const SizedBox(width: 6),
                      _TrayPill(
                        key: const ValueKey<String>('tray_indicators'),
                        label: 'Indicators',
                        active: false,
                        surfaceColor: widget.surfaceColor,
                        borderColor: widget.borderColor,
                        accentColor: widget.accentColor,
                        foregroundColor: widget.foregroundColor,
                        onTap: widget.onOpenIndicators!,
                      ),
                    ],
                    if (widget.onOpenCanvasSettings != null) ...<Widget>[
                      const SizedBox(width: 6),
                      _TrayPill(
                        key: const ValueKey<String>('tray_canvas_settings'),
                        label: 'Settings',
                        active: false,
                        surfaceColor: widget.surfaceColor,
                        borderColor: widget.borderColor,
                        accentColor: widget.accentColor,
                        foregroundColor: widget.foregroundColor,
                        onTap: widget.onOpenCanvasSettings!,
                      ),
                    ],
                    if (widget.onToggleDualChart != null) ...<Widget>[
                      const SizedBox(width: 6),
                      _TrayPill(
                        key: const ValueKey<String>('tray_dual_chart'),
                        label: 'Dual',
                        active: widget.isDualChartActive,
                        surfaceColor: widget.surfaceColor,
                        borderColor: widget.borderColor,
                        accentColor: widget.accentColor,
                        foregroundColor: widget.foregroundColor,
                        onTap: widget.onToggleDualChart!,
                      ),
                    ],
                    if (widget.onExportSnapshot != null) ...<Widget>[
                      const SizedBox(width: 6),
                      _TrayPill(
                        key: const ValueKey<String>('tray_snapshot'),
                        label: 'Snapshot',
                        active: false,
                        surfaceColor: widget.surfaceColor,
                        borderColor: widget.borderColor,
                        accentColor: widget.accentColor,
                        foregroundColor: widget.foregroundColor,
                        onTap: widget.onExportSnapshot!,
                      ),
                    ],
                  ],
                ),
              ),
              if (_showCustomCreator) ...<Widget>[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      'Custom:',
                      style: TextStyle(color: widget.mutedColor, fontSize: 11),
                    ),
                    _TrayPill(
                      key: const ValueKey<String>('custom_tf_dec'),
                      label: '−',
                      active: false,
                      surfaceColor: widget.surfaceColor,
                      borderColor: widget.borderColor,
                      accentColor: widget.accentColor,
                      foregroundColor: widget.foregroundColor,
                      onTap: () {
                        setState(() {
                          _customValue = (_customValue - 1).clamp(1, 240);
                        });
                      },
                    ),
                    Text(
                      '$_customValue',
                      style: TextStyle(
                        color: widget.foregroundColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    _TrayPill(
                      key: const ValueKey<String>('custom_tf_inc'),
                      label: '+',
                      active: false,
                      surfaceColor: widget.surfaceColor,
                      borderColor: widget.borderColor,
                      accentColor: widget.accentColor,
                      foregroundColor: widget.foregroundColor,
                      onTap: () {
                        setState(() {
                          _customValue = (_customValue + 1).clamp(1, 240);
                        });
                      },
                    ),
                    for (final unit in <TimeframeUnit>[
                      TimeframeUnit.second,
                      TimeframeUnit.minute,
                      TimeframeUnit.hour,
                      TimeframeUnit.day,
                    ])
                      _TrayPill(
                        key: ValueKey<String>('custom_tf_unit_${unit.name}'),
                        label: _unitShort(unit),
                        active: _customUnit == unit,
                        surfaceColor: widget.surfaceColor,
                        borderColor: widget.borderColor,
                        accentColor: widget.accentColor,
                        foregroundColor: widget.foregroundColor,
                        onTap: () => setState(() => _customUnit = unit),
                      ),
                    _TrayPill(
                      key: const ValueKey<String>('custom_tf_apply'),
                      label:
                          'Apply ${Timeframe(_customValue, _customUnit).label}',
                      active: true,
                      surfaceColor: widget.surfaceColor,
                      borderColor: widget.borderColor,
                      accentColor: widget.accentColor,
                      foregroundColor: widget.foregroundColor,
                      onTap: _applyCustomTimeframe,
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  String _unitShort(TimeframeUnit unit) {
    return switch (unit) {
      TimeframeUnit.second => 's',
      TimeframeUnit.minute => 'm',
      TimeframeUnit.hour => 'h',
      TimeframeUnit.day => 'D',
      TimeframeUnit.week => 'W',
      TimeframeUnit.month => 'M',
    };
  }
}

/// Pure-`widgets.dart` bottom utility tray providing quick viewport actions
/// (Zoom In/Out, Auto Y, Reset, Scroll Latest, Log toggle).
class ChartBottomTray extends StatelessWidget {
  /// Creates a [ChartBottomTray].
  const ChartBottomTray({
    super.key,
    required this.controller,
    this.backgroundColor = const Color(0xFF0F1622),
    this.surfaceColor = const Color(0xFF1E293B),
    this.borderColor = const Color(0xFF262E3D),
    this.accentColor = const Color(0xFF38BDF8),
    this.foregroundColor = const Color(0xFFE2E8F0),
  });

  /// Chart controller driven by the quick utility buttons.
  final CandleChartController controller;

  /// Tray bar background color.
  final Color backgroundColor;

  /// Button background color.
  final Color surfaceColor;

  /// Border color.
  final Color borderColor;

  /// Active state accent color.
  final Color accentColor;

  /// Button text color.
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, _) {
        return Container(
          decoration: BoxDecoration(
            color: backgroundColor,
            border: Border(top: BorderSide(color: borderColor)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                _TrayPill(
                  key: const ValueKey<String>('bottom_zoom_out'),
                  label: 'Zoom −',
                  active: false,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  accentColor: accentColor,
                  foregroundColor: foregroundColor,
                  onTap: () => controller.zoomX(
                    0.8,
                    plotRect: const Rect.fromLTWH(0, 0, 800, 400),
                  ),
                ),
                const SizedBox(width: 6),
                _TrayPill(
                  key: const ValueKey<String>('bottom_zoom_in'),
                  label: 'Zoom +',
                  active: false,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  accentColor: accentColor,
                  foregroundColor: foregroundColor,
                  onTap: () => controller.zoomX(
                    1.25,
                    plotRect: const Rect.fromLTWH(0, 0, 800, 400),
                  ),
                ),
                const SizedBox(width: 6),
                _TrayPill(
                  key: const ValueKey<String>('bottom_log'),
                  label: 'Log',
                  active: controller.isLogScale,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  accentColor: accentColor,
                  foregroundColor: foregroundColor,
                  onTap: () => controller.setLogScale(!controller.isLogScale),
                ),
                const SizedBox(width: 6),
                _TrayPill(
                  key: const ValueKey<String>('bottom_auto_y'),
                  label: 'Auto Y',
                  active: controller.autoScaleY,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  accentColor: accentColor,
                  foregroundColor: foregroundColor,
                  onTap: controller.resetAutoScaleY,
                ),
                const SizedBox(width: 6),
                _TrayPill(
                  key: const ValueKey<String>('bottom_latest'),
                  label: 'Latest',
                  active: false,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  accentColor: accentColor,
                  foregroundColor: foregroundColor,
                  onTap: controller.scrollToLatest,
                ),
                const SizedBox(width: 6),
                _TrayPill(
                  key: const ValueKey<String>('bottom_reset'),
                  label: 'Reset',
                  active: false,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  accentColor: accentColor,
                  foregroundColor: foregroundColor,
                  onTap: controller.resetView,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TrayPill extends StatelessWidget {
  const _TrayPill({
    super.key,
    required this.label,
    required this.active,
    required this.surfaceColor,
    required this.borderColor,
    required this.accentColor,
    required this.foregroundColor,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color surfaceColor;
  final Color borderColor;
  final Color accentColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? accentColor.withValues(alpha: 0.18) : surfaceColor,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: active ? accentColor : borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? accentColor : foregroundColor,
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// Pure-`widgets.dart` dropdown button displaying all 7 [CandleChartType]
/// styles with mini vector glyphs, active checkmark, and `Escape` dismissal.
class ChartStyleMenuButton extends StatefulWidget {
  /// Creates a [ChartStyleMenuButton].
  const ChartStyleMenuButton({
    super.key = const ValueKey<String>('tray_cycle_chart_type'),
    required this.currentType,
    required this.surfaceColor,
    required this.borderColor,
    required this.accentColor,
    required this.foregroundColor,
    required this.onSelectType,
    this.showBorder = true,
    this.compactIconOnly = false,
  });

  /// Active chart type.
  final CandleChartType currentType;

  /// Surface background color for button/menu.
  final Color surfaceColor;

  /// Border color for button/menu.
  final Color borderColor;

  /// Active highlight color.
  final Color accentColor;

  /// Foreground text/icon color.
  final Color foregroundColor;

  /// Called when user selects a chart style.
  final ValueChanged<CandleChartType> onSelectType;

  /// Whether to paint an outlined pill border around the button.
  final bool showBorder;

  /// Whether to show only the style glyph + chevron instead of the full label.
  final bool compactIconOnly;

  @override
  State<ChartStyleMenuButton> createState() => _ChartStyleMenuButtonState();
}

class _ChartStyleMenuButtonState extends State<ChartStyleMenuButton> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();

  static String _labelFor(CandleChartType type) {
    return switch (type) {
      CandleChartType.candle => 'Candle',
      CandleChartType.hollowCandle => 'Hollow Candle',
      CandleChartType.ohlcBars => 'OHLC Bars',
      CandleChartType.heikinAshi => 'Heikin Ashi',
      CandleChartType.renko => 'Renko',
      CandleChartType.line => 'Line',
      CandleChartType.stepLine => 'Step Line',
      CandleChartType.area => 'Area',
      CandleChartType.baseline => 'Baseline',
      CandleChartType.columns => 'Columns',
    };
  }

  static String _glyphFor(CandleChartType type) {
    return switch (type) {
      CandleChartType.candle => '▮',
      CandleChartType.hollowCandle => '▯',
      CandleChartType.ohlcBars => '├',
      CandleChartType.heikinAshi => '▮▮',
      CandleChartType.renko => '▤',
      CandleChartType.line => '∿',
      CandleChartType.stepLine => '┐',
      CandleChartType.area => '◢',
      CandleChartType.baseline => '≍',
      CandleChartType.columns => '▥',
    };
  }

  @override
  Widget build(BuildContext context) {
    final hasOverlay = Overlay.maybeOf(context) != null;
    final labelText = widget.compactIconOnly
        ? '${_glyphFor(widget.currentType)} ▾'
        : '${_glyphFor(widget.currentType)} ${_labelFor(widget.currentType)} ▾';
    final button = GestureDetector(
      onTap: hasOverlay
          ? _portal.toggle
          : () {
              const all = CandleChartType.values;
              final idx = all.indexOf(widget.currentType);
              widget.onSelectType(all[(idx + 1) % all.length]);
            },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: widget.showBorder
              ? widget.surfaceColor
              : const Color(0x00000000),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: _portal.isShowing
                ? widget.accentColor
                : (widget.showBorder
                      ? widget.borderColor
                      : const Color(0x00000000)),
          ),
        ),
        child: Text(
          labelText,
          style: TextStyle(
            color: widget.foregroundColor,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );

    if (!hasOverlay) return button;

    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (BuildContext ctx) {
          return CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.escape): _portal.hide,
            },
            child: Focus(
              autofocus: true,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: _portal.hide,
                    ),
                  ),
                  CompositedTransformFollower(
                    link: _link,
                    targetAnchor: Alignment.bottomLeft,
                    followerAnchor: Alignment.topLeft,
                    offset: const Offset(0, 4),
                    child: Container(
                      key: const ValueKey<String>('chart_style_dropdown'),
                      width: 175,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: widget.surfaceColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: widget.borderColor),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          for (final t in CandleChartType.values)
                            GestureDetector(
                              key: ValueKey<String>('chart_style_${t.name}'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                _portal.hide();
                                widget.onSelectType(t);
                              },
                              child: Container(
                                color: t == widget.currentType
                                    ? widget.accentColor.withValues(alpha: 0.14)
                                    : const Color(0x00000000),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                child: Row(
                                  children: <Widget>[
                                    SizedBox(
                                      width: 22,
                                      child: Text(
                                        _glyphFor(t),
                                        style: TextStyle(
                                          color: t == widget.currentType
                                              ? widget.accentColor
                                              : widget.foregroundColor,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        _labelFor(t),
                                        style: TextStyle(
                                          color: t == widget.currentType
                                              ? widget.accentColor
                                              : widget.foregroundColor,
                                          fontSize: 11.5,
                                          fontWeight: t == widget.currentType
                                              ? FontWeight.w700
                                              : FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                    if (t == widget.currentType)
                                      Text(
                                        '✓',
                                        style: TextStyle(
                                          color: widget.accentColor,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        child: button,
      ),
    );
  }
}
