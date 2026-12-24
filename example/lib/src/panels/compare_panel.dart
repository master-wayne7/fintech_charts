import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../data/market_catalog.dart';
import '../state/workspace.dart';
import '../widgets/controls.dart';
import 'panel_layer.dart';

/// Dialog to overlay other symbols on the chart as % return.
class ComparePanel extends StatelessWidget {
  const ComparePanel({super.key});

  static const List<Color> _colors = <Color>[
    Color(0xFFA855F7),
    Color(0xFFF59E0B),
    Color(0xFF06B6D4),
    Color(0xFFEC4899),
  ];

  @override
  Widget build(BuildContext context) {
    final s = Workspace.of(context).session;
    final p = Palette.of(context);
    final size = MediaQuery.sizeOf(context);
    return CardBox(
      key: const ValueKey<String>('compare_symbol_modal'),
      width: math.min(360.0, math.max(260.0, size.width - 24.0)),
      constraints: BoxConstraints(maxHeight: math.max(260, size.height - 96)),
      padding: const EdgeInsets.all(14),
      child: ListenableBuilder(
        listenable: s.compare,
        builder: (BuildContext context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PanelTitle(
              'Compare Symbols (% Return)',
              trailing: s.compare.series.isEmpty
                  ? null
                  : GlyphButton(
                      'Clear',
                      color: p.bear,
                      size: 11.5,
                      weight: FontWeight.w600,
                      onTap: s.compare.clear,
                    ),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    for (final (i, item) in symbolCatalog.indexed)
                      if (item.symbol != s.activeSymbol)
                        _CompareRow(
                          key: ValueKey<String>('cmp_row_${item.symbol}'),
                          symbol: item.symbol,
                          color: _colors[i % _colors.length],
                          added: s.isCompared(item),
                          onTap: () =>
                              s.toggleCompare(i, _colors[i % _colors.length]),
                        ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({
    super.key,
    required this.symbol,
    required this.color,
    required this.added,
    required this.onTap,
  });

  final String symbol;
  final Color color;
  final bool added;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: added ? color.withValues(alpha: 0.14) : p.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: added ? color : p.border),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                symbol,
                style: TextStyle(
                  color: p.fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              added ? '✓ Added' : '+ Overlay',
              style: TextStyle(
                color: added ? color : p.muted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
