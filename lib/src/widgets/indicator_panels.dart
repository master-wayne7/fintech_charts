import 'package:flutter/widgets.dart';

import '../indicators/indicator_controller.dart';
import '../indicators/indicator_models.dart';

/// Filter category for [IndicatorSelectorPanel].
enum IndicatorSelectorCategory {
  all('All'),
  overlay('Overlays'),
  oscillator('Oscillators');

  const IndicatorSelectorCategory(this.label);

  /// Display tab label.
  final String label;
}

/// Pure-`widgets.dart` searchable, categorized picker for adding any built-in
/// technical indicator to [IndicatorController].
class IndicatorSelectorPanel extends StatefulWidget {
  /// Creates an [IndicatorSelectorPanel].
  const IndicatorSelectorPanel({
    super.key,
    required this.indicatorController,
    this.onIndicatorAdded,
    this.backgroundColor = const Color(0xFF111827),
    this.borderColor = const Color(0xFF262E3D),
    this.foregroundColor = const Color(0xFFE2E8F0),
    this.accentColor = const Color(0xFF38BDF8),
  });

  /// Target indicator controller.
  final IndicatorController indicatorController;

  /// Optional callback invoked when an indicator is added.
  final ValueChanged<IndicatorInstanceConfig>? onIndicatorAdded;

  /// Surface background color.
  final Color backgroundColor;

  /// Border color.
  final Color borderColor;

  /// Text color.
  final Color foregroundColor;

  /// Accent color for selected category & tags.
  final Color accentColor;

  @override
  State<IndicatorSelectorPanel> createState() => _IndicatorSelectorPanelState();
}

class _IndicatorSelectorPanelState extends State<IndicatorSelectorPanel> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  IndicatorSelectorCategory _category = IndicatorSelectorCategory.all;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      if (_searchController.text != _query) {
        setState(() => _query = _searchController.text.trim().toLowerCase());
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<IndicatorType> get _filteredTypes {
    return IndicatorType.values
        .where((t) {
          if (_category == IndicatorSelectorCategory.overlay &&
              t.defaultPlacement != IndicatorPlacement.overlay) {
            return false;
          }
          if (_category == IndicatorSelectorCategory.oscillator &&
              t.defaultPlacement != IndicatorPlacement.subchart) {
            return false;
          }
          if (_query.isEmpty) return true;
          return t.shortName.toLowerCase().contains(_query) ||
              t.displayName.toLowerCase().contains(_query);
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredTypes;

    return Container(
      decoration: BoxDecoration(
        color: widget.backgroundColor,
        border: Border.all(color: widget.borderColor),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Search box
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              border: Border.all(color: widget.borderColor),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: <Widget>[
                if (_query.isEmpty)
                  Text(
                    'Search indicators...',
                    style: TextStyle(
                      color: widget.foregroundColor.withValues(alpha: 0.45),
                      fontSize: 12,
                    ),
                  ),
                EditableText(
                  controller: _searchController,
                  focusNode: _searchFocus,
                  style: TextStyle(color: widget.foregroundColor, fontSize: 12),
                  cursorColor: widget.accentColor,
                  backgroundCursorColor: widget.borderColor,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Category tabs
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final cat in IndicatorSelectorCategory.values)
                GestureDetector(
                  key: ValueKey<String>('ind_cat_${cat.name}'),
                  onTap: () => setState(() => _category = cat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: cat == _category
                          ? widget.accentColor.withValues(alpha: 0.18)
                          : const Color(0x00000000),
                      border: Border.all(
                        color: cat == _category
                            ? widget.accentColor
                            : widget.borderColor,
                      ),
                    ),
                    child: Text(
                      cat.label,
                      style: TextStyle(
                        color: cat == _category
                            ? widget.accentColor
                            : widget.foregroundColor,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: items.length,
              itemBuilder: (BuildContext ctx, int idx) {
                final t = items[idx];
                return GestureDetector(
                  key: ValueKey<String>('add_ind_${t.name}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    final added = widget.indicatorController.addIndicator(t);
                    widget.onIndicatorAdded?.call(added);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 7,
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            t.displayName,
                            style: TextStyle(
                              color: widget.foregroundColor,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Text(
                          t.defaultPlacement == IndicatorPlacement.overlay
                              ? 'Overlay'
                              : 'Pane',
                          style: TextStyle(
                            color: widget.foregroundColor.withValues(
                              alpha: 0.5,
                            ),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Pure-`widgets.dart` strip of active indicators with visibility toggle, quick
/// period adjustment, and removal controls.
class ActiveIndicatorsPanel extends StatelessWidget {
  /// Creates an [ActiveIndicatorsPanel].
  const ActiveIndicatorsPanel({
    super.key,
    required this.indicatorController,
    this.backgroundColor = const Color(0xFF111827),
    this.borderColor = const Color(0xFF262E3D),
    this.foregroundColor = const Color(0xFFE2E8F0),
    this.accentColor = const Color(0xFF38BDF8),
  });

  /// Bound indicator controller.
  final IndicatorController indicatorController;

  /// Surface background color.
  final Color backgroundColor;

  /// Border color.
  final Color borderColor;

  /// Text color.
  final Color foregroundColor;

  /// Accent color.
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: indicatorController,
      builder: (BuildContext context, _) {
        final configs = indicatorController.configs;
        if (configs.isEmpty) {
          return const SizedBox.shrink();
        }

        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final cfg in configs)
              _ActiveIndicatorChip(
                cfg: cfg,
                indicatorController: indicatorController,
                backgroundColor: backgroundColor,
                borderColor: borderColor,
                foregroundColor: foregroundColor,
                accentColor: accentColor,
              ),
          ],
        );
      },
    );
  }
}

class _ActiveIndicatorChip extends StatelessWidget {
  const _ActiveIndicatorChip({
    required this.cfg,
    required this.indicatorController,
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.accentColor,
  });

  final IndicatorInstanceConfig cfg;
  final IndicatorController indicatorController;
  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final title =
        indicatorController.outputFor(cfg.id)?.title ?? cfg.type.shortName;
    final hasPeriod = cfg.params.containsKey('period');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: cfg.visible ? borderColor : borderColor.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          GestureDetector(
            key: ValueKey<String>('toggle_ind_${cfg.id}'),
            onTap: () => indicatorController.toggleVisibility(cfg.id),
            child: Text(
              title,
              style: TextStyle(
                color: cfg.visible
                    ? foregroundColor
                    : foregroundColor.withValues(alpha: 0.4),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (hasPeriod) ...<Widget>[
            const SizedBox(width: 6),
            GestureDetector(
              key: ValueKey<String>('dec_period_${cfg.id}'),
              onTap: () {
                final cur = cfg.intParam('period', 14);
                if (cur > 2) {
                  indicatorController.updateIndicator(
                    cfg.copyWith(
                      params: <String, num>{...cfg.params, 'period': cur - 1},
                    ),
                  );
                }
              },
              child: Text(
                '−',
                style: TextStyle(color: accentColor, fontSize: 12),
              ),
            ),
            const SizedBox(width: 4),
            GestureDetector(
              key: ValueKey<String>('inc_period_${cfg.id}'),
              onTap: () {
                final cur = cfg.intParam('period', 14);
                indicatorController.updateIndicator(
                  cfg.copyWith(
                    params: <String, num>{...cfg.params, 'period': cur + 1},
                  ),
                );
              },
              child: Text(
                '+',
                style: TextStyle(color: accentColor, fontSize: 12),
              ),
            ),
          ],
          const SizedBox(width: 6),
          GestureDetector(
            key: ValueKey<String>('remove_ind_${cfg.id}'),
            onTap: () => indicatorController.removeIndicator(cfg.id),
            child: Text(
              '×',
              style: TextStyle(
                color: foregroundColor.withValues(alpha: 0.7),
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
