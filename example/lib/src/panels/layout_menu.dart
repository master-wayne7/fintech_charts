import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';
import '../widgets/line_icon.dart';
import '../widgets/sheet_panel.dart';

/// Chooses 1, 2 or 4 charts, and whether they scroll together: a popover on
/// desktop, a sheet on phones.
class LayoutMenu extends StatelessWidget {
  const LayoutMenu({super.key});

  static const Map<WorkspaceLayout, (String, String, String)> _options =
      <WorkspaceLayout, (String, String, String)>{
        WorkspaceLayout.single: ('layout_1', '1-Pane', '1 chart'),
        WorkspaceLayout.dual: ('layout_2', '2-Split', '2 charts'),
        WorkspaceLayout.grid4: ('layout_4', '4-Grid', '4 charts'),
      };

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final ui = ws.ui;
    void choose(WorkspaceLayout layout) {
      ws.setLayout(layout);
      ui.closePanel();
    }

    void toggleLink() => ui.update(() => ui.linkTime = !ui.linkTime);

    if (ui.isCompact) {
      return SheetPanel(
        key: const ValueKey<String>('mob_sheet_layout'),
        title: 'Layout',
        onClose: ui.closePanel,
        child: Flexible(
          child: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: ui,
              builder: (BuildContext context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    spacing: 10,
                    children: <Widget>[
                      for (final MapEntry(key: layout, value: (key, _, label))
                          in _options.entries)
                        Expanded(
                          child: _LayoutTile(
                            key: ValueKey<String>(key),
                            icon: layoutIcon(context, layout),
                            label: label,
                            active: ui.layout == layout,
                            onTap: () => choose(layout),
                          ),
                        ),
                    ],
                  ),
                  if (ui.layout != WorkspaceLayout.single) ...<Widget>[
                    const SizedBox(height: 10),
                    SwitchRow(
                      key: const ValueKey<String>('layout_link_time'),
                      label: 'Scroll and zoom charts together',
                      value: ui.linkTime,
                      onTap: toggleLink,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Positioned(
      top: 4,
      left: 50,
      child: CardBox(
        padding: const EdgeInsets.all(8),
        child: ListenableBuilder(
          listenable: ui,
          builder: (BuildContext context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: <Widget>[
              for (final MapEntry(key: layout, value: (key, label, _))
                  in _options.entries)
                ChipButton(
                  key: ValueKey<String>(key),
                  label: label,
                  active: ui.layout == layout,
                  onTap: () => choose(layout),
                ),
              if (ui.layout != WorkspaceLayout.single)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChipButton(
                    key: const ValueKey<String>('layout_link_time'),
                    label: 'Link time: ${ui.linkTime ? 'On' : 'Off'}',
                    active: ui.linkTime,
                    onTap: toggleLink,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icon of [layout]; two charts are stacked on an upright phone.
AppIcon layoutIcon(BuildContext context, WorkspaceLayout layout) {
  final size = MediaQuery.sizeOf(context);
  return layout == WorkspaceLayout.dual && size.height > size.width
      ? AppIcon.layoutStacked
      : layout.icon;
}

class _LayoutTile extends StatelessWidget {
  const _LayoutTile({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final AppIcon icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final color = active ? p.accent : p.fg;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: active ? p.accent.withValues(alpha: 0.12) : p.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? p.accent : p.border),
        ),
        child: Column(
          spacing: 8,
          children: <Widget>[
            LineIcon(icon, color: color, size: 28),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
