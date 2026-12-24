import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../core/select.dart';
import '../mobile/drawing_sheet.dart';
import '../mobile/interval_sheet.dart';
import '../mobile/range_sheet.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';
import '../widgets/line_icon.dart';
import 'compare_panel.dart';
import 'indicators_panel.dart';
import 'lab_menu.dart';
import 'layout_menu.dart';
import 'more_menu.dart';
import 'symbol_search_panel.dart';

/// Shows the open [WorkspacePanel] above a backdrop that closes it.
class PanelLayer extends StatelessWidget {
  const PanelLayer({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final ui = ws.ui;
    return Select(
      listenable: ui,
      select: () => ui.panel,
      builder: (BuildContext context, WorkspacePanel? panel) {
        if (panel == null) return const SizedBox.shrink();
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            GestureDetector(
              key: const ValueKey<String>('modal_backdrop'),
              behavior: HitTestBehavior.opaque,
              onTap: ui.closePanel,
              child: const ColoredBox(color: Color(0x7A000000)),
            ),
            switch (panel) {
              WorkspacePanel.layoutMenu => const LayoutMenu(),
              WorkspacePanel.labMenu => const LabMenu(),
              WorkspacePanel.moreMenu => const MoreMenu(),
              WorkspacePanel.rangeSheet => const RangeSheet(),
              WorkspacePanel.intervalSheet => const IntervalSheet(),
              WorkspacePanel.drawingSheet => const DrawingSheet(),
              WorkspacePanel.compare => const Center(child: ComparePanel()),
              WorkspacePanel.symbolSearch => Center(
                child: SymbolSearchPanel(
                  onSelectSymbol: (item) =>
                      ws.openSymbol(item.symbol, item.ltp),
                  onClose: ui.closePanel,
                ),
              ),
              WorkspacePanel.indicators => const IndicatorsPanel(),
              WorkspacePanel.canvasSettings => _Dialog(
                child: Builder(builder: _buildCanvasSettings),
              ),
              WorkspacePanel.scriptEditor => const _Dialog(
                child: _ScriptPanel(),
              ),
              WorkspacePanel.snapshot => const _Dialog(child: _SnapshotPanel()),
            },
          ],
        );
      },
    );
  }

  Widget _buildCanvasSettings(BuildContext context) {
    final ws = Workspace.of(context);
    final p = Palette.of(context);
    return CanvasSettingsPanel(
      controller: ws.session.chart,
      defaultWatermarkText: ws.session.activeSymbol,
      backgroundColor: p.card,
      surfaceColor: p.surface,
      borderColor: p.border,
      foregroundColor: p.fg,
      mutedColor: p.muted,
      accentColor: p.accent,
      onClose: ws.ui.closePanel,
    );
  }
}

/// Centers [child] and keeps it inside the window.
class _Dialog extends StatelessWidget {
  const _Dialog({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.max(260.0, size.width - 24.0),
          maxHeight: math.max(260.0, size.height - 96.0),
        ),
        child: child,
      ),
    );
  }
}

/// Title and close button of a dialog.
class PanelTitle extends StatelessWidget {
  const PanelTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: p.fg,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        ?trailing,
        IconTap(
          AppIcon.close,
          label: 'Close',
          color: p.muted,
          size: 14,
          onTap: Workspace.of(context).ui.closePanel,
        ),
      ],
    );
  }
}

class _ScriptPanel extends StatelessWidget {
  const _ScriptPanel();

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final script = ws.session.script;
    final p = Palette.of(context);
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ScriptEditorPanel(
            // Its text belongs to one chart.
            key: ObjectKey(script),
            scriptController: script,
            backgroundColor: p.card,
            surfaceColor: p.surface,
            borderColor: p.border,
            foregroundColor: p.fg,
            mutedColor: p.muted,
            accentColor: p.accent,
            onClose: ws.ui.closePanel,
          ),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: script,
            builder: (BuildContext context, _) {
              final report = script.backtestReport;
              if (report == null) return const SizedBox.shrink();
              return BacktestReportCard(
                report: report,
                backgroundColor: p.card,
                borderColor: p.border,
                foregroundColor: p.fg,
                mutedColor: p.muted,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SnapshotPanel extends StatelessWidget {
  const _SnapshotPanel();

  @override
  Widget build(BuildContext context) {
    final bytes = Workspace.of(context).session.snapshot!;
    return CardBox(
      constraints: const BoxConstraints(maxWidth: 560),
      padding: const EdgeInsets.all(12),
      borderColor: Palette.of(context).accent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PanelTitle(
            'Offscreen PNG Export (${(bytes.length / 1024).toStringAsFixed(1)} KB)',
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
          ),
        ],
      ),
    );
  }
}
