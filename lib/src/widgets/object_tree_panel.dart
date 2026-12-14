import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../controllers/compare_symbol_controller.dart';
import '../drawing/chart_draw_controller.dart';
import '../drawing/drawing_models.dart';
import '../indicators/indicator_controller.dart';
import '../indicators/indicator_models.dart';

/// Pure-`widgets.dart` TradingView-style Object Tree sidebar/panel managing
/// visibility, locking, z-order, selection, and deletion across indicators,
/// drawings, comparison overlays, and chart volume/VPVR layers.
class ObjectTreePanel extends StatelessWidget {
  /// Creates an [ObjectTreePanel].
  const ObjectTreePanel({
    super.key,
    required this.chartController,
    required this.indicatorController,
    required this.drawController,
    this.compareController,
    this.backgroundColor = const Color(0xFF141414),
    this.surfaceColor = const Color(0xFF222222),
    this.borderColor = const Color(0xFF282828),
    this.foregroundColor = const Color(0xFFEEEEEE),
    this.mutedColor = const Color(0xFF9CA3AF),
    this.accentColor = const Color(0xFF38BDF8),
  });

  /// Primary candlestick controller (VPVR & volume overlay toggles).
  final CandleChartController chartController;

  /// Indicator layer controller.
  final IndicatorController indicatorController;

  /// Persisted drawing layer controller.
  final ChartDrawController drawController;

  /// Optional comparison symbol overlay controller.
  final CompareSymbolController? compareController;

  /// Panel background fill.
  final Color backgroundColor;

  /// Row/card surface background.
  final Color surfaceColor;

  /// Border stroke color.
  final Color borderColor;

  /// Primary text color.
  final Color foregroundColor;

  /// Muted secondary label color.
  final Color mutedColor;

  /// Selected item highlight color.
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final merged = Listenable.merge(<Listenable>[
      chartController,
      indicatorController,
      drawController,
      ?compareController,
    ]);

    return Container(
      key: const ValueKey<String>('object_tree_panel'),
      color: backgroundColor,
      child: ListenableBuilder(
        listenable: merged,
        builder: (BuildContext context, _) {
          final cfg = chartController.config;
          final indConfigs = indicatorController.configs;
          final drawings = drawController.drawings.reversed.toList(
            growable: false,
          );
          final compares =
              compareController?.series ?? const <CompareSymbolSeries>[];

          return ListView(
            padding: const EdgeInsets.all(10),
            children: <Widget>[
              _sectionTitle('CHART LAYERS'),
              const SizedBox(height: 6),
              _TreeRow(
                key: const ValueKey<String>('tree_vpvr_row'),
                title: 'Volume Profile (VPVR)',
                subtitle: '${cfg.volumeProfileBins} bins • Value Area',
                visible: cfg.showVolumeProfile,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                foregroundColor: foregroundColor,
                mutedColor: mutedColor,
                accentColor: accentColor,
                onToggleVisible: () => chartController.updateConfig(
                  cfg.copyWith(showVolumeProfile: !cfg.showVolumeProfile),
                ),
              ),
              _TreeRow(
                key: const ValueKey<String>('tree_vol_row'),
                title: 'Volume Overlay Bars',
                subtitle: 'In-plot histogram',
                visible: cfg.showVolumeOverlay,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                foregroundColor: foregroundColor,
                mutedColor: mutedColor,
                accentColor: accentColor,
                onToggleVisible: () => chartController.updateConfig(
                  cfg.copyWith(showVolumeOverlay: !cfg.showVolumeOverlay),
                ),
              ),
              if (compares.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                _sectionTitle('COMPARE SYMBOLS (${compares.length})'),
                const SizedBox(height: 6),
                for (final s in compares)
                  _TreeRow(
                    key: ValueKey<String>('tree_compare_${s.id}'),
                    title: s.symbol,
                    subtitle: s.normalizeToPercentage
                        ? '% Normalized'
                        : 'Raw Price',
                    colorDot: s.color,
                    visible: s.visible,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    foregroundColor: foregroundColor,
                    mutedColor: mutedColor,
                    accentColor: accentColor,
                    onToggleVisible: () =>
                        compareController?.toggleVisibility(s.id),
                    onDelete: () => compareController?.removeSeries(s.id),
                  ),
              ],
              const SizedBox(height: 10),
              _sectionTitle('INDICATORS (${indConfigs.length})'),
              const SizedBox(height: 6),
              if (indConfigs.isEmpty)
                _emptyHint('No active indicators')
              else
                for (final IndicatorInstanceConfig c in indConfigs)
                  _TreeRow(
                    key: ValueKey<String>('tree_ind_${c.id}'),
                    title: '${c.type.shortName} ${c.params.values.join("/")}',
                    subtitle: c.type.displayName,
                    colorDot: c.colors.isNotEmpty
                        ? c.colors.first
                        : accentColor,
                    visible: c.visible,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    foregroundColor: foregroundColor,
                    mutedColor: mutedColor,
                    accentColor: accentColor,
                    onToggleVisible: () => indicatorController.updateIndicator(
                      c.copyWith(visible: !c.visible),
                    ),
                    onDelete: () => indicatorController.removeIndicator(c.id),
                  ),
              const SizedBox(height: 10),
              _sectionTitle('DRAWINGS (${drawings.length})'),
              const SizedBox(height: 6),
              if (drawings.isEmpty)
                _emptyHint('No chart drawings yet')
              else
                for (final ChartDrawingData d in drawings)
                  _TreeRow(
                    key: ValueKey<String>('tree_draw_${d.id}'),
                    title: d.text.isNotEmpty ? d.text : d.type.label,
                    subtitle: 'z:${d.zIndex} • ${d.anchors.length} pts',
                    colorDot: d.style.color,
                    selected: drawController.selectedDrawingId == d.id,
                    visible: !d.isHidden && !drawController.hideAll,
                    locked: d.locked || drawController.lockAll,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    foregroundColor: foregroundColor,
                    mutedColor: mutedColor,
                    accentColor: accentColor,
                    onTap: () => drawController.selectDrawing(d.id),
                    onToggleVisible: () => drawController.toggleHide(d.id),
                    onToggleLock: () => drawController.toggleLock(d.id),
                    onBringFront: () => drawController.bringToFront(d.id),
                    onSendBack: () => drawController.sendToBack(d.id),
                    onDelete: () => drawController.removeDrawing(d.id),
                  ),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        color: mutedColor,
        fontSize: 10,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
      ),
    );
  }

  Widget _emptyHint(String msg) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(msg, style: TextStyle(color: mutedColor, fontSize: 11)),
    );
  }
}

class _TreeRow extends StatelessWidget {
  const _TreeRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.visible,
    required this.surfaceColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.mutedColor,
    required this.accentColor,
    this.colorDot,
    this.selected = false,
    this.locked,
    this.onTap,
    this.onToggleVisible,
    this.onToggleLock,
    this.onBringFront,
    this.onSendBack,
    this.onDelete,
  });

  final String title;
  final String subtitle;
  final bool visible;
  final Color surfaceColor;
  final Color borderColor;
  final Color foregroundColor;
  final Color mutedColor;
  final Color accentColor;
  final Color? colorDot;
  final bool selected;
  final bool? locked;
  final VoidCallback? onTap;
  final VoidCallback? onToggleVisible;
  final VoidCallback? onToggleLock;
  final VoidCallback? onBringFront;
  final VoidCallback? onSendBack;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 5),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accentColor.withValues(alpha: 0.14) : surfaceColor,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: selected ? accentColor : borderColor),
        ),
        child: Row(
          children: <Widget>[
            if (colorDot != null) ...<Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: colorDot,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(
                      color: visible ? foregroundColor : mutedColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(color: mutedColor, fontSize: 9.5),
                  ),
                ],
              ),
            ),
            if (onBringFront != null)
              _IconAction('↑', mutedColor, onBringFront!),
            if (onSendBack != null) _IconAction('↓', mutedColor, onSendBack!),
            if (locked != null && onToggleLock != null)
              _IconAction(
                locked! ? '🔒' : '🔓',
                locked! ? accentColor : mutedColor,
                onToggleLock!,
              ),
            if (onToggleVisible != null)
              _IconAction(
                visible ? '👁' : '🚫',
                visible ? foregroundColor : mutedColor,
                onToggleVisible!,
              ),
            if (onDelete != null)
              _IconAction('✕', const Color(0xFFF23645), onDelete!),
          ],
        ),
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction(this.glyph, this.color, this.onTap);

  final String glyph;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(glyph, style: TextStyle(color: color, fontSize: 11.5)),
      ),
    );
  }
}
