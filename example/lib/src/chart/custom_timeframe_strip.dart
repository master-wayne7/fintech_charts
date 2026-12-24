import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../core/select.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';

/// Stepper for a custom interval such as 7m or 2h.
class CustomTimeframeStrip extends StatelessWidget {
  const CustomTimeframeStrip({super.key});

  static const Map<TimeframeUnit, String> _units = <TimeframeUnit, String>{
    TimeframeUnit.second: 's',
    TimeframeUnit.minute: 'm',
    TimeframeUnit.hour: 'h',
  };

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final ui = ws.ui;
    final p = Palette.of(context);
    void step(int by) => ui.update(
      () => ui.customTimeframeValue = (ui.customTimeframeValue + by).clamp(
        1,
        240,
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: p.card,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Select(
          listenable: ui,
          select: () => (ui.customTimeframeValue, ui.customTimeframeUnit),
          builder: (BuildContext context, value) {
            final (count, unit) = value;
            final timeframe = Timeframe(count, unit);
            return Row(
              children: <Widget>[
                Text(
                  'Custom interval:',
                  style: TextStyle(color: p.muted, fontSize: 11),
                ),
                const SizedBox(width: 8),
                ChipButton(label: '−', onTap: () => step(-1)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      color: p.fg,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ChipButton(label: '+', onTap: () => step(1)),
                const SizedBox(width: 8),
                for (final MapEntry(key: u, value: label)
                    in _units.entries) ...<Widget>[
                  ChipButton(
                    label: label,
                    active: unit == u,
                    onTap: () => ui.update(() => ui.customTimeframeUnit = u),
                  ),
                  const SizedBox(width: 4),
                ],
                const SizedBox(width: 6),
                ChipButton(
                  label: 'Apply ${timeframe.label}',
                  active: true,
                  onTap: () {
                    ws.setTimeframe(timeframe);
                    ui.update(() {
                      ui.customTimeframeOpen = false;
                      if (ui.panel == WorkspacePanel.intervalSheet) {
                        ui.panel = null;
                      }
                    });
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
