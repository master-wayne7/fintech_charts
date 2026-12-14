import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../models/chart_theme.dart';
import '../models/chart_type.dart';

/// Pure-`widgets.dart` configuration sheet for canvas visual settings:
/// chart type, Y-axis auto/log scale, grid lines, LTP line, watermark,
/// right whitespace margin, and pan constraints.
class CanvasSettingsPanel extends StatelessWidget {
  /// Creates a [CanvasSettingsPanel].
  const CanvasSettingsPanel({
    super.key,
    required this.controller,
    this.defaultWatermarkText,
    this.onClose,
    this.backgroundColor = const Color(0xFF111827),
    this.surfaceColor = const Color(0xFF1E293B),
    this.borderColor = const Color(0xFF262E3D),
    this.accentColor = const Color(0xFF38BDF8),
    this.foregroundColor = const Color(0xFFE2E8F0),
    this.mutedColor = const Color(0xFF94A3B8),
  });

  /// Chart controller whose config and scale state are edited live.
  final CandleChartController controller;

  /// Fallback watermark text applied when enabling watermark if none is set.
  final String? defaultWatermarkText;

  /// Optional close callback for dismissing an overlay sheet/panel.
  final VoidCallback? onClose;

  /// Panel container fill color.
  final Color backgroundColor;

  /// Chip/button fill color.
  final Color surfaceColor;

  /// Border color.
  final Color borderColor;

  /// Active selection accent color.
  final Color accentColor;

  /// Primary text color.
  final Color foregroundColor;

  /// Secondary text color.
  final Color mutedColor;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, _) {
        final cfg = controller.config;

        return Container(
          constraints: const BoxConstraints(maxWidth: 320),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'Canvas Settings',
                      style: TextStyle(
                        color: foregroundColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    if (onClose != null)
                      GestureDetector(
                        key: const ValueKey<String>('canvas_settings_close'),
                        onTap: onClose,
                        child: Text(
                          '✕',
                          style: TextStyle(
                            color: mutedColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                _sectionLabel('Chart Style'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: CandleChartType.values
                      .map((CandleChartType t) {
                        final selected = controller.chartType == t;
                        return _SettingsChip(
                          key: ValueKey<String>('chart_type_${t.name}'),
                          label: _chartTypeLabel(t),
                          selected: selected,
                          accentColor: accentColor,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          foregroundColor: foregroundColor,
                          onTap: () => controller.setChartType(t),
                        );
                      })
                      .toList(growable: false),
                ),
                const SizedBox(height: 12),
                _sectionLabel('Scale & Navigation'),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_auto_scale_y'),
                  label: 'Auto-fit Y Axis',
                  value: controller.autoScaleY,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: (bool next) {
                    if (next) {
                      controller.resetAutoScaleY();
                    }
                  },
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: PriceScaleMode.values
                      .map((PriceScaleMode m) {
                        return _SettingsChip(
                          key: ValueKey<String>('scale_mode_${m.name}'),
                          label: m.shortLabel,
                          selected: controller.priceScaleMode == m,
                          accentColor: accentColor,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          foregroundColor: foregroundColor,
                          onTap: () => controller.setPriceScaleMode(m),
                        );
                      })
                      .toList(growable: false),
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_invert_scale'),
                  label: 'Invert Price Scale',
                  value: controller.invertedScale,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: controller.setInvertedScale,
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_log_scale'),
                  label: 'Logarithmic Price Scale',
                  value: controller.isLogScale,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: controller.setLogScale,
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_horizontal_only'),
                  label: 'Lock Vertical Pan (Horizontal Only)',
                  value: cfg.panMode == ChartPanMode.horizontalOnly,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: (bool next) {
                    controller.updateConfig(
                      controller.config.copyWith(
                        panMode: next
                            ? ChartPanMode.horizontalOnly
                            : ChartPanMode.free,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _sectionLabel('Grid, Markers & Watermark'),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_h_grid'),
                  label: 'Horizontal Grid Lines',
                  value: cfg.showGrid && cfg.showHorizontalGrid,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: (bool next) => controller.updateConfig(
                    controller.config.copyWith(
                      showGrid: true,
                      showHorizontalGrid: next,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_v_grid'),
                  label: 'Vertical Grid Lines',
                  value: cfg.showGrid && cfg.showVerticalGrid,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: (bool next) => controller.updateConfig(
                    controller.config.copyWith(
                      showGrid: true,
                      showVerticalGrid: next,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_ltp_line'),
                  label: 'Last Traded Price (LTP) Line',
                  value: cfg.showLtpLine,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: (bool next) => controller.updateConfig(
                    controller.config.copyWith(showLtpLine: next),
                  ),
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_high_low_labels'),
                  label: 'High / Low Price Callouts',
                  value: cfg.showHighLowLabels,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: (bool next) => controller.updateConfig(
                    controller.config.copyWith(showHighLowLabels: next),
                  ),
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_volume_overlay'),
                  label: 'In-Plot Volume Overlay',
                  value: cfg.showVolumeOverlay,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: (bool next) => controller.updateConfig(
                    controller.config.copyWith(showVolumeOverlay: next),
                  ),
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_volume_profile'),
                  label: 'Visible Range Volume Profile (VPVR)',
                  value: cfg.showVolumeProfile,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: (bool next) => controller.updateConfig(
                    controller.config.copyWith(showVolumeProfile: next),
                  ),
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_session_breaks'),
                  label: 'Session / Day Breaks',
                  value: cfg.showSessionBreaks,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: (bool next) => controller.updateConfig(
                    controller.config.copyWith(showSessionBreaks: next),
                  ),
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_bar_countdown'),
                  label: 'Bar-Close Countdown',
                  value: cfg.showBarCountdown,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: (bool next) => controller.updateConfig(
                    controller.config.copyWith(showBarCountdown: next),
                  ),
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_axis_borders'),
                  label: 'Axis Borders',
                  value: cfg.showAxisBorders,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: (bool next) => controller.updateConfig(
                    controller.config.copyWith(showAxisBorders: next),
                  ),
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const ValueKey<String>('toggle_watermark'),
                  label: 'Background Watermark',
                  value: cfg.showWatermark,
                  accentColor: accentColor,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onChanged: (bool next) {
                    final current = controller.config;
                    controller.updateConfig(
                      current.copyWith(
                        showWatermark: next,
                        watermarkText:
                            current.watermarkText ?? defaultWatermarkText,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Right Whitespace',
                        style: TextStyle(color: foregroundColor, fontSize: 12),
                      ),
                    ),
                    _StepBtn(
                      key: const ValueKey<String>('whitespace_dec'),
                      label: '−',
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      foregroundColor: foregroundColor,
                      onTap: () {
                        final current = controller.config;
                        final next = (current.defaultRightWhitespaceBars - 2.0)
                            .clamp(0.0, 24.0)
                            .toDouble();
                        controller.updateConfig(
                          current.copyWith(defaultRightWhitespaceBars: next),
                        );
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '${cfg.defaultRightWhitespaceBars.round()} bars',
                        style: TextStyle(color: mutedColor, fontSize: 11),
                      ),
                    ),
                    _StepBtn(
                      key: const ValueKey<String>('whitespace_inc'),
                      label: '+',
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      foregroundColor: foregroundColor,
                      onTap: () {
                        final current = controller.config;
                        final next = (current.defaultRightWhitespaceBars + 2.0)
                            .clamp(0.0, 24.0)
                            .toDouble();
                        controller.updateConfig(
                          current.copyWith(defaultRightWhitespaceBars: next),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sectionLabel(String title) {
    return Text(
      title,
      style: TextStyle(
        color: mutedColor,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  String _chartTypeLabel(CandleChartType type) {
    return switch (type) {
      CandleChartType.candle => 'Candles',
      CandleChartType.hollowCandle => 'Hollow',
      CandleChartType.ohlcBars => 'Bars',
      CandleChartType.heikinAshi => 'Heikin',
      CandleChartType.renko => 'Renko',
      CandleChartType.line => 'Line',
      CandleChartType.stepLine => 'Step',
      CandleChartType.area => 'Area',
      CandleChartType.baseline => 'Baseline',
      CandleChartType.columns => 'Columns',
    };
  }
}

class _SettingsChip extends StatelessWidget {
  const _SettingsChip({
    super.key,
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accentColor;
  final Color surfaceColor;
  final Color borderColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? accentColor.withValues(alpha: 0.18) : surfaceColor,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: selected ? accentColor : borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? accentColor : foregroundColor,
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    super.key,
    required this.label,
    required this.value,
    required this.accentColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final Color accentColor;
  final Color surfaceColor;
  final Color borderColor;
  final Color foregroundColor;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: foregroundColor, fontSize: 12),
              ),
            ),
            Container(
              width: 34,
              height: 18,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? accentColor : surfaceColor,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: value ? accentColor : borderColor),
              ),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: foregroundColor,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepBtn extends StatelessWidget {
  const _StepBtn({
    super.key,
    required this.label,
    required this.surfaceColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.onTap,
  });

  final String label;
  final Color surfaceColor;
  final Color borderColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 24,
        height: 22,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: foregroundColor,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
