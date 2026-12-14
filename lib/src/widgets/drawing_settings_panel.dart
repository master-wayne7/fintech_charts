import 'package:flutter/widgets.dart';

import '../drawing/chart_draw_controller.dart';
import '../drawing/drawing_types.dart';

/// Pure-`widgets.dart` inspector bar/card for editing the selected drawing's
/// color, stroke thickness, line style, fill visibility, z-order, lock/hide,
/// duplicate, and delete actions.
class DrawingSettingsPanel extends StatelessWidget {
  /// Creates a [DrawingSettingsPanel].
  const DrawingSettingsPanel({
    super.key,
    required this.drawController,
    this.backgroundColor = const Color(0xFF111827),
    this.borderColor = const Color(0xFF262E3D),
    this.foregroundColor = const Color(0xFFE2E8F0),
    this.activeColor = const Color(0xFF38BDF8),
    this.colorPalette = defaultPalette,
  });

  /// Default color swatches.
  static const List<Color> defaultPalette = <Color>[
    Color(0xFF38BDF8),
    Color(0xFF16A34A),
    Color(0xFFEF4444),
    Color(0xFFF59E0B),
    Color(0xFFA855F7),
    Color(0xFFF8FAFC),
  ];

  /// Target drawing controller.
  final ChartDrawController drawController;

  /// Surface background color.
  final Color backgroundColor;

  /// Border color.
  final Color borderColor;

  /// Text/icon color.
  final Color foregroundColor;

  /// Accent color for selected buttons.
  final Color activeColor;

  /// Selectable stroke colors.
  final List<Color> colorPalette;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: drawController,
      builder: (BuildContext context, _) {
        final selected = drawController.selectedDrawing;
        if (selected == null) {
          return const SizedBox.shrink();
        }

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: backgroundColor,
            border: Border.all(color: borderColor),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                selected.type.label,
                style: TextStyle(
                  color: foregroundColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              for (final c in colorPalette)
                GestureDetector(
                  key: ValueKey<String>('swatch_${c.toARGB32()}'),
                  onTap: () {
                    drawController.updateDrawing(
                      selected.copyWith(
                        style: selected.style.copyWith(
                          color: c,
                          fillColor: c.withValues(alpha: 0.16),
                        ),
                      ),
                    );
                  },
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected.style.color == c
                            ? foregroundColor
                            : const Color(0x00000000),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              for (final w in const <double>[1.0, 2.0, 3.5])
                _ChipButton(
                  key: ValueKey<String>('stroke_$w'),
                  label:
                      '${w.toStringAsFixed(w == w.roundToDouble() ? 0 : 1)}px',
                  active: (selected.style.strokeWidth - w).abs() < 0.25,
                  activeColor: activeColor,
                  foregroundColor: foregroundColor,
                  borderColor: borderColor,
                  onTap: () => drawController.updateDrawing(
                    selected.copyWith(
                      style: selected.style.copyWith(strokeWidth: w),
                    ),
                  ),
                ),
              for (final ls in ChartDrawLineStyle.values)
                _ChipButton(
                  key: ValueKey<String>('style_${ls.name}'),
                  label: ls.name,
                  active: selected.style.lineStyle == ls,
                  activeColor: activeColor,
                  foregroundColor: foregroundColor,
                  borderColor: borderColor,
                  onTap: () => drawController.updateDrawing(
                    selected.copyWith(
                      style: selected.style.copyWith(lineStyle: ls),
                    ),
                  ),
                ),
              if (selected.type == DrawingType.trendline)
                _ChipButton(
                  key: const ValueKey<String>('toggle_stats'),
                  label: 'Stats',
                  active: selected.properties['showStats'] as bool? ?? false,
                  activeColor: activeColor,
                  foregroundColor: foregroundColor,
                  borderColor: borderColor,
                  onTap: () {
                    final next =
                        !(selected.properties['showStats'] as bool? ?? false);
                    drawController.updateDrawing(
                      selected.copyWith(
                        properties: <String, dynamic>{
                          ...selected.properties,
                          'showStats': next,
                        },
                      ),
                    );
                  },
                ),
              _ChipButton(
                key: const ValueKey<String>('drawing_front'),
                label: 'Front',
                active: false,
                activeColor: activeColor,
                foregroundColor: foregroundColor,
                borderColor: borderColor,
                onTap: () => drawController.bringToFront(selected.id),
              ),
              _ChipButton(
                key: const ValueKey<String>('drawing_back'),
                label: 'Back',
                active: false,
                activeColor: activeColor,
                foregroundColor: foregroundColor,
                borderColor: borderColor,
                onTap: () => drawController.sendToBack(selected.id),
              ),
              _ChipButton(
                key: const ValueKey<String>('drawing_lock'),
                label: selected.locked ? 'Unlock' : 'Lock',
                active: selected.locked,
                activeColor: activeColor,
                foregroundColor: foregroundColor,
                borderColor: borderColor,
                onTap: () => drawController.toggleLock(selected.id),
              ),
              _ChipButton(
                key: const ValueKey<String>('drawing_duplicate'),
                label: 'Duplicate',
                active: false,
                activeColor: activeColor,
                foregroundColor: foregroundColor,
                borderColor: borderColor,
                onTap: () => drawController.duplicateDrawing(selected.id),
              ),
              _ChipButton(
                key: const ValueKey<String>('drawing_delete'),
                label: 'Delete',
                active: false,
                activeColor: activeColor,
                foregroundColor: const Color(0xFFEF4444),
                borderColor: borderColor,
                onTap: () {
                  if (!selected.locked && !drawController.lockAll) {
                    drawController.removeDrawing(selected.id);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ChipButton extends StatelessWidget {
  const _ChipButton({
    super.key,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.foregroundColor,
    required this.borderColor,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color activeColor;
  final Color foregroundColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: active ? activeColor : borderColor),
          color: active
              ? activeColor.withValues(alpha: 0.16)
              : const Color(0x00000000),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? activeColor : foregroundColor,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}
