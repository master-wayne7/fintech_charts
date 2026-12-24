import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../core/select.dart';
import '../state/workspace.dart';

/// Bar replay controls, shown over the plot while replay is active.
class ReplayOverlay extends StatelessWidget {
  const ReplayOverlay({super.key, required this.left, this.top = 8});

  final double left;
  final double top;

  @override
  Widget build(BuildContext context) {
    final s = Workspace.of(context).session;
    final p = Palette.of(context);
    return Select(
      listenable: s.replay,
      select: () => s.replay.isActive,
      builder: (BuildContext context, bool active) {
        if (!active) return const SizedBox.shrink();
        return Positioned(
          top: top,
          left: left,
          right: s.chart.config.yAxisWidth + 8,
          child: Align(
            alignment: Alignment.topCenter,
            child: BarReplayControls(
              replayController: s.replay,
              backgroundColor: p.card,
              surfaceColor: p.surface,
              borderColor: p.border,
              foregroundColor: p.fg,
              mutedColor: p.muted,
              accentColor: p.accent,
            ),
          ),
        );
      },
    );
  }
}

/// Style panel for the selected drawing.
class DrawingSettingsOverlay extends StatelessWidget {
  const DrawingSettingsOverlay({
    super.key,
    required this.left,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double right;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final drawings = Workspace.of(context).session.drawings;
    final p = Palette.of(context);
    return Select(
      listenable: drawings,
      select: () => drawings.selectedDrawing != null,
      builder: (BuildContext context, bool visible) {
        if (!visible) return const SizedBox.shrink();
        return Positioned(
          left: left,
          right: right,
          bottom: bottom,
          child: Align(
            alignment: Alignment.bottomLeft,
            child: DrawingSettingsPanel(
              drawController: drawings,
              backgroundColor: p.card,
              borderColor: p.border,
              foregroundColor: p.fg,
              activeColor: p.accent,
            ),
          ),
        );
      },
    );
  }
}

/// Drawing toolbar in the app's colors.
class DrawingRail extends StatelessWidget {
  const DrawingRail({super.key, this.borderRadius = 10});

  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final s = Workspace.of(context).session;
    final p = Palette.of(context);
    return ChartDrawingToolbar(
      expand: true,
      borderRadius: borderRadius,
      drawController: s.drawings,
      builderController: s.drawingBuilder,
      indicatorController: s.indicators,
      tradeOverlayController: s.trades,
      backgroundColor: p.card,
      flyoutColor: p.surface,
      borderColor: p.border,
      foregroundColor: p.fg,
      activeColor: p.accent,
    );
  }
}
