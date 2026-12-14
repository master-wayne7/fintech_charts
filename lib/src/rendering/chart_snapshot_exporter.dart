import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../drawing/drawing_models.dart';
import '../indicators/indicator_controller.dart';
import '../indicators/indicator_models.dart';
import '../models/candle.dart';
import '../models/chart_theme.dart';
import '../models/chart_type.dart';
import '../rendering/render_candle_chart.dart';
import '../rendering/render_drawings.dart';
import '../rendering/render_indicators.dart';
import '../utils/text_painter_cache.dart';

/// Captures live widget charts (via [RepaintBoundary]) or renders self-contained
/// offscreen chart scenes (with candles, watermark, overlay indicators, and
/// drawings) directly to PNG bytes without requiring a mounted UI.
abstract final class ChartSnapshotExporter {
  /// Captures a mounted [RepaintBoundary] identified by [boundaryKey] into
  /// encoded PNG bytes at [pixelRatio]. Returns `null` if unavailable.
  static Future<Uint8List?> captureBoundaryPng(
    GlobalKey boundaryKey, {
    double pixelRatio = 2.0,
  }) async {
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) return null;
    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  /// Renders a complete offscreen snapshot (candles + optional grid, watermark,
  /// overlay indicators, and drawings) to PNG bytes.
  static Future<Uint8List> renderOffscreenPng({
    required List<Candle> candles,
    Timeframe timeframe = Timeframe.m5,
    CandleChartType chartType = CandleChartType.candle,
    FintechChartTheme? theme,
    CandleChartConfig config = const CandleChartConfig(),
    MarketHours? marketHours,
    Size size = const Size(1200, 680),
    double pixelRatio = 2.0,
    List<ChartDrawingData> drawings = const <ChartDrawingData>[],
    List<IndicatorInstanceConfig> indicators =
        const <IndicatorInstanceConfig>[],
    IndicatorController? indicatorController,
  }) async {
    final effectiveTheme = theme ?? FintechChartTheme.dark();
    final tempController = CandleChartController(
      initialCandles: candles,
      timeframe: timeframe,
      chartType: chartType,
      config: config,
      marketHours: marketHours,
    );
    final tempRenderer = RenderCandleChart(
      controller: tempController,
      theme: effectiveTheme,
      devicePixelRatio: pixelRatio,
    );
    final textCache = ChartTextPainterCache(maxEntries: 128);
    IndicatorController? ownedIndicators;

    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.scale(pixelRatio, pixelRatio);

      final details = tempRenderer.paintCanvas(canvas, size);

      List<IndicatorOutput> overlayOutputs = const <IndicatorOutput>[];
      if (indicatorController != null) {
        overlayOutputs = indicatorController.overlayOutputs;
      } else if (indicators.isNotEmpty) {
        ownedIndicators = IndicatorController(
          chartController: tempController,
          initialIndicators: indicators,
        );
        overlayOutputs = ownedIndicators.overlayOutputs;
      }

      if (overlayOutputs.isNotEmpty) {
        final visibleRange = details.mapper.visibleBarRange();
        canvas.save();
        canvas.clipRect(details.plotRect);
        for (final output in overlayOutputs) {
          IndicatorSeriesRenderer.paint(
            canvas: canvas,
            plotRect: details.plotRect,
            viewport: details.viewport,
            candles: tempController.displayCandles,
            visibleRange: visibleRange,
            output: output,
            layout: details.pixelLayout,
            theme: effectiveTheme,
            textCache: textCache,
            decimalPlaces: config.decimalPlaces,
          );
        }
        canvas.restore();
      }

      if (drawings.isNotEmpty) {
        final ordered = List<ChartDrawingData>.of(drawings)
          ..sort((ChartDrawingData a, ChartDrawingData b) {
            return a.zIndex.compareTo(b.zIndex);
          });
        canvas.save();
        canvas.clipRect(details.plotRect);
        for (final drawing in ordered) {
          if (drawing.isHidden) continue;
          DrawingsRenderObject.paintSingleDrawing(
            canvas: canvas,
            plotRect: details.plotRect,
            mapper: details.mapper,
            drawing: drawing,
            theme: effectiveTheme,
            textCache: textCache,
            decimalPlaces: config.decimalPlaces,
          );
        }
        canvas.restore();
      }

      final picture = recorder.endRecording();
      final pxW = (size.width * pixelRatio).round().clamp(1, 8192);
      final pxH = (size.height * pixelRatio).round().clamp(1, 8192);
      final image = await picture.toImage(pxW, pxH);
      picture.dispose();
      try {
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) {
          throw StateError('Failed to encode offscreen chart image to PNG.');
        }
        return byteData.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } finally {
      ownedIndicators?.dispose();
      textCache.clear();
      tempRenderer.dispose();
      tempController.dispose();
    }
  }
}
