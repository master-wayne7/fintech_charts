import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../core/select.dart';
import '../mobile/mobile_workspace.dart';
import '../state/chart_pane.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import 'desktop_workspace.dart';

/// Owns the [Workspace] and picks the desktop or mobile layout.
class WorkspacePage extends StatefulWidget {
  const WorkspacePage({super.key});

  @override
  State<WorkspacePage> createState() => _WorkspacePageState();
}

class _WorkspacePageState extends State<WorkspacePage> {
  final Workspace _workspace = Workspace();

  @override
  void dispose() {
    _workspace.dispose();
    super.dispose();
  }

  void _onEscape() {
    final s = _workspace.session;
    if (_workspace.ui.panel != null) {
      _workspace.ui.closePanel();
    } else if (s.drawingBuilder.isBuilding) {
      s.drawingBuilder.cancel();
    } else {
      s.drawings.selectDrawing(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ui = _workspace.ui;
    final size = MediaQuery.sizeOf(context);
    ui
      ..isCompact = WorkspaceUi.isCompactSize(size.width, size.height)
      ..isSideways = WorkspaceUi.isSidewaysSize(size)
      ..viewportWidth = size.width;
    final page = CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): _onEscape,
        const SingleActivator(LogicalKeyboardKey.slash): () =>
            ui.togglePanel(WorkspacePanel.indicators),
        const SingleActivator(LogicalKeyboardKey.keyW, shift: true): () =>
            ui.toggleTab(SidebarTab.watchlist),
        const SingleActivator(LogicalKeyboardKey.keyC, shift: true): () =>
            ui.toggleTab(SidebarTab.scanners),
        const SingleActivator(LogicalKeyboardKey.keyR, alt: true): () =>
            _workspace.session.chart.resetView(),
      },
      child: Select(
        listenable: ui,
        select: () => ui.isDark,
        builder: (BuildContext context, bool isDark) {
          final palette = isDark ? Palette.dark : Palette.light;
          return PaletteScope(
            palette: palette,
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              // Keeps the phone's status bar icons readable.
              value: isDark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark,
              child: ColoredBox(
                color: palette.page,
                child: SafeArea(
                  child: ui.isCompact
                      ? const MobileWorkspace()
                      : const DesktopWorkspace(),
                ),
              ),
            ),
          );
        },
      ),
    );
    return Select(
      listenable: _workspace.session,
      select: () => _workspace.session.active,
      builder: (BuildContext context, ChartPane active) => WorkspaceScope(
        workspace: _workspace,
        activePane: active,
        child: page,
      ),
    );
  }
}
