import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/format.dart';
import '../core/palette.dart';
import '../core/select.dart';
import '../data/market_catalog.dart';
import '../data/market_models.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';
import '../widgets/line_icon.dart';

/// Desktop top bar: layout, index price, simulator, clock and theme.
class DesktopHeader extends StatelessWidget {
  const DesktopHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final ui = ws.ui;
    final p = Palette.of(context);
    return Container(
      height: 44,
      color: p.page,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: p.border),
            ),
            child: LineIcon(AppIcon.candles, color: p.bull, size: 17),
          ),
          const SizedBox(width: 8),
          const _LayoutButton(),
          const SizedBox(width: 10),
          Flexible(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => ui.openPanel(WorkspacePanel.symbolSearch),
              child: const SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: _IndexQuote(),
              ),
            ),
          ),
          const Spacer(),
          const _SimulatorPill(),
          const Spacer(),
          const _Clock(),
          const SizedBox(width: 8),
          BoxedIconButton(
            p.isDark ? AppIcon.moon : AppIcon.sun,
            label: 'Switch theme',
            key: const ValueKey<String>('btn_theme'),
            onTap: () => ui.update(() => ui.isDark = !ui.isDark),
          ),
        ],
      ),
    );
  }
}

class _LayoutButton extends StatelessWidget {
  const _LayoutButton();

  @override
  Widget build(BuildContext context) {
    final ui = Workspace.of(context).ui;
    final p = Palette.of(context);
    return Select(
      listenable: ui,
      select: () => (ui.layout, ui.panel == WorkspacePanel.layoutMenu),
      builder: (BuildContext context, value) {
        final (layout, open) = value;
        return GestureDetector(
          key: const ValueKey<String>('layout_menu_btn'),
          behavior: HitTestBehavior.opaque,
          onTap: () => ui.togglePanel(WorkspacePanel.layoutMenu),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: open ? p.accent : p.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: <Widget>[
                LineIcon(layout.icon, color: p.fg, size: 15),
                LineIcon(AppIcon.chevronDown, color: p.muted, size: 11),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _IndexQuote extends StatelessWidget {
  const _IndexQuote();

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ValueListenableBuilder<double>(
      valueListenable: Workspace.of(context).session.spot,
      builder: (BuildContext context, double spot, _) {
        final diff = spot - niftyPreviousClose;
        return Text.rich(
          TextSpan(
            children: <InlineSpan>[
              const TextSpan(
                text: 'NIFTY50  ',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              TextSpan(text: '${spot.toStringAsFixed(2)}  '),
              TextSpan(
                text: formatChange(diff, diff / niftyPreviousClose * 100),
                style: TextStyle(
                  color: diff >= 0 ? p.bull : p.bear,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
          style: TextStyle(
            color: p.fg,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        );
      },
    );
  }
}

class _SimulatorPill extends StatelessWidget {
  const _SimulatorPill();

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final p = Palette.of(context);
    return Select(
      listenable: Listenable.merge(<Listenable>[s, ws.ui]),
      select: () => (s.streamRate, ws.ui.panel == WorkspacePanel.labMenu),
      builder: (BuildContext context, value) {
        final (rate, open) = value;
        final live = rate != StreamRate.paused;
        return GestureDetector(
          key: const ValueKey<String>('lab_menu_btn'),
          behavior: HitTestBehavior.opaque,
          onTap: () => ws.ui.togglePanel(WorkspacePanel.labMenu),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: live ? p.bull : (open ? p.accent : p.border),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 5,
              children: <Widget>[
                if (live) LineIcon(AppIcon.bolt, color: p.bull, size: 13),
                ValueListenableBuilder<int>(
                  valueListenable: s.tickCount,
                  builder: (BuildContext context, int ticks, _) => Text(
                    live
                        ? 'Streaming ${rate.label} • Ticks: $ticks'
                        : 'fintech_charts Studio • Ticks: $ticks',
                    style: TextStyle(
                      color: live ? p.bull : p.fg,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                LineIcon(AppIcon.chevronRight, color: p.muted, size: 11),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Clock extends StatefulWidget {
  const _Clock();

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  late final Timer _timer = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _timer; // Starts the timer.
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final now = DateTime.now().toUtc().add(
      const Duration(hours: 5, minutes: 30),
    );
    String two(int value) => value.toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: <Widget>[
          LineIcon(AppIcon.clock, color: p.muted, size: 12),
          Text(
            '${two(now.hour)}:${two(now.minute)}:${two(now.second)} IST',
            style: TextStyle(
              color: p.muted,
              fontSize: 11,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
