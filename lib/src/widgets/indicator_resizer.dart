import 'package:flutter/widgets.dart';

import '../indicators/indicator_controller.dart';

/// Draggable divider handle between the main chart and a sub-chart indicator
/// pane, updating [IndicatorController.resizeSubChart] smoothly.
class IndicatorResizer extends StatefulWidget {
  /// Creates an [IndicatorResizer].
  const IndicatorResizer({
    super.key,
    required this.indicatorController,
    required this.indicatorId,
    this.dividerColor = const Color(0xFF262E3D),
    this.handleColor = const Color(0xFF64748B),
    this.height = 10.0,
  });

  /// Owning indicator controller.
  final IndicatorController indicatorController;

  /// ID of the sub-chart below this divider.
  final String indicatorId;

  /// Divider line color.
  final Color dividerColor;

  /// Center grip pill color.
  final Color handleColor;

  /// Hit target height.
  final double height;

  @override
  State<IndicatorResizer> createState() => _IndicatorResizerState();
}

class _IndicatorResizerState extends State<IndicatorResizer> {
  bool _dragging = false;
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final active = _dragging || _hovering;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeRow,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: (_) => setState(() => _dragging = true),
        onVerticalDragUpdate: (DragUpdateDetails d) {
          final cfg = widget.indicatorController.subChartConfigs
              .where((c) => c.id == widget.indicatorId)
              .firstOrNull;
          if (cfg == null) return;
          // Dragging divider upward increases height of the sub-chart below it.
          widget.indicatorController.resizeSubChart(
            widget.indicatorId,
            cfg.subChartHeight - d.delta.dy,
          );
        },
        onVerticalDragEnd: (_) => setState(() => _dragging = false),
        onVerticalDragCancel: () => setState(() => _dragging = false),
        child: SizedBox(
          height: widget.height,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Container(
                height: active ? 2.0 : 1.0,
                color: active ? widget.handleColor : widget.dividerColor,
              ),
              if (active)
                Container(
                  width: 44,
                  height: 4.0,
                  decoration: BoxDecoration(
                    color: widget.handleColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
