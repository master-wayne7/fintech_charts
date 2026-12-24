import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../data/market_models.dart';
import '../state/option_chain_state.dart';
import '../widgets/line_icon.dart';

/// One strike: call on the left, put on the right, hover actions on both.
class OptionChainRow extends StatefulWidget {
  const OptionChainRow({
    super.key,
    required this.row,
    required this.niftySpot,
    required this.maxOi,
    this.focusMode = ChainFocus.both,
    this.showOiBars = true,
    this.showOiChg = true,
    required this.callBookmarked,
    required this.putBookmarked,
    required this.onOpenCall,
    required this.onOpenPut,
    required this.onToggleCallBookmark,
    required this.onTogglePutBookmark,
  });

  final OptionStrike row;
  final double niftySpot;
  final double maxOi;
  final ChainFocus focusMode;
  final bool showOiBars;
  final bool showOiChg;
  final bool callBookmarked;
  final bool putBookmarked;
  final VoidCallback onOpenCall;
  final VoidCallback onOpenPut;
  final VoidCallback onToggleCallBookmark;
  final VoidCallback onTogglePutBookmark;

  @override
  State<OptionChainRow> createState() => _OptionChainRowState();
}

class _OptionChainRowState extends State<OptionChainRow> {
  bool _hoverCall = false;
  bool _hoverPut = false;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final callDepth = (widget.row.callOiVal / widget.maxOi).clamp(0.05, 1.0);
    final putDepth = (widget.row.putOiVal / widget.maxOi).clamp(0.05, 1.0);
    final callDelta = OptionChainState.callDeltaFor(
      widget.niftySpot,
      widget.row.strike,
    );
    final putDelta = callDelta - 1.0;

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: <Widget>[
          // Call Side (with OI depth bar & hover [Graph] + [Bookmark])
          if (widget.focusMode != ChainFocus.put)
            Expanded(
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _hoverCall = true),
                onExit: (_) => setState(() => _hoverCall = false),
                child: GestureDetector(
                  onTap: widget.onOpenCall,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: <Widget>[
                      if (widget.showOiBars && !_hoverCall)
                        FractionallySizedBox(
                          widthFactor: callDepth,
                          child: Container(
                            height: 26,
                            decoration: BoxDecoration(
                              color: p.bull.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      Row(
                        children: <Widget>[
                          SizedBox(
                            width: 54,
                            child: _hoverCall
                                ? _HoverIcons(
                                    prefix: 'call_${widget.row.strike}',
                                    bookmarked: widget.callBookmarked,
                                    onOpenGraph: widget.onOpenCall,
                                    onToggleBookmark:
                                        widget.onToggleCallBookmark,
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        widget.focusMode == ChainFocus.call
                                            ? '${widget.row.callOiK} Δ${callDelta.toStringAsFixed(2)}'
                                            : widget.row.callOiK,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: p.fg,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                      if (widget.showOiChg)
                                        Text(
                                          '+${widget.row.callChgPct.toInt()}%',
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.bull,
                                            fontSize: 9.5,
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                          Expanded(
                            child: Text(
                              widget.row.callLtp.toStringAsFixed(2),
                              textAlign: TextAlign.right,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.fg,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Center Strike Badge with OI Support / Max Pain / OI Resistance pills
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '${widget.row.strike}',
                  style: TextStyle(
                    color: p.fg,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (widget.row.strike == 25700 ||
                    widget.row.strike == 25900 ||
                    widget.row.strike == 26000)
                  Container(
                    margin: const EdgeInsets.only(top: 1),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: widget.row.strike == 25700
                          ? p.bull.withValues(alpha: 0.16)
                          : (widget.row.strike == 26000
                                ? p.bear.withValues(alpha: 0.16)
                                : p.fg.withValues(alpha: 0.12)),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      widget.row.strike == 25700
                          ? 'OI support'
                          : (widget.row.strike == 25900
                                ? 'Max Pain'
                                : 'OI resistance'),
                      style: TextStyle(
                        color: widget.row.strike == 25700
                            ? p.bull
                            : (widget.row.strike == 26000 ? p.bear : p.fg),
                        fontSize: 8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Put Side (with OI depth bar & hover [Graph] + [Bookmark])
          if (widget.focusMode != ChainFocus.call)
            Expanded(
              child: MouseRegion(
                key: ValueKey<String>('opt_put_${widget.row.strike}'),
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _hoverPut = true),
                onExit: (_) => setState(() => _hoverPut = false),
                child: GestureDetector(
                  onTap: widget.onOpenPut,
                  child: Stack(
                    alignment: Alignment.centerRight,
                    children: <Widget>[
                      if (widget.showOiBars && !_hoverPut)
                        FractionallySizedBox(
                          widthFactor: putDepth,
                          child: Container(
                            height: 26,
                            decoration: BoxDecoration(
                              color: p.bear.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              widget.row.putLtp.toStringAsFixed(2),
                              textAlign: TextAlign.left,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.fg,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 54,
                            child: _hoverPut
                                ? _HoverIcons(
                                    prefix: 'put_${widget.row.strike}',
                                    bookmarked: widget.putBookmarked,
                                    onOpenGraph: widget.onOpenPut,
                                    onToggleBookmark:
                                        widget.onTogglePutBookmark,
                                  )
                                : Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: <Widget>[
                                      Text(
                                        widget.focusMode == ChainFocus.put
                                            ? '${widget.row.putOiK} Δ${putDelta.toStringAsFixed(2)}'
                                            : widget.row.putOiK,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: p.fg,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                      if (widget.showOiChg)
                                        Text(
                                          '${widget.row.putChgPct.toInt()}%',
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.bear,
                                            fontSize: 9.5,
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HoverIcons extends StatelessWidget {
  const _HoverIcons({
    required this.prefix,
    required this.bookmarked,
    required this.onOpenGraph,
    required this.onToggleBookmark,
  });

  final String prefix;
  final bool bookmarked;
  final VoidCallback onOpenGraph;
  final VoidCallback onToggleBookmark;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        GestureDetector(
          key: ValueKey<String>('${prefix}_graph'),
          onTap: onOpenGraph,
          child: Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: LineIcon(AppIcon.candles, color: p.fg, size: 14),
          ),
        ),
        const SizedBox(width: 4),
        GestureDetector(
          key: ValueKey<String>('${prefix}_bookmark'),
          onTap: onToggleBookmark,
          child: Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bookmarked ? p.accent : p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: LineIcon(
              bookmarked ? AppIcon.starFilled : AppIcon.star,
              color: p.fg,
              size: 13,
            ),
          ),
        ),
      ],
    );
  }
}
