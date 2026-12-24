import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../core/select.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/line_icon.dart';

/// Desktop rail on the far right that opens and closes the side panels.
class NavigationRail extends StatelessWidget {
  const NavigationRail({super.key});

  static const List<SidebarTab> _order = <SidebarTab>[
    SidebarTab.watchlist,
    SidebarTab.scanners,
    SidebarTab.optionChain,
    SidebarTab.objectTree,
    SidebarTab.dataWindow,
  ];

  @override
  Widget build(BuildContext context) {
    final ui = Workspace.of(context).ui;
    return SizedBox(
      width: 52,
      child: Select(
        listenable: ui,
        select: () => ui.sidebarOpen ? ui.sidebarTab : null,
        builder: (BuildContext context, SidebarTab? active) =>
            SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                spacing: 12,
                children: <Widget>[
                  for (final tab in _order)
                    _RailButton(
                      key: ValueKey<String>(
                        tab == SidebarTab.dataWindow
                            ? 'rail_data_window'
                            : 'rail_${tab.id}',
                      ),
                      tab: tab,
                      active: active == tab,
                      onTap: () => ui.toggleTab(tab),
                    ),
                ],
              ),
            ),
      ),
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({
    super.key,
    required this.tab,
    required this.active,
    required this.onTap,
  });

  final SidebarTab tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    const clear = Color(0x00000000);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 48,
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        decoration: BoxDecoration(
          color: active ? p.accent.withValues(alpha: 0.16) : clear,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: active ? p.accent : clear),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            LineIcon(tab.icon, color: active ? p.accent : p.fg, size: 17),
            const SizedBox(height: 3),
            Text(
              tab.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: active ? p.accent : p.muted,
                fontSize: 8.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
