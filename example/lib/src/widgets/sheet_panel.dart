import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../state/workspace_ui.dart';
import 'line_icon.dart';

/// Titled panel over the chart: a bottom sheet, or a left side panel on a phone
/// held sideways, where a bottom sheet would leave no room.
///
/// [child] sits in a [Column], so it can be a [Flexible].
class SheetPanel extends StatelessWidget {
  const SheetPanel({
    super.key,
    this.title,
    required this.onClose,
    required this.child,
    this.headerTrailing,
    this.fill = false,
    this.share = 0.86,
  });

  final String? title;
  final VoidCallback onClose;
  final Widget child;
  final Widget? headerTrailing;

  /// Whether the sheet is always as tall as allowed, for long lists.
  final bool fill;

  /// Largest share of the height a bottom sheet takes.
  final double share;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final side = WorkspaceUi.isSidewaysSize(MediaQuery.sizeOf(context));
    const radius = Radius.circular(22);
    return Positioned.fill(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final height = side ? box.maxHeight : box.maxHeight * share;
            return Align(
              alignment: side ? Alignment.centerLeft : Alignment.bottomCenter,
              child: SlideFadeIn(
                from: side ? const Offset(-24, 0) : const Offset(0, 24),
                child: Container(
                  width: side ? math.min(380, box.maxWidth * 0.55) : null,
                  constraints: BoxConstraints(
                    minHeight: side || fill ? height : 0,
                    maxHeight: height,
                  ),
                  padding: EdgeInsets.fromLTRB(16, 14, 16, side ? 10 : 18),
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: side
                        ? const BorderRadius.horizontal(right: radius)
                        : const BorderRadius.vertical(top: radius),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (title case final title?) ...<Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                title,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.fg,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            ?headerTrailing,
                            const SizedBox(width: 6),
                            IconTap(
                              AppIcon.close,
                              key: const ValueKey<String>('sheet_close'),
                              label: 'Close',
                              onTap: onClose,
                              color: p.fg,
                              size: 18,
                              padding: const EdgeInsets.all(6),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                      child,
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Slides [child] a short way into place while it fades in.
class SlideFadeIn extends StatelessWidget {
  const SlideFadeIn({super.key, required this.from, required this.child});

  final Offset from;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: 0, end: 1),
    duration: const Duration(milliseconds: 180),
    curve: Curves.easeOutCubic,
    builder: (BuildContext context, double t, Widget? child) =>
        Transform.translate(
          offset: from * (1 - t),
          child: Opacity(opacity: t, child: child),
        ),
    child: child,
  );
}
