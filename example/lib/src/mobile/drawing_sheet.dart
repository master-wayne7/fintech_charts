import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../state/workspace.dart';
import '../widgets/sheet_panel.dart';
import '../widgets/controls.dart';
import '../widgets/line_icon.dart';

/// Mobile sheet with drawing options and the full tool list.
class DrawingSheet extends StatelessWidget {
  const DrawingSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final p = Palette.of(context);
    final drawingTools = DrawingType.values
        .where((DrawingType t) => !t.isCursorTool)
        .toList(growable: false);

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        s.drawings,
        s.drawingBuilder,
        ws.ui,
      ]),
      builder: (BuildContext context, _) {
        return SheetPanel(
          key: const ValueKey<String>('mob_sheet_drawing'),
          title: 'Drawings',
          fill: true,
          headerTrailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              IconTap(
                AppIcon.undo,
                label: 'Undo',
                size: 18,
                color: s.drawings.canUndo
                    ? p.fg
                    : p.muted.withValues(alpha: 0.4),
                onTap: s.drawings.canUndo ? s.drawings.undo : null,
              ),
              IconTap(
                AppIcon.redo,
                label: 'Redo',
                size: 18,
                color: s.drawings.canRedo
                    ? p.fg
                    : p.muted.withValues(alpha: 0.4),
                onTap: s.drawings.canRedo ? s.drawings.redo : null,
              ),
              const SizedBox(width: 4),
              GestureDetector(
                key: const ValueKey<String>('mob_clear_drawings'),
                onTap: () {
                  s.drawings.clearDrawings();
                  s.showStatus('Removed unlocked drawings');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: p.bear.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.bear.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    'Clear (${s.drawings.length})',
                    style: TextStyle(
                      color: p.bear,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          onClose: () => ws.ui.closePanel(),
          child: Flexible(
            // One list, so the switches scroll away on short screens.
            child: ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                SwitchRow(
                  key: const ValueKey<String>('mob_toggle_drawing_toolbar'),
                  label: 'Enable drawing toolbar',
                  value: ws.ui.mobileDrawingToolbar,
                  onTap: () => ws.ui.update(
                    () => ws.ui.mobileDrawingToolbar =
                        !ws.ui.mobileDrawingToolbar,
                  ),
                ),
                SwitchRow(
                  key: const ValueKey<String>('mob_toggle_magnet'),
                  label: 'Enable magnet',
                  value: s.drawingBuilder.magnetMode != ChartMagnetMode.off,
                  onTap: () => s.drawingBuilder.setMagnetMode(
                    s.drawingBuilder.magnetMode == ChartMagnetMode.off
                        ? ChartMagnetMode.strong
                        : ChartMagnetMode.off,
                  ),
                ),
                SwitchRow(
                  key: const ValueKey<String>('mob_toggle_hide_all'),
                  label: 'Hide all drawings',
                  value: s.drawings.hideAll,
                  onTap: () => s.drawings.setAllHidden(!s.drawings.hideAll),
                ),
                SwitchRow(
                  key: const ValueKey<String>('mob_toggle_lock_all'),
                  label: 'Lock all drawings',
                  value: s.drawings.lockAll,
                  onTap: () => s.drawings.setAllLocked(!s.drawings.lockAll),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tools',
                  style: TextStyle(
                    color: p.fg,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                for (final tool in drawingTools)
                  Builder(
                    builder: (BuildContext context) {
                      final active = s.drawingBuilder.activeTool == tool;
                      return GestureDetector(
                        key: ValueKey<String>('mob_tool_${tool.name}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          s.drawingBuilder.selectTool(tool);
                          ws.ui.closePanel();
                          s.showStatus(
                            '${tool.label}: drag cursor or tap plot to draw',
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? p.accent.withValues(alpha: 0.12)
                                : const Color(0x00000000),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      tool.label,
                                      style: TextStyle(
                                        color: active ? p.accent : p.fg,
                                        fontSize: 13,
                                        fontWeight: active
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      tool.group.label,
                                      style: TextStyle(
                                        color: p.muted,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (active)
                                LineIcon(AppIcon.check, color: p.accent),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
