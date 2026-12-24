import 'dart:ui' show Size;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/foundation.dart';

import '../widgets/line_icon.dart';

enum WorkspaceLayout {
  single(AppIcon.layoutSingle, 1),
  dual(AppIcon.layoutSideBySide, 2),
  grid4(AppIcon.layoutGrid, 4);

  const WorkspaceLayout(this.icon, this.chartCount);
  final AppIcon icon;
  final int chartCount;
}

/// Side panels: a rail on desktop, tabs on mobile.
enum SidebarTab {
  optionChain(AppIcon.optionChain, 'Option Chain', 'option_chain'),
  watchlist(AppIcon.star, 'Watchlist', 'watchlist'),
  scanners(AppIcon.radar, 'Scanners', 'scanners'),
  objectTree(AppIcon.layers, 'Layers', 'layers'),
  dataWindow(AppIcon.info, 'Data', 'data');

  const SidebarTab(this.icon, this.label, this.id);
  final AppIcon icon;
  final String label;
  final String id;
}

/// Popovers, dialogs and bottom sheets. At most one is open at a time.
enum WorkspacePanel {
  layoutMenu,
  labMenu,
  moreMenu,
  indicators,
  canvasSettings,
  scriptEditor,
  symbolSearch,
  compare,
  snapshot,
  rangeSheet,
  intervalSheet,
  drawingSheet,
}

/// What is visible in the workspace, as opposed to the market data shown.
class WorkspaceUi extends ChangeNotifier {
  /// Size below which the mobile layout is used. The height check catches
  /// phones in landscape, which are wide but far too short for desktop.
  static bool isCompactSize(double width, double height) =>
      width < 760 || height < 480;

  /// Whether a compact window is a phone held sideways, too short to stack
  /// buttons under the chart.
  static bool isSidewaysSize(Size size) =>
      size.height < 480 && size.width > size.height;

  // Set by the page while it builds; no notification needed.
  bool isCompact = false;
  bool isSideways = false;
  double viewportWidth = 0;

  bool isDark = true;
  WorkspaceLayout _layout = WorkspaceLayout.single;
  bool linkTime = false;
  bool tapAndTrade = false;

  bool? _sidebarOpen;

  /// Until the user chooses, the side panel is open only where it leaves the
  /// chart most of the width.
  bool get sidebarOpen => _sidebarOpen ?? viewportWidth >= 1000;
  set sidebarOpen(bool value) => _sidebarOpen = value;
  SidebarTab sidebarTab = SidebarTab.optionChain;

  /// Side panel shown instead of the chart on mobile, or null for the chart.
  SidebarTab? mobileTab;
  bool mobileFullScreen = false;
  bool mobileDrawingToolbar = false;

  WorkspacePanel? panel;
  bool customTimeframeOpen = false;
  int customTimeframeValue = 7;
  TimeframeUnit customTimeframeUnit = TimeframeUnit.minute;

  /// Indicators marked with a star in the indicator list.
  final Set<IndicatorType> favoriteIndicators = <IndicatorType>{};

  WorkspaceLayout get layout => _layout;

  /// Applies [change] and notifies once.
  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void setLayout(WorkspaceLayout value) => update(() => _layout = value);

  void openPanel(WorkspacePanel value) => update(() => panel = value);

  void closePanel() => update(() => panel = null);

  void togglePanel(WorkspacePanel value) =>
      update(() => panel = panel == value ? null : value);

  void collapseSidebar() => update(() => sidebarOpen = false);

  /// Shows [tab], or hides it if it is already showing.
  void toggleTab(SidebarTab tab) => update(() {
    if (isCompact) {
      mobileTab = mobileTab == tab ? null : tab;
    } else {
      sidebarOpen = !(sidebarOpen && sidebarTab == tab);
    }
    sidebarTab = tab;
  });

  void showMobileTab(SidebarTab? tab) => update(() {
    mobileTab = tab;
    if (tab != null) sidebarTab = tab;
  });
}
