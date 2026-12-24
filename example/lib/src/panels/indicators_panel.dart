import 'dart:async';
import 'dart:math' as math;

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../state/workspace.dart';
import '../state/workspace_ui.dart';
import '../widgets/controls.dart';
import '../widgets/line_icon.dart';
import '../widgets/sheet_panel.dart';

enum _Filter {
  all('All'),
  main('Main chart'),
  sub('Sub chart'),
  favorites('Favourites');

  const _Filter(this.label);
  final String label;
}

/// Finds, adds, edits and removes indicators: a dialog, or a sheet on phones.
class IndicatorsPanel extends StatefulWidget {
  const IndicatorsPanel({super.key});

  @override
  State<IndicatorsPanel> createState() => _IndicatorsPanelState();
}

class _IndicatorsPanelState extends State<IndicatorsPanel> {
  static final List<IndicatorType> _types = <IndicatorType>[
    ...IndicatorType.values,
  ]..sort((a, b) => a.displayName.compareTo(b.displayName));

  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  _Filter _filter = _Filter.all;
  bool _showAdded = false;

  /// The indicator being edited, as it was before.
  IndicatorInstanceConfig? _editing;

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  bool _matches(IndicatorType type, _Filter filter, Set<IndicatorType> stars) =>
      switch (filter) {
        _Filter.all => true,
        _Filter.main => type.defaultPlacement == IndicatorPlacement.overlay,
        _Filter.sub => type.defaultPlacement == IndicatorPlacement.subchart,
        _Filter.favorites => stars.contains(type),
      };

  @override
  Widget build(BuildContext context) {
    final ws = Workspace.of(context);
    final s = ws.session;
    final ui = ws.ui;
    final p = Palette.of(context);
    final indicators = s.indicators;
    final split = ui.layout != WorkspaceLayout.single;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[ui, _search]),
      builder: (BuildContext context, _) {
        final editing = _editing;
        final String title;
        VoidCallback? back;
        if (editing != null) {
          title = editing.type.displayName;
          back = () => setState(() => _editing = null);
        } else if (_showAdded) {
          title = 'Added to chart';
          back = () => setState(() => _showAdded = false);
        } else {
          title = 'Indicators';
        }

        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (back != null)
                  IconTap(
                    AppIcon.back,
                    key: const ValueKey<String>('ind_back'),
                    label: 'Back',
                    color: p.fg,
                    size: 18,
                    padding: const EdgeInsets.fromLTRB(0, 6, 12, 6),
                    onTap: back,
                  ),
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
                IconTap(
                  AppIcon.close,
                  key: const ValueKey<String>('ind_close'),
                  label: 'Close',
                  color: p.fg,
                  size: 18,
                  padding: const EdgeInsets.all(6),
                  onTap: ui.closePanel,
                ),
              ],
            ),
            if (split)
              Text(
                s.activeSymbol,
                key: const ValueKey<String>('ind_chart_symbol'),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.muted, fontSize: 12.5),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: editing != null
                  ? _Editor(
                      key: ValueKey<String>(editing.id),
                      indicators: indicators,
                      original: editing,
                      onDone: () => setState(() => _editing = null),
                    )
                  : _showAdded
                  ? _AddedList(
                      indicators: indicators,
                      onEdit: (config) => setState(() => _editing = config),
                      onDone: ui.closePanel,
                    )
                  : _buildCatalog(ui, indicators),
            ),
          ],
        );

        if (ui.isCompact) {
          return SheetPanel(
            key: const ValueKey<String>('indicators_modal'),
            fill: true,
            // Leaves the chart in view, to see the changes.
            share: editing != null ? 0.5 : 0.86,
            onClose: ui.closePanel,
            child: Expanded(child: body),
          );
        }
        final size = MediaQuery.sizeOf(context);
        return Center(
          child: CardBox(
            key: const ValueKey<String>('indicators_modal'),
            width: 480,
            constraints: BoxConstraints(
              maxHeight: math.min(640, size.height - 96),
            ),
            padding: const EdgeInsets.all(16),
            child: body,
          ),
        );
      },
    );
  }

  Widget _buildCatalog(WorkspaceUi ui, IndicatorController indicators) {
    final p = Palette.of(context);
    final stars = ui.favoriteIndicators;
    final query = _search.text.trim().toLowerCase();
    final shown = <IndicatorType>[
      for (final t in _types)
        if (_matches(t, _filter, stars) &&
            (t.displayName.toLowerCase().contains(query) ||
                t.shortName.toLowerCase().contains(query)))
          t,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _searchFocus.requestFocus,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: Row(
              spacing: 10,
              children: <Widget>[
                LineIcon(AppIcon.search, color: p.muted, size: 16),
                Expanded(
                  child: Stack(
                    children: <Widget>[
                      if (_search.text.isEmpty)
                        Text(
                          'Search indicators',
                          style: TextStyle(color: p.muted, fontSize: 14),
                        ),
                      EditableText(
                        key: const ValueKey<String>('ind_search'),
                        controller: _search,
                        focusNode: _searchFocus,
                        style: TextStyle(color: p.fg, fontSize: 14),
                        cursorColor: p.accent,
                        backgroundCursorColor: p.surface,
                      ),
                    ],
                  ),
                ),
                if (_search.text.isNotEmpty)
                  IconTap(
                    AppIcon.close,
                    label: 'Clear search',
                    color: p.muted,
                    size: 13,
                    padding: EdgeInsets.zero,
                    onTap: _search.clear,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 6,
            children: <Widget>[
              for (final f in _Filter.values)
                ChipButton(
                  key: ValueKey<String>('ind_tab_${f.name}'),
                  label:
                      '${f.label} · '
                      '${_types.where((t) => _matches(t, f, stars)).length}',
                  active: _filter == f,
                  onTap: () => setState(() => _filter = f),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListenableBuilder(
            listenable: indicators,
            builder: (BuildContext context, _) {
              if (shown.isEmpty) {
                return Center(
                  child: Text(
                    _filter == _Filter.favorites && query.isEmpty
                        ? 'Tap a star to keep an indicator here'
                        : 'No indicators found',
                    style: TextStyle(color: p.muted, fontSize: 13),
                  ),
                );
              }
              return ListView.builder(
                padding: EdgeInsets.zero,
                itemCount: shown.length,
                itemBuilder: (BuildContext context, int i) {
                  final type = shown[i];
                  return _CatalogRow(
                    type: type,
                    count: indicators.configs
                        .where((c) => c.type == type)
                        .length,
                    starred: stars.contains(type),
                    onAdd: () => indicators.addIndicator(type),
                    onStar: () => ui.update(
                      () => stars.contains(type)
                          ? stars.remove(type)
                          : stars.add(type),
                    ),
                  );
                },
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        ListenableBuilder(
          listenable: indicators,
          builder: (BuildContext context, _) => _WideButton(
            key: const ValueKey<String>('ind_show_added'),
            label: 'View added to chart · ${indicators.totalCount}',
            onTap: () => setState(() => _showAdded = true),
          ),
        ),
      ],
    );
  }
}

class _CatalogRow extends StatelessWidget {
  const _CatalogRow({
    required this.type,
    required this.count,
    required this.starred,
    required this.onAdd,
    required this.onStar,
  });

  final IndicatorType type;
  final int count;
  final bool starred;
  final VoidCallback onAdd;
  final VoidCallback onStar;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return GestureDetector(
      key: ValueKey<String>('add_ind_${type.name}'),
      behavior: HitTestBehavior.opaque,
      onTap: onAdd,
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: p.border)),
        ),
        child: Row(
          children: <Widget>[
            IconTap(
              starred ? AppIcon.starFilled : AppIcon.star,
              key: ValueKey<String>('star_ind_${type.name}'),
              label: starred ? 'Remove from favourites' : 'Add to favourites',
              color: starred ? p.amber : p.muted,
              padding: const EdgeInsets.fromLTRB(2, 14, 12, 14),
              onTap: onStar,
            ),
            Expanded(
              child: Text(
                type.displayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.fg, fontSize: 13.5),
              ),
            ),
            if (count > 0)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  count == 1 ? 'Added' : 'Added $count',
                  style: TextStyle(color: p.muted, fontSize: 11.5),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 4, 0),
              child: LineIcon(AppIcon.addCircle, color: p.bull, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

/// Indicators on the chart, with script plots at the end.
class _AddedList extends StatelessWidget {
  const _AddedList({
    required this.indicators,
    required this.onEdit,
    required this.onDone,
  });

  final IndicatorController indicators;
  final ValueChanged<IndicatorInstanceConfig> onEdit;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: indicators,
      builder: (BuildContext context, _) {
        final configs = indicators.configs;
        final ids = <String>{for (final c in configs) c.id};
        final scripts = <String>{
          for (final o in indicators.overlayOutputs) o.instanceId,
          for (final c in indicators.subChartConfigs) c.id,
        }.difference(ids);

        Widget row(
          String id,
          String title,
          Color color, {
          List<Widget> actions = const <Widget>[],
          required VoidCallback onRemove,
        }) => Container(
          key: ValueKey<String>('added_ind_$id'),
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.border)),
          ),
          child: Row(
            children: <Widget>[
              IconTap(
                AppIcon.removeCircle,
                key: ValueKey<String>('remove_ind_$id'),
                label: 'Remove $title',
                color: p.bear,
                size: 20,
                padding: const EdgeInsets.fromLTRB(2, 13, 12, 13),
                onTap: onRemove,
              ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.fg, fontSize: 13.5),
                ),
              ),
              ...actions,
            ],
          ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: indicators.totalCount == 0
                  ? Center(
                      child: Text(
                        'Nothing added yet',
                        style: TextStyle(color: p.muted, fontSize: 13),
                      ),
                    )
                  : ListView(
                      padding: EdgeInsets.zero,
                      children: <Widget>[
                        for (final c in configs)
                          row(
                            c.id,
                            indicators.outputFor(c.id)?.title ??
                                c.type.displayName,
                            c.colors.isEmpty ? p.muted : c.colors.first,
                            onRemove: () => indicators.removeIndicator(c.id),
                            actions: <Widget>[
                              IconTap(
                                c.visible ? AppIcon.eye : AppIcon.eyeOff,
                                key: ValueKey<String>('toggle_ind_${c.id}'),
                                label: c.visible ? 'Hide' : 'Show',
                                color: c.visible ? p.fg : p.muted,
                                size: 18,
                                padding: const EdgeInsets.all(10),
                                onTap: () => indicators.toggleVisibility(c.id),
                              ),
                              IconTap(
                                AppIcon.pencil,
                                key: ValueKey<String>('edit_ind_${c.id}'),
                                label: 'Edit',
                                color: p.fg,
                                size: 18,
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  10,
                                  4,
                                  10,
                                ),
                                onTap: () => onEdit(c),
                              ),
                            ],
                          ),
                        for (final id in scripts)
                          row(
                            id,
                            indicators.outputFor(id)?.title ?? 'Script',
                            p.muted,
                            onRemove: () => indicators.removeCustomOutput(id),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 8),
            _WideButton(
              key: const ValueKey<String>('ind_done'),
              label: 'Done',
              filled: true,
              onTap: onDone,
            ),
          ],
        );
      },
    );
  }
}

/// Settings of one indicator. Changes show on the chart at once; Cancel puts
/// [original] back.
class _Editor extends StatefulWidget {
  const _Editor({
    super.key,
    required this.indicators,
    required this.original,
    required this.onDone,
  });

  final IndicatorController indicators;
  final IndicatorInstanceConfig original;
  final VoidCallback onDone;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  static const List<Color> _swatches = <Color>[
    Color(0xFF38BDF8),
    Color(0xFFF59E0B),
    Color(0xFF16A34A),
    Color(0xFFEF4444),
    Color(0xFFA855F7),
    Color(0xFFEC4899),
    Color(0xFF14B8A6),
    Color(0xFF94A3B8),
  ];

  /// Settings that are factors or percentages. All others count bars.
  static const Map<String, num> _fractions = <String, num>{
    'stdDev': 0.1,
    'multiplier': 0.1,
    'percent': 0.1,
    'offset': 0.05,
    'step': 0.01,
    'maxStep': 0.01,
  };

  bool _style = false;
  late IndicatorInstanceConfig _config = widget.original;

  void _apply(IndicatorInstanceConfig config) {
    setState(() => _config = config);
    widget.indicators.updateIndicator(config);
  }

  void _step(String key, int direction) {
    final by = _fractions[key] ?? 1;
    final next = (_config.params[key]! + by * direction).clamp(by, 500);
    // Rounded, so ten steps of 0.1 give exactly 1.
    final value = by == 1 ? next.round() : (next * 100).round() / 100;
    if (value == _config.params[key]) return;
    _apply(
      _config.copyWith(params: <String, num>{..._config.params, key: value}),
    );
  }

  /// `kPeriod` becomes `K period`.
  static String _label(String key) {
    final words = key.replaceAllMapped(
      RegExp('[A-Z]'),
      (m) => ' ${m[0]!.toLowerCase()}',
    );
    return words[0].toUpperCase() + words.substring(1);
  }

  static String _number(num value) => value == value.roundToDouble()
      ? '${value.round()}'
      : value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final series =
        widget.indicators.outputFor(_config.id)?.series ??
        const <IndicatorPlotSeries>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          spacing: 6,
          children: <Widget>[
            for (final (label, style) in const <(String, bool)>[
              ('Inputs', false),
              ('Style', true),
            ])
              ChipButton(
                key: ValueKey<String>('ind_edit_${label.toLowerCase()}'),
                label: label,
                active: _style == style,
                onTap: () => setState(() => _style = style),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (_style)
                  for (final (i, color) in _config.colors.indexed)
                    _ColorRow(
                      label: series.length == _config.colors.length
                          ? series[i].label
                          : 'Color ${i + 1}',
                      index: i,
                      selected: color,
                      swatches: _swatches,
                      onSelect: (Color value) => _apply(
                        _config.copyWith(
                          colors: <Color>[..._config.colors]..[i] = value,
                        ),
                      ),
                    )
                else if (_config.params.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'This indicator has no inputs',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.muted, fontSize: 13),
                    ),
                  )
                else
                  for (final MapEntry(:key, :value) in _config.params.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              _label(key),
                              style: TextStyle(color: p.fg, fontSize: 14),
                            ),
                          ),
                          _StepButton(
                            key: ValueKey<String>('param_${key}_minus'),
                            icon: AppIcon.minus,
                            label: 'Decrease ${_label(key)}',
                            onStep: () => _step(key, -1),
                          ),
                          SizedBox(
                            width: 58,
                            child: Text(
                              _number(value),
                              key: ValueKey<String>('param_$key'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: p.fg,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          _StepButton(
                            key: ValueKey<String>('param_${key}_plus'),
                            icon: AppIcon.plus,
                            label: 'Increase ${_label(key)}',
                            onStep: () => _step(key, 1),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          spacing: 8,
          children: <Widget>[
            Expanded(
              child: _WideButton(
                key: const ValueKey<String>('ind_edit_defaults'),
                label: 'Defaults',
                onTap: () {
                  final fresh = IndicatorInstanceConfig.defaults(
                    _config.type,
                    id: _config.id,
                  );
                  _apply(
                    _config.copyWith(
                      params: fresh.params,
                      colors: fresh.colors,
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: _WideButton(
                key: const ValueKey<String>('ind_edit_cancel'),
                label: 'Cancel',
                onTap: () {
                  widget.indicators.updateIndicator(widget.original);
                  widget.onDone();
                },
              ),
            ),
            Expanded(
              child: _WideButton(
                key: const ValueKey<String>('ind_edit_done'),
                label: 'Done',
                filled: true,
                onTap: widget.onDone,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ColorRow extends StatelessWidget {
  const _ColorRow({
    required this.label,
    required this.index,
    required this.selected,
    required this.swatches,
    required this.onSelect,
  });

  final String label;
  final int index;
  final Color selected;
  final List<Color> swatches;
  final ValueChanged<Color> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: <Widget>[
          Text(label, style: TextStyle(color: p.fg, fontSize: 13.5)),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: <Widget>[
              for (final (i, color) in <Color>[
                if (!swatches.contains(selected)) selected,
                ...swatches,
              ].indexed)
                GestureDetector(
                  key: ValueKey<String>('color_${index}_$i'),
                  onTap: () => onSelect(color),
                  child: Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                    child: color == selected
                        ? const LineIcon(
                            AppIcon.check,
                            color: Color(0xFFFFFFFF),
                            size: 15,
                          )
                        : null,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Round button that repeats while held.
class _StepButton extends StatefulWidget {
  const _StepButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onStep,
  });

  final AppIcon icon;
  final String label;
  final VoidCallback onStep;

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton> {
  Timer? _repeat;

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onStep,
        onLongPressStart: (_) => _repeat = Timer.periodic(
          const Duration(milliseconds: 60),
          (_) => widget.onStep(),
        ),
        onLongPressEnd: (_) => _stop(),
        onLongPressCancel: _stop,
        child: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: p.border),
          ),
          child: LineIcon(widget.icon, color: p.fg, size: 15),
        ),
      ),
    );
  }
}

class _WideButton extends StatelessWidget {
  const _WideButton({
    super.key,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 40,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: filled ? p.fg : null,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: filled ? p.fg : p.border),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: filled ? p.card : p.fg,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
