import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import 'line_icon.dart';

/// Small bordered text button with an active state.
class ChipButton extends StatelessWidget {
  const ChipButton({
    super.key,
    required this.label,
    required this.onTap,
    this.active = false,
    this.activeColor,
    this.color,
    this.large = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool active;

  /// Color while active; defaults to the accent color.
  final Color? activeColor;

  /// Fixed text and border color while inactive.
  final Color? color;

  /// Touch-sized pill that shows a tick while active.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final on = activeColor ?? p.accent;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: large
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 9)
            : const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? on.withValues(alpha: 0.18) : p.surface,
          borderRadius: BorderRadius.circular(large ? 20 : 5),
          border: Border.all(color: active ? on : color ?? p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  color: active ? on : color ?? p.fg,
                  fontSize: large ? 13 : 11,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            if (large && active) ...<Widget>[
              const SizedBox(width: 6),
              LineIcon(AppIcon.check, color: on, size: 13),
            ],
          ],
        ),
      ),
    );
  }
}

/// Borderless text button used in toolbars.
class GlyphButton extends StatelessWidget {
  const GlyphButton(
    this.glyph, {
    super.key,
    required this.onTap,
    required this.color,
    this.size = 13,
    this.padding = const EdgeInsets.symmetric(horizontal: 6),
    this.weight,
    this.italic = false,
  });

  final String glyph;
  final VoidCallback? onTap;
  final Color color;
  final double size;
  final EdgeInsets padding;
  final FontWeight? weight;
  final bool italic;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: padding,
        child: Text(
          glyph,
          style: TextStyle(
            color: color,
            fontSize: size,
            fontWeight: weight,
            fontStyle: italic ? FontStyle.italic : null,
          ),
        ),
      ),
    );
  }
}

/// Icon in a rounded or circular box.
class BoxedIconButton extends StatelessWidget {
  const BoxedIconButton(
    this.icon, {
    super.key,
    required this.onTap,
    required this.label,
    this.extent = 28,
    this.radius = 14,
    this.size = 15,
    this.background,
  });

  final AppIcon icon;
  final VoidCallback onTap;

  /// What the button does, for screen readers.
  final String label;
  final double extent;
  final double radius;
  final double size;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: extent,
          height: extent,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background ?? p.surface,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: p.border),
          ),
          child: LineIcon(icon, color: p.fg, size: size),
        ),
      ),
    );
  }
}

/// Solid Buy or Sell button.
class TradeButton extends StatelessWidget {
  const TradeButton({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
    this.large = false,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: large ? 44 : null,
        alignment: large ? Alignment.center : null,
        padding: large
            ? null
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(large ? 22 : 14),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: const Color(0xFFFFFFFF),
            fontSize: large ? 14.5 : 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Labelled on/off switch.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.activeColor,
    this.icon,
  });

  final String label;
  final bool value;
  final VoidCallback onTap;
  final Color? activeColor;
  final AppIcon? icon;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final on = activeColor ?? p.accent;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: <Widget>[
            if (icon != null) ...<Widget>[
              LineIcon(icon!, color: p.fg, size: 20),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: p.fg,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Container(
              width: 40,
              height: 22,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? on : p.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: value ? on : p.border),
              ),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: value
                      ? const Color(0xFF0F172A)
                      : p.fg.withValues(alpha: 0.6),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rounded, bordered container behind every card and popover.
class CardBox extends StatelessWidget {
  const CardBox({
    super.key,
    required this.child,
    this.padding,
    this.width,
    this.constraints,
    this.borderColor,
    this.clip = false,
  });

  final Widget child;
  final EdgeInsets? padding;
  final double? width;
  final BoxConstraints? constraints;
  final Color? borderColor;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      width: width,
      constraints: constraints,
      padding: padding,
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor ?? p.border),
      ),
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      child: child,
    );
  }
}
