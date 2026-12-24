import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';
import '../widgets/line_icon.dart';
import '../widgets/sheet_panel.dart';

/// Phone menu with everything that has no button of its own.
class MoreMenu extends StatelessWidget {
  const MoreMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final ui = ws.ui;
    final p = Palette.of(context);

    Widget row(
      String key,
      AppIcon icon,
      String label,
      VoidCallback onTap, {
      bool closes = true,
    }) => GestureDetector(
      key: ValueKey<String>(key),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (closes) ui.closePanel();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: <Widget>[
            LineIcon(icon, color: p.fg, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.fg,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            LineIcon(AppIcon.chevronRight, color: p.muted, size: 15),
          ],
        ),
      ),
    );

    return SheetPanel(
      key: const ValueKey<String>('mob_sheet_more'),
      title: 'More',
      onClose: ui.closePanel,
      child: Flexible(
        child: SingleChildScrollView(
          child: ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[ui, s.replay]),
            builder: (BuildContext context, _) {
              final rows = <Widget>[
                // Sideways there is no room for the tabs.
                if (ui.isSideways)
                  for (final tab in SidebarTab.values)
                    row(
                      'more_tab_${tab.id}',
                      tab.icon,
                      tab.label,
                      () => ui.showMobileTab(tab),
                    ),
                SwitchRow(
                  key: const ValueKey<String>('more_tap_trade'),
                  icon: AppIcon.tapTrade,
                  label: 'Tap & Trade',
                  value: ui.tapAndTrade,
                  onTap: () =>
                      ui.update(() => ui.tapAndTrade = !ui.tapAndTrade),
                ),
                SwitchRow(
                  key: const ValueKey<String>('btn_theme'),
                  icon: ui.isDark ? AppIcon.moon : AppIcon.sun,
                  label: 'Dark theme',
                  value: ui.isDark,
                  onTap: () => ui.update(() => ui.isDark = !ui.isDark),
                ),
                row(
                  'more_compare',
                  AppIcon.compare,
                  'Compare symbols',
                  () => ui.openPanel(WorkspacePanel.compare),
                  closes: false,
                ),
                row(
                  'more_script',
                  AppIcon.code,
                  'Script editor',
                  () => ui.openPanel(WorkspacePanel.scriptEditor),
                  closes: false,
                ),
                row(
                  'btn_quick_alert',
                  AppIcon.alarm,
                  'Create alert at this price',
                  s.createQuickAlert,
                ),
                row(
                  'more_replay',
                  AppIcon.replay,
                  s.replay.isActive ? 'Exit bar replay' : 'Bar replay',
                  s.toggleReplay,
                ),
                row(
                  'more_profile',
                  AppIcon.profile,
                  'Volume profile',
                  s.toggleVolumeProfile,
                ),
                row(
                  'tray_snapshot',
                  AppIcon.camera,
                  'Save chart as image',
                  () => ws.exportSnapshot(p.chartTheme),
                ),
              ];
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  children: <Widget>[
                    for (final (i, child) in rows.indexed) ...<Widget>[
                      if (i > 0) Container(height: 1, color: p.border),
                      child,
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
