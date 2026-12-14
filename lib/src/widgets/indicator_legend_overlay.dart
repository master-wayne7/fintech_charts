import 'package:flutter/widgets.dart';

import '../indicators/indicator_controller.dart';
import '../indicators/indicator_models.dart';
import '../models/chart_theme.dart';

/// Pure-`widgets.dart` interactive legend stack displayed on the main chart,
/// revealing `[Hide/Show]`, `[Front/Back]` visual order, and `[Remove]` buttons
/// when hovering an indicator legend pill (compact on-chart legend).
class IndicatorLegendOverlay extends StatelessWidget {
  /// Creates an [IndicatorLegendOverlay].
  const IndicatorLegendOverlay({
    super.key,
    required this.indicatorController,
    required this.theme,
  });

  /// Target indicator controller.
  final IndicatorController indicatorController;

  /// Visual theme tokens.
  final FintechChartTheme theme;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: indicatorController,
      builder: (BuildContext context, _) {
        final configs = indicatorController.overlayConfigs;
        final customOverlays = indicatorController.overlayOutputs
            .where((o) => !configs.any((c) => c.id == o.instanceId))
            .toList(growable: false);

        if (configs.isEmpty && customOverlays.isEmpty) {
          return const SizedBox.shrink();
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (var i = 0; i < configs.length; i++)
              () {
                final output = indicatorController.outputFor(configs[i].id);
                return _HoverIndicatorPill(
                  key: ValueKey<String>('legend_pill_${configs[i].id}'),
                  id: configs[i].id,
                  title: output?.title ?? configs[i].type.shortName,
                  liveValue: _latestReadout(output),
                  visible: configs[i].visible,
                  accentColor: configs[i].colors.isNotEmpty
                      ? configs[i].colors.first
                      : theme.ltpLineColor,
                  theme: theme,
                  onToggleHide: () =>
                      indicatorController.toggleVisibility(configs[i].id),
                  onBringForward: i < configs.length - 1
                      ? () => indicatorController.moveOverlayOrder(
                          configs[i].id,
                          1,
                        )
                      : null,
                  onRemove: () =>
                      indicatorController.removeIndicator(configs[i].id),
                );
              }(),
            for (final custom in customOverlays)
              _HoverIndicatorPill(
                key: ValueKey<String>('legend_pill_${custom.instanceId}'),
                id: custom.instanceId,
                title: custom.title,
                liveValue: _latestReadout(custom),
                visible: true,
                accentColor: custom.series.isNotEmpty
                    ? custom.series.first.color
                    : theme.ltpLineColor,
                theme: theme,
                onRemove: () =>
                    indicatorController.removeCustomOutput(custom.instanceId),
              ),
          ],
        );
      },
    );
  }

  static String? _latestReadout(IndicatorOutput? output) {
    if (output == null || output.series.isEmpty) return null;
    for (final s in output.series) {
      for (var i = s.values.length - 1; i >= 0; i--) {
        final v = s.values[i];
        if (v != null && v.isFinite) {
          return v.toStringAsFixed(2);
        }
      }
    }
    return null;
  }
}

class _HoverIndicatorPill extends StatefulWidget {
  const _HoverIndicatorPill({
    super.key,
    required this.id,
    required this.title,
    this.liveValue,
    required this.visible,
    required this.accentColor,
    required this.theme,
    this.onToggleHide,
    this.onBringForward,
    required this.onRemove,
  });

  final String id;
  final String title;
  final String? liveValue;
  final bool visible;
  final Color accentColor;
  final FintechChartTheme theme;
  final VoidCallback? onToggleHide;
  final VoidCallback? onBringForward;
  final VoidCallback onRemove;

  @override
  State<_HoverIndicatorPill> createState() => _HoverIndicatorPillState();
}

class _HoverIndicatorPillState extends State<_HoverIndicatorPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final textColor = _hovered
        ? widget.theme.surfaceTextColor
        : (widget.theme.axisTextStyle.color ?? const Color(0xFF94A3B8));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        margin: const EdgeInsets.only(bottom: 3),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: _hovered
              ? widget.theme.surfaceBackgroundColor
              : widget.theme.backgroundColor.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: _hovered
                ? widget.theme.axisBorderColor
                : const Color(0x00000000),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: widget.visible
                    ? widget.accentColor
                    : widget.accentColor.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              widget.title,
              style: widget.theme.axisTextStyle.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: widget.visible
                    ? textColor
                    : textColor.withValues(alpha: 0.45),
              ),
            ),
            if (widget.liveValue != null) ...<Widget>[
              const SizedBox(width: 5),
              Text(
                widget.liveValue!,
                style: widget.theme.axisTextStyle.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: widget.visible
                      ? widget.accentColor
                      : widget.accentColor.withValues(alpha: 0.45),
                ),
              ),
            ],
            if (_hovered) ...<Widget>[
              const SizedBox(width: 6),
              if (widget.onToggleHide != null) ...<Widget>[
                _PillIconBtn(
                  key: ValueKey<String>('legend_hide_${widget.id}'),
                  label: widget.visible ? 'Hide' : 'Show',
                  color: textColor,
                  onTap: widget.onToggleHide!,
                ),
                const SizedBox(width: 4),
              ],
              if (widget.onBringForward != null) ...<Widget>[
                _PillIconBtn(
                  key: ValueKey<String>('legend_front_${widget.id}'),
                  label: '↑',
                  color: textColor,
                  onTap: widget.onBringForward!,
                ),
                const SizedBox(width: 4),
              ],
              _PillIconBtn(
                key: ValueKey<String>('legend_remove_${widget.id}'),
                label: '✕',
                color: widget.theme.bearishColor,
                onTap: widget.onRemove,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PillIconBtn extends StatelessWidget {
  const _PillIconBtn({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
