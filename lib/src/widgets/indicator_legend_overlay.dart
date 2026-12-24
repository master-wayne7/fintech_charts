import 'package:flutter/widgets.dart';

import '../indicators/indicator_controller.dart';
import '../indicators/indicator_models.dart';
import '../models/chart_theme.dart';
import 'live_readout.dart';

/// Pure-`widgets.dart` interactive legend stack displayed on the main chart,
/// revealing `[Hide/Show]`, `[Front/Back]` visual order, and `[Remove]` buttons
/// when hovering an indicator legend pill (compact on-chart legend).
///
/// With two or more overlays, a small button folds the stack into a count so
/// it does not cover the candles. In a short pane it starts out folded.
class IndicatorLegendOverlay extends StatefulWidget {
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
  State<IndicatorLegendOverlay> createState() => _IndicatorLegendOverlayState();
}

class _IndicatorLegendOverlayState extends State<IndicatorLegendOverlay> {
  /// The user's choice, or null to go by the height of the pane.
  bool? _collapsed;

  static const double _rowHeight = 20;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) =>
          _buildLegend(box.maxHeight),
    );
  }

  Widget _buildLegend(double paneHeight) {
    final indicatorController = widget.indicatorController;
    final theme = widget.theme;
    return LiveReadoutBuilder(
      listenable: indicatorController,
      structure: () => <Object?>[
        for (final config in indicatorController.overlayConfigs) ...<Object?>[
          config,
          indicatorController.outputFor(config.id)?.title,
        ],
        for (final custom in _customOverlays()) ...<Object?>[
          custom.instanceId,
          custom.title,
          custom.series.isEmpty ? null : custom.series.first.color,
        ],
      ],
      builder: (BuildContext context) {
        final configs = indicatorController.overlayConfigs;
        final customOverlays = _customOverlays();

        if (configs.isEmpty && customOverlays.isEmpty) {
          return const SizedBox.shrink();
        }

        final count = configs.length + customOverlays.length;
        final collapsed = _collapsed ?? count * _rowHeight > paneHeight * 0.4;
        final toggle = count < 2
            ? null
            : _CollapseButton(
                count: count,
                collapsed: collapsed,
                theme: theme,
                onTap: () => setState(() => _collapsed = !collapsed),
              );
        if (collapsed && toggle != null) return toggle;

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
            ?toggle,
          ],
        );
      },
    );
  }

  List<IndicatorOutput> _customOverlays() {
    final indicatorController = widget.indicatorController;
    final configs = indicatorController.overlayConfigs;
    return indicatorController.overlayOutputs
        .where((o) => !configs.any((c) => c.id == o.instanceId))
        .toList(growable: false);
  }

  /// Value on the latest bar of the first series that has one there. Earlier
  /// bars don't count: a Supertrend's other side would show an old price.
  static String? _latestReadout(IndicatorOutput? output) {
    if (output == null) return null;
    for (final s in output.series) {
      final v = s.values.isEmpty ? null : s.values.last;
      if (v != null && v.isFinite) return v.toStringAsFixed(2);
    }
    return null;
  }
}

/// Folds the legend into a count, and back.
class _CollapseButton extends StatelessWidget {
  const _CollapseButton({
    required this.count,
    required this.collapsed,
    required this.theme,
    required this.onTap,
  });

  final int count;
  final bool collapsed;
  final FintechChartTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = theme.axisTextStyle.color ?? const Color(0xFF94A3B8);
    return Semantics(
      button: true,
      label: collapsed ? 'Show $count indicators' : 'Hide indicator names',
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          key: const ValueKey<String>('legend_collapse'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.axisBorderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (collapsed) ...<Widget>[
                  Text(
                    '$count',
                    style: theme.axisTextStyle.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: theme.surfaceTextColor,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                CustomPaint(
                  size: const Size(9, 5),
                  painter: _ChevronPainter(color, down: collapsed),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter(this.color, {required this.down});

  final Color color;
  final bool down;

  @override
  void paint(Canvas canvas, Size size) {
    final tip = down ? size.height : 0.0;
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - tip)
        ..lineTo(size.width / 2, tip)
        ..lineTo(size.width, size.height - tip),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter old) =>
      old.color != color || old.down != down;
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
        // Wraps onto extra lines in narrow split panes instead of overflowing.
        child: Wrap(
          spacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Row(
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
                Flexible(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: widget.theme.axisTextStyle.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: widget.visible
                          ? textColor
                          : textColor.withValues(alpha: 0.45),
                    ),
                  ),
                ),
              ],
            ),
            if (widget.liveValue != null)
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
            if (_hovered)
              Wrap(
                spacing: 4,
                children: <Widget>[
                  if (widget.onToggleHide != null)
                    _PillIconBtn(
                      key: ValueKey<String>('legend_hide_${widget.id}'),
                      label: widget.visible ? 'Hide' : 'Show',
                      color: textColor,
                      onTap: widget.onToggleHide!,
                    ),
                  if (widget.onBringForward != null)
                    _PillIconBtn(
                      key: ValueKey<String>('legend_front_${widget.id}'),
                      label: '↑',
                      color: textColor,
                      onTap: widget.onBringForward!,
                    ),
                  _PillIconBtn(
                    key: ValueKey<String>('legend_remove_${widget.id}'),
                    label: '✕',
                    color: widget.theme.bearishColor,
                    onTap: widget.onRemove,
                  ),
                ],
              ),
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
