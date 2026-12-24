import 'package:flutter/widgets.dart';

import '../data/market_catalog.dart';
import '../state/workspace.dart';
import '../widgets/sheet_panel.dart';
import '../widgets/controls.dart';

/// Mobile sheet to pick a date range.
class RangeSheet extends StatelessWidget {
  const RangeSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    return SheetPanel(
      key: const ValueKey<String>('mob_sheet_range'),
      title: 'Date Range',
      onClose: ws.ui.closePanel,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final r in chartRanges)
            ChipButton(
              label: r,
              large: true,
              active: ws.session.range == r,
              onTap: () {
                ws.applyRange(r);
                ws.ui.closePanel();
              },
            ),
        ],
      ),
    );
  }
}
