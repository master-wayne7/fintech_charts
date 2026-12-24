import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../data/market_models.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';
import '../widgets/sheet_panel.dart';

/// Tick simulator and other demo features: a popover, or a sheet on phones.
class LabMenu extends StatelessWidget {
  const LabMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final ui = ws.ui;
    final p = Palette.of(context);
    final options = ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[ui, s]),
      builder: (BuildContext context, _) => Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          for (final rate in StreamRate.values)
            ChipButton(
              large: ui.isCompact,
              key: ValueKey<String>('stream_${rate.name}'),
              label: rate.label,
              active: s.streamRate == rate,
              activeColor: p.bull,
              onTap: () => s.setStreamRate(rate),
            ),
          ChipButton(
            large: ui.isCompact,
            key: const ValueKey<String>('btn_inject_fault'),
            label: 'Inject Faults',
            color: p.amber,
            onTap: () {
              ui.closePanel();
              s.injectFaultyData();
            },
          ),
          ChipButton(
            large: ui.isCompact,
            key: const ValueKey<String>('btn_tap_trade'),
            label: ui.tapAndTrade ? 'Tap&Trade ON' : 'Tap&Trade',
            active: ui.tapAndTrade,
            onTap: () => ui.update(() => ui.tapAndTrade = !ui.tapAndTrade),
          ),
          ChipButton(
            large: ui.isCompact,
            key: const ValueKey<String>('btn_script_ide'),
            label: 'DSL Script',
            onTap: () => ui.openPanel(WorkspacePanel.scriptEditor),
          ),
          ChipButton(
            large: ui.isCompact,
            key: const ValueKey<String>('btn_lab_replay'),
            label: s.replay.isActive ? 'Exit Replay' : 'Bar Replay',
            active: s.replay.isActive,
            onTap: () {
              s.toggleReplay();
              ui.closePanel();
            },
          ),
          ChipButton(
            large: ui.isCompact,
            key: const ValueKey<String>('btn_lab_compare'),
            label: 'Compare (${s.compare.series.length})',
            active: s.compare.series.isNotEmpty,
            activeColor: p.violet,
            onTap: () => ui.openPanel(WorkspacePanel.compare),
          ),
          ChipButton(
            large: ui.isCompact,
            key: const ValueKey<String>('btn_lab_vpvr'),
            label: 'VPVR',
            active: s.chart.config.showVolumeProfile,
            activeColor: p.amber,
            onTap: () {
              s.toggleVolumeProfile();
              ui.closePanel();
            },
          ),
        ],
      ),
    );
    if (ui.isCompact) {
      return SheetPanel(
        key: const ValueKey<String>('lab_popover'),
        title: 'Live data simulator',
        onClose: ui.closePanel,
        child: Flexible(child: SingleChildScrollView(child: options)),
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
        child: CardBox(
          key: const ValueKey<String>('lab_popover'),
          padding: const EdgeInsets.all(10),
          child: options,
        ),
      ),
    );
  }
}
