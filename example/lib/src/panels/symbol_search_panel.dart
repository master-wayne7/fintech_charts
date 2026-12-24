import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../data/market_catalog.dart';
import '../data/market_models.dart';

/// Searchable list of symbols.
class SymbolSearchPanel extends StatefulWidget {
  const SymbolSearchPanel({
    super.key,
    required this.onSelectSymbol,
    required this.onClose,
  });

  final ValueChanged<SymbolQuote> onSelectSymbol;
  final VoidCallback onClose;

  @override
  State<SymbolSearchPanel> createState() => _SymbolSearchPanelState();
}

class _SymbolSearchPanelState extends State<SymbolSearchPanel> {
  late final TextEditingController _ctrl = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final q = _ctrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? symbolCatalog
        : symbolCatalog
              .where((s) => s.symbol.toLowerCase().contains(q))
              .toList(growable: false);

    final size = MediaQuery.sizeOf(context);
    return Container(
      key: const ValueKey<String>('symbol_search_modal'),
      width: math.min(420.0, math.max(260.0, size.width - 24.0)),
      constraints: BoxConstraints(
        maxHeight: math.min(380.0, math.max(240.0, size.height - 96.0)),
      ),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: p.border),
                    ),
                    child: CallbackShortcuts(
                      bindings: <ShortcutActivator, VoidCallback>{
                        const SingleActivator(LogicalKeyboardKey.escape):
                            widget.onClose,
                      },
                      child: EditableText(
                        controller: _ctrl,
                        focusNode: _focus,
                        autofocus: true,
                        style: TextStyle(color: p.fg, fontSize: 12.5),
                        cursorColor: p.accent,
                        backgroundCursorColor: p.surface,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: widget.onClose,
                  child: Text(
                    'Close',
                    style: TextStyle(color: p.muted, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              children: <Widget>[
                for (final item in filtered)
                  GestureDetector(
                    key: ValueKey<String>('sym_pick_${item.symbol}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.onSelectSymbol(item),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: p.border)),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              item.symbol,
                              style: TextStyle(
                                color: p.fg,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            item.exchange,
                            style: TextStyle(color: p.muted, fontSize: 10.5),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            item.ltp.toStringAsFixed(2),
                            style: TextStyle(
                              color: item.chgPct >= 0 ? p.bull : p.bear,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
