import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/format.dart';
import '../core/palette.dart';
import '../core/select.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/line_icon.dart';

/// Strip under the mobile header. Shows the drawing step while drawing, the
/// inspected candle while the crosshair is active, and the tabs otherwise.
class MobileContextStrip extends StatelessWidget {
  const MobileContextStrip({super.key, this.showTabs = true});

  final bool showTabs;

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    return Select(
      listenable: Listenable.merge(<Listenable>[
        s.drawingBuilder,
        s.crosshair,
        ws.ui,
      ]),
      select: () => (
        s.drawingBuilder.isBuilding,
        s.crosshair.isActive && s.crosshair.state.snappedCandle != null,
        ws.ui.mobileFullScreen || !showTabs,
      ),
      builder: (BuildContext context, value) => switch (value) {
        (true, _, _) => const _DrawingBanner(),
        (_, true, _) => const _CandleDetails(),
        (_, _, true) => const SizedBox.shrink(),
        _ => const _Tabs(),
      },
    );
  }
}

class _DrawingBanner extends StatelessWidget {
  const _DrawingBanner();

  @override
  Widget build(BuildContext context) {
    final builder = Workspace.of(context).session.drawingBuilder;
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: builder,
      builder: (BuildContext context, _) => Container(
        key: const ValueKey<String>('mob_drawing_banner'),
        margin: const EdgeInsets.fromLTRB(10, 2, 10, 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${builder.draftAnchors.length + 1} of '
                '${builder.activeStrategy?.requiredPointCount ?? 2}',
                style: TextStyle(
                  color: p.muted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                builder.stepPrompt ?? 'Move cursor & tap point',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconTap(
              AppIcon.close,
              label: 'Cancel drawing',
              color: p.muted,
              size: 14,
              onTap: builder.cancel,
            ),
          ],
        ),
      ),
    );
  }
}

class _CandleDetails extends StatelessWidget {
  const _CandleDetails();

  @override
  Widget build(BuildContext context) {
    final s = Workspace.of(context).session;
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[s.crosshair, s.chart]),
      builder: (BuildContext context, _) {
        final Candle? c = s.crosshair.state.snappedCandle;
        if (c == null) return const SizedBox.shrink();
        final change = c.close - c.open;
        final pct = c.open > 1e-6 ? change / c.open * 100.0 : 0.0;
        return Container(
          key: const ValueKey<String>('mob_crosshair_ohlc_pill'),
          margin: const EdgeInsets.fromLTRB(10, 2, 10, 4),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      for (final (label, value) in <(String, String)>[
                        ('O', c.open.toStringAsFixed(2)),
                        ('H', c.high.toStringAsFixed(2)),
                        ('L', c.low.toStringAsFixed(2)),
                        ('C', c.close.toStringAsFixed(2)),
                        ('V', formatCompactVolume(c.volume)),
                      ]) ...<InlineSpan>[
                        TextSpan(
                          text: '$label: ',
                          style: TextStyle(color: p.muted),
                        ),
                        TextSpan(
                          text: '$value   ',
                          style: TextStyle(
                            color: p.fg,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '%chg: ${formatChange(change, pct)}',
                style: TextStyle(
                  color: change >= 0 ? p.bull : p.bear,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs();

  @override
  Widget build(BuildContext context) {
    final ui = Workspace.of(context).ui;
    final p = Palette.of(context);
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: p.card,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Select(
          listenable: ui,
          select: () => ui.mobileTab,
          builder: (BuildContext context, SidebarTab? active) => Row(
            children: <Widget>[
              for (final tab in <SidebarTab?>[null, ...SidebarTab.values])
                _Tab(
                  key: ValueKey<String>('mob_tab_${tab?.id ?? 'chart'}'),
                  label: tab?.label ?? 'Chart',
                  active: active == tab,
                  onTap: () => ui.showMobileTab(tab),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? p.fg : const Color(0x00000000),
              width: 2.2,
            ),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            color: active ? p.fg : p.muted,
            fontSize: 13.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
