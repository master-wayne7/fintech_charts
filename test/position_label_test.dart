import 'dart:ui' as ui;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records every text the painter asks for.
class _RecordingTextCache extends ChartTextPainterCache {
  final List<String> texts = <String>[];

  @override
  TextPainter obtain(
    String text,
    TextStyle style, {
    TextAlign textAlign = TextAlign.left,
    double maxWidth = double.infinity,
  }) {
    texts.add(text);
    return super.obtain(text, style, textAlign: textAlign, maxWidth: maxWidth);
  }
}

/// Labels painted for a position drawing, keyed by `Target` and `Stop`.
Map<String, String> _labels(
  DrawingType type, {
  required double entry,
  required double target,
  required double stop,
}) {
  const start = 1767225600000;
  const plot = Rect.fromLTWH(0, 0, 400, 300);
  final chart = CandleChartController(
    initialCandles: <Candle>[
      for (var i = 0; i < 30; i++)
        Candle(
          timestampMs: start + i * 60000,
          open: entry,
          high: entry + 20,
          low: entry - 20,
          close: entry,
        ),
    ],
    timeframe: Timeframe.m1,
  );
  final cache = _RecordingTextCache();
  final recorder = ui.PictureRecorder();
  RangePositionVwapPainter.paint(
    canvas: Canvas(recorder),
    plotRect: plot,
    mapper: chart.createMapper(plot),
    drawing: ChartDrawingData(
      id: 'p',
      type: type,
      anchors: <DrawingAnchorPoint>[
        DrawingAnchorPoint(timestampMs: start, price: entry),
        DrawingAnchorPoint(timestampMs: start + 600000, price: target),
        DrawingAnchorPoint(timestampMs: start + 600000, price: stop),
      ],
    ),
    pts: const <Offset>[Offset(100, 150), Offset(300, 50), Offset(300, 200)],
    strokePaint: Paint(),
    theme: FintechChartTheme.dark(),
    textCache: cache,
    decimalPlaces: 2,
  );
  recorder.endRecording().dispose();
  final texts = cache.texts.toList();
  cache.clear();
  chart.dispose();
  return <String, String>{
    for (final t in texts)
      if (t.contains('(')) t.split(':').first: t.split('(').last,
  };
}

void main() {
  const long = DrawingType.longPosition;
  const short = DrawingType.shortPosition;

  for (final (name, type, entry, target, stop, targetText, stopText)
      in const <(String, DrawingType, double, double, double, String, String)>[
        ('long', long, 100, 110, 95, '+10.00%)', '-5.00%)'),
        ('short', short, 100, 90, 105, '+10.00%)', '-5.00%)'),
        ('long, stop in profit', long, 100, 110, 101, '+10.00%)', '+1.00%)'),
        ('short, stop in profit', short, 100, 90, 99, '+10.00%)', '+1.00%)'),
        ('stop at entry', long, 100, 110, 100, '+10.00%)', '0.00%)'),
        ('stop just past entry', long, 100, 110, 100.001, '+10.00%)', '0.00%)'),
        ('negative entry price', long, -100, -90, -105, '+10.00%)', '-5.00%)'),
      ]) {
    test('position label signs: $name', () {
      expect(
        _labels(type, entry: entry, target: target, stop: stop),
        <String, String>{'Target': targetText, 'Stop': stopText},
      );
    });
  }
}
