import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../chart/custom_timeframe_strip.dart';
import '../core/palette.dart';
import '../state/workspace.dart';
import '../widgets/sheet_panel.dart';
import '../widgets/controls.dart';

/// Mobile sheet to pick a timeframe.
class IntervalSheet extends StatelessWidget {
  const IntervalSheet({super.key});

  static const Map<String, List<Timeframe>> _groups = <String, List<Timeframe>>{
    'Second': <Timeframe>[
      Timeframe(5, TimeframeUnit.second),
      Timeframe(15, TimeframeUnit.second),
      Timeframe(30, TimeframeUnit.second),
    ],
    'Minute': <Timeframe>[
      Timeframe.m1,
      Timeframe(2, TimeframeUnit.minute),
      Timeframe(3, TimeframeUnit.minute),
      Timeframe.m5,
      Timeframe(10, TimeframeUnit.minute),
      Timeframe.m15,
    ],
    'Hour': <Timeframe>[Timeframe.h1, Timeframe(4, TimeframeUnit.hour)],
  };

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final p = Palette.of(context);
    return SheetPanel(
      key: const ValueKey<String>('mob_sheet_interval'),
      title: 'Time Interval',
      onClose: ws.ui.closePanel,
      child: Flexible(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final MapEntry(key: heading, value: timeframes)
                  in _groups.entries) ...<Widget>[
                Text(heading, style: TextStyle(color: p.muted, fontSize: 11.5)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final tf in timeframes)
                      ChipButton(
                        label: tf.label,
                        large: true,
                        active: ws.session.chart.timeframe == tf,
                        onTap: () {
                          ws.setTimeframe(tf);
                          ws.ui.closePanel();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              const CustomTimeframeStrip(),
            ],
          ),
        ),
      ),
    );
  }
}
