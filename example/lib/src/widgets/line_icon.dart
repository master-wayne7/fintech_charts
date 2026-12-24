import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Icons of the app, drawn as thin lines on a 24 x 24 grid. Drawn rather than
/// typed, because emoji and symbol characters look different on every device.
enum AppIcon {
  search,
  more,
  close,
  back,
  chevronDown,
  chevronRight,
  collapse,
  check,
  plus,
  minus,
  addCircle,
  removeCircle,
  star,
  starFilled,
  indicator,
  pencil,
  settings,
  fullScreen,
  exitFullScreen,
  layoutSingle,
  layoutSideBySide,
  layoutStacked,
  layoutGrid,
  bolt,
  alarm,
  camera,
  code,
  eye,
  eyeOff,
  trash,
  sun,
  moon,
  undo,
  redo,
  replay,
  compare,
  layers,
  optionChain,
  radar,
  info,
  clock,
  invert,
  profile,
  candles,
  tapTrade,
}

/// Draws an [AppIcon].
class LineIcon extends StatelessWidget {
  const LineIcon(this.icon, {super.key, required this.color, this.size = 18});

  final AppIcon icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _LineIconPainter(icon, color),
  );
}

class _LineIconPainter extends CustomPainter {
  const _LineIconPainter(this.icon, this.color);

  final AppIcon icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;

    // Each list is one line through x, y pairs.
    void lines(List<List<double>> strokes, {bool close = false}) {
      final path = Path();
      for (final s in strokes) {
        path.moveTo(s[0], s[1]);
        for (var i = 2; i < s.length; i += 2) {
          path.lineTo(s[i], s[i + 1]);
        }
        if (close) path.close();
      }
      canvas.drawPath(path, line);
    }

    void circle(double x, double y, double r, [Paint? paint]) =>
        canvas.drawCircle(Offset(x, y), r, paint ?? line);

    void box(double l, double t, double r, double b, [double radius = 2.5]) =>
        canvas.drawRRect(
          RRect.fromLTRBR(l, t, r, b, Radius.circular(radius)),
          line,
        );

    void arc(double x, double y, double r, double fromDeg, double sweepDeg) =>
        canvas.drawArc(
          Rect.fromCircle(center: Offset(x, y), radius: r),
          fromDeg * math.pi / 180,
          sweepDeg * math.pi / 180,
          false,
          line,
        );

    switch (icon) {
      case AppIcon.search:
        circle(10.5, 10.5, 6.5);
        lines(<List<double>>[
          <double>[15.4, 15.4, 20.5, 20.5],
        ]);
      case AppIcon.more:
        circle(12, 5, 1.6, fill);
        circle(12, 12, 1.6, fill);
        circle(12, 19, 1.6, fill);
      case AppIcon.close:
        lines(<List<double>>[
          <double>[5.5, 5.5, 18.5, 18.5],
          <double>[18.5, 5.5, 5.5, 18.5],
        ]);
      case AppIcon.back:
        lines(<List<double>>[
          <double>[15, 4.5, 7.5, 12, 15, 19.5],
        ]);
      case AppIcon.chevronDown:
        lines(<List<double>>[
          <double>[6, 9, 12, 15, 18, 9],
        ]);
      case AppIcon.chevronRight:
        lines(<List<double>>[
          <double>[9, 6, 15, 12, 9, 18],
        ]);
      case AppIcon.collapse:
        lines(<List<double>>[
          <double>[6, 6, 12, 12, 6, 18],
          <double>[13, 6, 19, 12, 13, 18],
        ]);
      case AppIcon.check:
        lines(<List<double>>[
          <double>[5, 12.5, 10, 17.5, 19.5, 7],
        ]);
      case AppIcon.plus:
        lines(<List<double>>[
          <double>[12, 5, 12, 19],
          <double>[5, 12, 19, 12],
        ]);
      case AppIcon.minus:
        lines(<List<double>>[
          <double>[5, 12, 19, 12],
        ]);
      case AppIcon.addCircle:
        circle(12, 12, 9);
        lines(<List<double>>[
          <double>[12, 8, 12, 16],
          <double>[8, 12, 16, 12],
        ]);
      case AppIcon.removeCircle:
        circle(12, 12, 9);
        lines(<List<double>>[
          <double>[8, 12, 16, 12],
        ]);
      case AppIcon.star:
        canvas.drawPath(_star(), line);
      case AppIcon.starFilled:
        canvas
          ..drawPath(_star(), fill)
          ..drawPath(_star(), line);
      case AppIcon.indicator:
        canvas.drawPath(
          Path()
            ..moveTo(14, 4.5)
            ..cubicTo(11, 3, 9.8, 5, 9.3, 8)
            ..lineTo(7.8, 16.5)
            ..cubicTo(7.3, 19.8, 5.8, 20.6, 3.8, 19.5),
          line,
        );
        lines(<List<double>>[
          <double>[5.8, 9.5, 12.8, 9.5],
          <double>[13.5, 13, 20, 20],
          <double>[20, 13, 13.5, 20],
        ]);
      case AppIcon.pencil:
        lines(<List<double>>[
          <double>[4, 20, 5, 15.5, 16, 4.5, 19.5, 8, 8.5, 19],
        ], close: true);
        lines(<List<double>>[
          <double>[13.5, 7, 17, 10.5],
        ]);
      case AppIcon.settings:
        final gear = Path();
        for (var i = 0; i < 32; i++) {
          final angle = (i + 0.5) * math.pi / 16;
          // Two points out, two points in, eight times around.
          final r = i % 4 < 2 ? 9.3 : 7.0;
          final x = 12 + r * math.cos(angle);
          final y = 12 + r * math.sin(angle);
          i == 0 ? gear.moveTo(x, y) : gear.lineTo(x, y);
        }
        canvas.drawPath(gear..close(), line);
        circle(12, 12, 2.8);
      case AppIcon.fullScreen:
        lines(<List<double>>[
          <double>[4, 9, 4, 4, 9, 4],
          <double>[15, 4, 20, 4, 20, 9],
          <double>[20, 15, 20, 20, 15, 20],
          <double>[9, 20, 4, 20, 4, 15],
        ]);
      case AppIcon.exitFullScreen:
        lines(<List<double>>[
          <double>[9, 4, 9, 9, 4, 9],
          <double>[15, 4, 15, 9, 20, 9],
          <double>[20, 15, 15, 15, 15, 20],
          <double>[4, 15, 9, 15, 9, 20],
        ]);
      case AppIcon.layoutSingle:
        box(4, 4, 20, 20);
      case AppIcon.layoutSideBySide:
        box(4, 4, 20, 20);
        lines(<List<double>>[
          <double>[12, 4, 12, 20],
        ]);
      case AppIcon.layoutStacked:
        box(4, 4, 20, 20);
        lines(<List<double>>[
          <double>[4, 12, 20, 12],
        ]);
      case AppIcon.layoutGrid:
        box(4, 4, 20, 20);
        lines(<List<double>>[
          <double>[12, 4, 12, 20],
          <double>[4, 12, 20, 12],
        ]);
      case AppIcon.bolt:
        lines(<List<double>>[
          <double>[13, 3, 5, 13.5, 11, 13.5, 10, 21, 19, 10, 13, 10],
        ], close: true);
      case AppIcon.alarm:
        circle(12, 13, 7.2);
        lines(<List<double>>[
          <double>[12, 9, 12, 13, 14.6, 14.6],
          <double>[3.5, 6.6, 6.6, 4],
          <double>[20.5, 6.6, 17.4, 4],
        ]);
      case AppIcon.camera:
        lines(<List<double>>[
          <double>[
            ...<double>[8, 7, 9.5, 4.5, 14.5, 4.5, 16, 7, 21, 7],
            ...<double>[21, 19.5, 3, 19.5, 3, 7],
          ],
        ], close: true);
        circle(12, 13, 3.5);
      case AppIcon.code:
        lines(<List<double>>[
          <double>[8, 7, 3, 12, 8, 17],
          <double>[16, 7, 21, 12, 16, 17],
          <double>[13.6, 5, 10.4, 19],
        ]);
      case AppIcon.eye || AppIcon.eyeOff:
        canvas.drawPath(
          Path()
            ..moveTo(2.5, 12)
            ..quadraticBezierTo(12, 0.5, 21.5, 12)
            ..quadraticBezierTo(12, 23.5, 2.5, 12),
          line,
        );
        circle(12, 12, 2.8);
        if (icon == AppIcon.eyeOff) {
          lines(<List<double>>[
            <double>[4.5, 4.5, 19.5, 19.5],
          ]);
        }
      case AppIcon.trash:
        lines(<List<double>>[
          <double>[4, 6.5, 20, 6.5],
          <double>[9, 6.5, 9, 3.8, 15, 3.8, 15, 6.5],
          <double>[6, 6.5, 7, 20.5, 17, 20.5, 18, 6.5],
          <double>[10, 10.5, 10, 16.5],
          <double>[14, 10.5, 14, 16.5],
        ]);
      case AppIcon.sun:
        circle(12, 12, 4);
        for (var i = 0; i < 8; i++) {
          final d = Offset.fromDirection(i * math.pi / 4);
          canvas.drawLine(
            const Offset(12, 12) + d * 7,
            const Offset(12, 12) + d * 9.3,
            line,
          );
        }
      case AppIcon.moon:
        canvas.drawPath(
          Path()
            ..moveTo(20, 14.5)
            ..arcToPoint(
              const Offset(9.5, 4),
              radius: const Radius.circular(8.5),
              largeArc: true,
            )
            ..arcToPoint(
              const Offset(20, 14.5),
              radius: const Radius.circular(8),
              clockwise: false,
            ),
          line,
        );
      case AppIcon.undo || AppIcon.redo:
        if (icon == AppIcon.redo) {
          canvas
            ..translate(24, 0)
            ..scale(-1, 1);
        }
        lines(<List<double>>[
          <double>[8.5, 4.5, 4, 9, 8.5, 13.5],
        ]);
        canvas.drawPath(
          Path()
            ..moveTo(4, 9)
            ..lineTo(14.5, 9)
            ..arcToPoint(
              const Offset(14.5, 19),
              radius: const Radius.circular(5),
            )
            ..lineTo(9, 19),
          line,
        );
      case AppIcon.replay:
        arc(12, 12.5, 8, -60, 300);
        lines(<List<double>>[
          <double>[8, 1.8, 8.4, 5.4, 4.8, 6.6],
        ]);
        lines(<List<double>>[
          <double>[10.3, 9.3, 15.3, 12.5, 10.3, 15.7],
        ], close: true);
      case AppIcon.compare:
        lines(<List<double>>[
          <double>[3, 17, 8, 11, 13, 14, 21, 5],
          <double>[3, 8, 8, 6, 14, 18, 21, 15],
        ]);
      case AppIcon.layers:
        lines(<List<double>>[
          <double>[12, 3.5, 21, 8.5, 12, 13.5, 3, 8.5],
        ], close: true);
        lines(<List<double>>[
          <double>[3, 12.5, 12, 17.5, 21, 12.5],
          <double>[3, 16.5, 12, 21.5, 21, 16.5],
        ]);
      case AppIcon.optionChain:
        lines(<List<double>>[
          for (final y in const <double>[6, 12, 18]) ...<List<double>>[
            <double>[3.5, y, 8, y],
            <double>[16, y, 20.5, y],
          ],
          <double>[12, 4, 12, 20],
        ]);
      case AppIcon.radar:
        arc(12, 12, 9, -30, 300);
        arc(12, 12, 4.8, -30, 300);
        lines(<List<double>>[
          <double>[12, 12, 19.5, 5.5],
        ]);
      case AppIcon.info:
        circle(12, 12, 9);
        circle(12, 7.8, 1.1, fill);
        lines(<List<double>>[
          <double>[12, 11.3, 12, 16.5],
        ]);
      case AppIcon.clock:
        circle(12, 12, 9);
        lines(<List<double>>[
          <double>[12, 6.8, 12, 12, 15.5, 14],
        ]);
      case AppIcon.invert:
        lines(<List<double>>[
          <double>[8, 20, 8, 4],
          <double>[4.5, 7.5, 8, 4, 11.5, 7.5],
          <double>[16, 4, 16, 20],
          <double>[12.5, 16.5, 16, 20, 19.5, 16.5],
        ]);
      case AppIcon.profile:
        lines(<List<double>>[
          <double>[4, 4, 4, 20],
          <double>[4, 7, 10, 7],
          <double>[4, 12, 19, 12],
          <double>[4, 17, 13, 17],
        ]);
      case AppIcon.candles:
        lines(<List<double>>[
          <double>[8, 3, 8, 6],
          <double>[8, 15, 8, 18],
          <double>[16, 6, 16, 9],
          <double>[16, 18, 16, 21],
        ]);
        box(5.5, 6, 10.5, 15, 1);
        box(13.5, 9, 18.5, 18, 1);
      case AppIcon.tapTrade:
        circle(12, 12, 2.6);
        circle(12, 12, 7);
        lines(<List<double>>[
          <double>[12, 2.5, 12, 5],
          <double>[12, 19, 12, 21.5],
          <double>[2.5, 12, 5, 12],
          <double>[19, 12, 21.5, 12],
        ]);
    }
  }

  static Path _star() {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -math.pi / 2 + i * math.pi / 5;
      final r = i.isEven ? 9.5 : 4.2;
      final x = 12 + r * math.cos(angle);
      final y = 12.6 + r * math.sin(angle);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(_LineIconPainter old) =>
      old.icon != icon || old.color != color;
}

/// Borderless icon button with a touch target around the icon.
class IconTap extends StatelessWidget {
  const IconTap(
    this.icon, {
    super.key,
    required this.onTap,
    required this.color,
    required this.label,
    this.size = 16,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
  });

  final AppIcon icon;
  final VoidCallback? onTap;
  final Color color;

  /// What the button does, for screen readers.
  final String label;
  final double size;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    enabled: onTap != null,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: padding,
        child: LineIcon(icon, color: color, size: size),
      ),
    ),
  );
}
