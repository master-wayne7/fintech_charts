import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controllers/candle_chart_controller.dart';
import '../controllers/crosshair_controller.dart';
import '../drawing/chart_draw_controller.dart';
import '../drawing/drawing_builder_controller.dart';
import '../drawing/drawing_models.dart';
import '../drawing/drawing_types.dart';
import '../indicators/indicator_controller.dart';
import '../rendering/render_base_chart.dart';
import '../trading/trade_models.dart';
import '../trading/trade_overlay_controller.dart';

/// Intent to cancel active tool placement or deselect the active drawing.
class CancelDrawingIntent extends Intent {
  /// Creates a [CancelDrawingIntent].
  const CancelDrawingIntent();
}

/// Intent to delete the currently selected unlocked drawing.
class DeleteSelectedDrawingIntent extends Intent {
  /// Creates a [DeleteSelectedDrawingIntent].
  const DeleteSelectedDrawingIntent();
}

/// Intent to undo the last drawing edit.
class UndoDrawingIntent extends Intent {
  /// Creates an [UndoDrawingIntent].
  const UndoDrawingIntent();
}

/// Intent to redo the last undone drawing edit.
class RedoDrawingIntent extends Intent {
  /// Creates a [RedoDrawingIntent].
  const RedoDrawingIntent();
}

/// Intent to activate a drawing tool via keyboard shortcut (`Alt + T/H/V/F`,
/// `Alt + Shift + R`).
class SelectDrawingToolIntent extends Intent {
  /// Creates a [SelectDrawingToolIntent].
  const SelectDrawingToolIntent(this.tool);

  /// Target drawing tool.
  final DrawingType tool;
}

/// Intent to copy or paste the selected drawing (`Ctrl+C` / `Ctrl+V`).
class CopyDrawingIntent extends Intent {
  const CopyDrawingIntent();
}

class PasteDrawingIntent extends Intent {
  const PasteDrawingIntent();
}

/// Intent to pan/zoom the chart or nudge the selected drawing via arrow keys.
class ChartNavigateIntent extends Intent {
  const ChartNavigateIntent({
    required this.dxBars,
    required this.dyFraction,
    this.zoomFactor,
    this.resetView = false,
    this.openIndicators = false,
  });

  final double dxBars;
  final double dyFraction;
  final double? zoomFactor;
  final bool resetView;
  final bool openIndicators;
}

/// Intent to move the crosshair by [delta] candles, reading the candle aloud
/// when a screen reader is active.
class ChartStepCandleIntent extends Intent {
  const ChartStepCandleIntent(this.delta);

  final int delta;
}

enum _ToolbarGlyph {
  cursor,
  trendline,
  fib,
  elliot,
  shape,
  text,
  measure,
  magnet,
  lock,
  eye,
  stayInTool,
  undo,
  redo,
  trash,
  star,
}

/// Pure-Flutter composable toolbar for selecting drawing tools by group,
/// toggling magnet snapping, locking/hiding drawings, undoing/redoing,
/// pinning favorites to a quick bar, and clearing drawings.
class ChartDrawingToolbar extends StatefulWidget {
  /// Creates a [ChartDrawingToolbar].
  const ChartDrawingToolbar({
    super.key,
    required this.drawController,
    required this.builderController,
    this.indicatorController,
    this.tradeOverlayController,
    this.onClearDrawings,
    this.onClearIndicators,
    this.onClearTradesAndAlerts,
    this.axis = Axis.vertical,
    this.backgroundColor = const Color(0xFF171717),
    this.flyoutColor = const Color(0xFF222222),
    this.activeColor = const Color(0xFF38BDF8),
    this.foregroundColor = const Color(0xFFE5E5E5),
    this.borderColor = const Color(0xFF333333),
    this.borderRadius = 8.0,
    this.expand = false,
    this.initialFavorites = const <DrawingType>{
      DrawingType.trendline,
      DrawingType.horizontalLine,
      DrawingType.fibonacciRetracement,
      DrawingType.rectangle,
    },
  });

  /// Drawing collection controller.
  final ChartDrawController drawController;

  /// Interactive tool builder controller.
  final ChartDrawingBuilderController builderController;

  /// Optional indicator controller enabling "Remove indicators" in the Delete
  /// popup menu.
  final IndicatorController? indicatorController;

  /// Optional trade overlay controller enabling "Remove orders & alerts" in
  /// the Delete popup menu.
  final TradeOverlayController? tradeOverlayController;

  /// Optional override for clearing drawings from the Delete popup.
  final VoidCallback? onClearDrawings;

  /// Optional callback/override for clearing indicators from the Delete popup.
  final VoidCallback? onClearIndicators;

  /// Optional callback/override for clearing chart orders, alerts, and
  /// positions from the Delete popup.
  final VoidCallback? onClearTradesAndAlerts;

  /// Toolbar layout direction.
  final Axis axis;

  /// Surface background color.
  final Color backgroundColor;

  /// Flyout popup background color.
  final Color flyoutColor;

  /// Highlight color for the active tool or toggle.
  final Color activeColor;

  /// Icon/text color.
  final Color foregroundColor;

  /// Border divider color.
  final Color borderColor;

  /// Corner radius for the floating rail container.
  final double borderRadius;

  /// Whether the toolbar stretches to fill available vertical/horizontal
  /// workspace height (full-height rounded left rail).
  final bool expand;

  /// Default pinned drawing tools when the user opens the Favorites Quick Bar.
  final Set<DrawingType> initialFavorites;

  @override
  State<ChartDrawingToolbar> createState() => _ChartDrawingToolbarState();
}

class _ChartDrawingToolbarState extends State<ChartDrawingToolbar> {
  final OverlayPortalController _favoritesPortal = OverlayPortalController();
  final LayerLink _toolbarLink = LayerLink();
  late final Set<DrawingType> _favorites = <DrawingType>{
    ...widget.initialFavorites,
  };
  bool _showFavoritesBar = false;

  void _toggleFavorite(DrawingType tool) {
    setState(() {
      if (!_favorites.add(tool)) {
        _favorites.remove(tool);
      }
    });
  }

  void _toggleFavoritesBar() {
    setState(() => _showFavoritesBar = !_showFavoritesBar);
    if (Overlay.maybeOf(context) != null) {
      if (_showFavoritesBar) {
        _favoritesPortal.show();
      } else {
        _favoritesPortal.hide();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasOverlay = Overlay.maybeOf(context) != null;

    final listenables = <Listenable>[
      widget.drawController,
      widget.builderController,
    ];

    return ListenableBuilder(
      listenable: Listenable.merge(listenables),
      builder: (BuildContext context, _) {
        final children = <Widget>[
          for (final group in DrawingToolGroup.values)
            _ToolGroupFlyoutButton(
              group: group,
              activeTool: widget.builderController.activeTool,
              axis: widget.axis,
              flyoutColor: widget.flyoutColor,
              borderColor: widget.borderColor,
              activeColor: widget.activeColor,
              foregroundColor: widget.foregroundColor,
              favorites: _favorites,
              onToggleFavorite: _toggleFavorite,
              onSelectTool: widget.builderController.selectTool,
            ),
          _ToolbarDivider(axis: widget.axis, color: widget.borderColor),
          _MagnetFlyoutButton(
            mode: widget.builderController.magnetMode,
            axis: widget.axis,
            flyoutColor: widget.flyoutColor,
            borderColor: widget.borderColor,
            activeColor: widget.activeColor,
            foregroundColor: widget.foregroundColor,
            onSelectMode: widget.builderController.setMagnetMode,
          ),
          _ToolbarGlyphButton(
            key: const ValueKey<String>('toolbar_lock_all'),
            semanticsLabel: widget.drawController.lockAll
                ? 'Unlock all'
                : 'Lock all',
            glyph: _ToolbarGlyph.lock,
            active: widget.drawController.lockAll,
            activeColor: widget.activeColor,
            foregroundColor: widget.foregroundColor,
            onPressed: () => widget.drawController.setAllLocked(
              !widget.drawController.lockAll,
            ),
          ),
          _ToolbarGlyphButton(
            key: const ValueKey<String>('toolbar_hide_all'),
            semanticsLabel: widget.drawController.hideAll
                ? 'Show drawings'
                : 'Hide drawings',
            glyph: _ToolbarGlyph.eye,
            active: widget.drawController.hideAll,
            activeColor: widget.activeColor,
            foregroundColor: widget.foregroundColor,
            onPressed: () => widget.drawController.setAllHidden(
              !widget.drawController.hideAll,
            ),
          ),
          _ToolbarGlyphButton(
            key: const ValueKey<String>('toolbar_keep_drawing'),
            semanticsLabel: widget.builderController.stayInTool
                ? 'Disable keep drawing'
                : 'Keep drawing mode',
            glyph: _ToolbarGlyph.stayInTool,
            active: widget.builderController.stayInTool,
            activeColor: widget.activeColor,
            foregroundColor: widget.foregroundColor,
            onPressed: () => widget.builderController.setStayInTool(
              !widget.builderController.stayInTool,
            ),
          ),
          _ToolbarGlyphButton(
            key: const ValueKey<String>('toolbar_undo'),
            semanticsLabel: 'Undo',
            glyph: _ToolbarGlyph.undo,
            active: false,
            enabled:
                widget.drawController.canUndo ||
                widget.builderController.draftAnchors.isNotEmpty,
            activeColor: widget.activeColor,
            foregroundColor: widget.foregroundColor,
            onPressed: () {
              if (!widget.builderController.undoDraftStep()) {
                widget.drawController.undo();
              }
            },
          ),
          _ToolbarGlyphButton(
            key: const ValueKey<String>('toolbar_redo'),
            semanticsLabel: 'Redo',
            glyph: _ToolbarGlyph.redo,
            active: false,
            enabled: widget.drawController.canRedo,
            activeColor: widget.activeColor,
            foregroundColor: widget.foregroundColor,
            onPressed: widget.drawController.redo,
          ),
          _TrashFlyoutButton(
            drawController: widget.drawController,
            indicatorController: widget.indicatorController,
            tradeOverlayController: widget.tradeOverlayController,
            axis: widget.axis,
            flyoutColor: widget.flyoutColor,
            borderColor: widget.borderColor,
            activeColor: widget.activeColor,
            foregroundColor: widget.foregroundColor,
            onClearDrawings: widget.onClearDrawings,
            onClearIndicators: widget.onClearIndicators,
            onClearTradesAndAlerts: widget.onClearTradesAndAlerts,
          ),
          _ToolbarDivider(axis: widget.axis, color: widget.borderColor),
          _ToolbarGlyphButton(
            key: const ValueKey<String>('toolbar_favorites'),
            semanticsLabel: 'Favorites Quick Bar',
            glyph: _ToolbarGlyph.star,
            active: _showFavoritesBar,
            activeColor: const Color(0xFFF59E0B),
            foregroundColor: widget.foregroundColor,
            onPressed: _toggleFavoritesBar,
          ),
        ];

        final rail = Container(
          height: widget.expand && widget.axis == Axis.vertical
              ? double.infinity
              : null,
          width: widget.expand && widget.axis == Axis.horizontal
              ? double.infinity
              : null,
          decoration: BoxDecoration(
            color: widget.backgroundColor,
            border: Border.all(color: widget.borderColor),
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: SingleChildScrollView(
            scrollDirection: widget.axis,
            child: Flex(
              direction: widget.axis,
              mainAxisSize: MainAxisSize.min,
              children: children,
            ),
          ),
        );

        if (!hasOverlay) return rail;

        return CompositedTransformTarget(
          link: _toolbarLink,
          child: OverlayPortal(
            controller: _favoritesPortal,
            overlayChildBuilder: (BuildContext ctx) {
              return Stack(
                children: <Widget>[
                  CompositedTransformFollower(
                    link: _toolbarLink,
                    targetAnchor: Alignment.topRight,
                    followerAnchor: Alignment.topLeft,
                    offset: const Offset(10, 0),
                    child: Container(
                      key: const ValueKey<String>('favorites_quick_bar'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: widget.flyoutColor,
                        border: Border.all(color: widget.borderColor),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Text(
                            '★',
                            style: TextStyle(
                              color: Color(0xFFF59E0B),
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (_favorites.isEmpty)
                            Text(
                              'Star tools to pin',
                              style: TextStyle(
                                color: widget.foregroundColor.withValues(
                                  alpha: 0.6,
                                ),
                                fontSize: 11,
                              ),
                            )
                          else
                            for (final fav in _favorites) ...<Widget>[
                              GestureDetector(
                                key: ValueKey<String>('fav_tool_${fav.name}'),
                                onTap: () =>
                                    widget.builderController.selectTool(fav),
                                child: Container(
                                  margin: const EdgeInsets.only(right: 4),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        widget.builderController.activeTool ==
                                            fav
                                        ? widget.activeColor.withValues(
                                            alpha: 0.2,
                                          )
                                        : widget.backgroundColor,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color:
                                          widget.builderController.activeTool ==
                                              fav
                                          ? widget.activeColor
                                          : widget.borderColor,
                                    ),
                                  ),
                                  child: Text(
                                    _toolShortIcon(fav),
                                    style: TextStyle(
                                      color:
                                          widget.builderController.activeTool ==
                                              fav
                                          ? widget.activeColor
                                          : widget.foregroundColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
            child: rail,
          ),
        );
      },
    );
  }
}

/// Wraps a chart subtree with pro-terminal keyboard shortcuts for
/// drawing tools (`Escape`, `Delete`, `Ctrl/Cmd+Z/Y/C/V`, `Alt+T/H/V/F`,
/// `Alt+Shift+R`, Arrow-key nudge) and chart navigation (`←`/`→`, `Ctrl+←/→`,
/// `Ctrl+↑/↓`, `Alt+R`, `/`).
class ChartDrawingShortcuts extends StatefulWidget {
  /// Creates a [ChartDrawingShortcuts].
  const ChartDrawingShortcuts({
    super.key,
    required this.drawController,
    required this.builderController,
    this.chartController,
    this.crossHairController,
    this.detailsProvider,
    this.onOpenIndicators,
    required this.child,
  });

  /// Target drawing controller.
  final ChartDrawController drawController;

  /// Target builder controller.
  final ChartDrawingBuilderController builderController;

  /// Optional chart controller enabling arrow-key pan, `Ctrl+Up/Down` zoom,
  /// `Alt+R` reset, and horizontal line drop at crosshair price (`Alt+H`).
  final CandleChartController? chartController;

  /// Optional crosshair controller used by `Alt+H` quick horizontal line drop
  /// and `Shift+Left/Right` candle stepping.
  final CrossHairController? crossHairController;

  /// Optional render geometry callback for accurate zoom focal X and nudging.
  final CandleChartRenderDetails? Function()? detailsProvider;

  /// Optional callback invoked when pressing `/`.
  final VoidCallback? onOpenIndicators;

  /// Child chart widget.
  final Widget child;

  @override
  State<ChartDrawingShortcuts> createState() => _ChartDrawingShortcutsState();
}

class _ChartDrawingShortcutsState extends State<ChartDrawingShortcuts> {
  final FocusNode _focusNode = FocusNode();
  ChartDrawingData? _clipboardDrawing;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  bool get _isEditingTextFocused {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.escape): CancelDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.delete):
            DeleteSelectedDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.backspace):
            DeleteSelectedDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.keyZ, control: true):
            UndoDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.keyZ, meta: true):
            UndoDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true):
            RedoDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true):
            RedoDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.keyY, control: true):
            RedoDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.keyY, meta: true):
            RedoDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.keyC, control: true):
            CopyDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.keyC, meta: true):
            CopyDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.keyV, control: true):
            PasteDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.keyV, meta: true):
            PasteDrawingIntent(),
        SingleActivator(LogicalKeyboardKey.keyT, alt: true):
            SelectDrawingToolIntent(DrawingType.trendline),
        SingleActivator(LogicalKeyboardKey.keyH, alt: true):
            SelectDrawingToolIntent(DrawingType.horizontalLine),
        SingleActivator(LogicalKeyboardKey.keyV, alt: true):
            SelectDrawingToolIntent(DrawingType.verticalLine),
        SingleActivator(LogicalKeyboardKey.keyF, alt: true):
            SelectDrawingToolIntent(DrawingType.fibonacciRetracement),
        SingleActivator(LogicalKeyboardKey.keyR, alt: true, shift: true):
            SelectDrawingToolIntent(DrawingType.rectangle),
        SingleActivator(LogicalKeyboardKey.arrowLeft): ChartNavigateIntent(
          dxBars: -3.0,
          dyFraction: 0.0,
        ),
        SingleActivator(LogicalKeyboardKey.arrowRight): ChartNavigateIntent(
          dxBars: 3.0,
          dyFraction: 0.0,
        ),
        SingleActivator(LogicalKeyboardKey.arrowUp): ChartNavigateIntent(
          dxBars: 0.0,
          dyFraction: 0.01,
        ),
        SingleActivator(LogicalKeyboardKey.arrowDown): ChartNavigateIntent(
          dxBars: 0.0,
          dyFraction: -0.01,
        ),
        SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true):
            ChartStepCandleIntent(-1),
        SingleActivator(LogicalKeyboardKey.arrowRight, shift: true):
            ChartStepCandleIntent(1),
        SingleActivator(LogicalKeyboardKey.arrowLeft, control: true):
            ChartNavigateIntent(dxBars: -12.0, dyFraction: 0.0),
        SingleActivator(LogicalKeyboardKey.arrowRight, control: true):
            ChartNavigateIntent(dxBars: 12.0, dyFraction: 0.0),
        SingleActivator(LogicalKeyboardKey.arrowUp, control: true):
            ChartNavigateIntent(dxBars: 0.0, dyFraction: 0.0, zoomFactor: 1.2),
        SingleActivator(LogicalKeyboardKey.arrowDown, control: true):
            ChartNavigateIntent(dxBars: 0.0, dyFraction: 0.0, zoomFactor: 0.83),
        SingleActivator(LogicalKeyboardKey.keyR, alt: true):
            ChartNavigateIntent(dxBars: 0.0, dyFraction: 0.0, resetView: true),
        SingleActivator(LogicalKeyboardKey.slash): ChartNavigateIntent(
          dxBars: 0.0,
          dyFraction: 0.0,
          openIndicators: true,
        ),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          CancelDrawingIntent: _CancelDrawingAction(
            builderController: widget.builderController,
            drawController: widget.drawController,
            crossHairController: widget.crossHairController,
          ),
          ChartStepCandleIntent: _ChartShortcutAction<ChartStepCandleIntent>(
            isEnabledCheck: () =>
                !_isEditingTextFocused && widget.crossHairController != null,
            onInvoke: (ChartStepCandleIntent intent) {
              widget.crossHairController?.stepCandle(intent.delta);
            },
          ),
          DeleteSelectedDrawingIntent:
              _ChartShortcutAction<DeleteSelectedDrawingIntent>(
                isEnabledCheck: () => !_isEditingTextFocused,
                onInvoke: (_) {
                  final selected = widget.drawController.selectedDrawing;
                  if (selected != null &&
                      !selected.locked &&
                      !widget.drawController.lockAll) {
                    widget.drawController.removeDrawing(selected.id);
                  }
                },
              ),
          UndoDrawingIntent: _ChartShortcutAction<UndoDrawingIntent>(
            isEnabledCheck: () => !_isEditingTextFocused,
            onInvoke: (_) {
              if (!widget.builderController.undoDraftStep()) {
                widget.drawController.undo();
              }
            },
          ),
          RedoDrawingIntent: _ChartShortcutAction<RedoDrawingIntent>(
            isEnabledCheck: () => !_isEditingTextFocused,
            onInvoke: (_) {
              widget.drawController.redo();
            },
          ),
          CopyDrawingIntent: _ChartShortcutAction<CopyDrawingIntent>(
            isEnabledCheck: () => !_isEditingTextFocused,
            onInvoke: (_) {
              _clipboardDrawing = widget.drawController.selectedDrawing;
            },
          ),
          PasteDrawingIntent: _ChartShortcutAction<PasteDrawingIntent>(
            isEnabledCheck: () => !_isEditingTextFocused,
            onInvoke: (_) {
              final src =
                  _clipboardDrawing ?? widget.drawController.selectedDrawing;
              if (src == null) return;
              final pasted = src.copyWith(
                id: widget.drawController.generateId(src.type),
                zIndex: 0,
                locked: false,
                anchors: <DrawingAnchorPoint>[
                  for (final a in src.anchors)
                    a.copyWith(price: a.price * 1.003),
                ],
              );
              widget.drawController.addDrawing(pasted);
            },
          ),
          SelectDrawingToolIntent:
              _ChartShortcutAction<SelectDrawingToolIntent>(
                isEnabledCheck: () => !_isEditingTextFocused,
                onInvoke: (SelectDrawingToolIntent intent) {
                  // Alt+H drops a horizontal line immediately at the active crosshair
                  // price (quick-alert behavior) when crosshair + geometry are present.
                  if (intent.tool == DrawingType.horizontalLine &&
                      widget.crossHairController != null &&
                      widget.crossHairController!.isActive &&
                      widget.chartController != null) {
                    final st = widget.crossHairController!.state;
                    widget.drawController.addDrawing(
                      ChartDrawingData(
                        id: widget.drawController.generateId(
                          DrawingType.horizontalLine,
                        ),
                        type: DrawingType.horizontalLine,
                        anchors: <DrawingAnchorPoint>[
                          DrawingAnchorPoint(
                            timestampMs: st.snappedTimeMs,
                            price: st.snappedPrice,
                          ),
                        ],
                        style: widget.builderController.defaultStyle,
                      ),
                    );
                    return;
                  }
                  widget.builderController.selectTool(intent.tool);
                },
              ),
          ChartNavigateIntent: _ChartShortcutAction<ChartNavigateIntent>(
            isEnabledCheck: () => !_isEditingTextFocused,
            onInvoke: (ChartNavigateIntent intent) {
              if (intent.openIndicators) {
                widget.onOpenIndicators?.call();
                return;
              }
              final chart = widget.chartController;
              if (intent.resetView) {
                chart?.resetView();
                return;
              }
              final plotRect =
                  widget.detailsProvider?.call()?.plotRect ??
                  const Rect.fromLTWH(0, 0, 800, 400);
              if (intent.zoomFactor != null && chart != null) {
                chart.zoomX(intent.zoomFactor!, plotRect: plotRect);
                return;
              }

              // Arrow key without modifiers nudges selected unlocked drawing!
              final selected = widget.drawController.selectedDrawing;
              if (selected != null &&
                  !selected.locked &&
                  !widget.drawController.lockAll &&
                  intent.dxBars.abs() <= 4.0) {
                final tfMs = chart?.timeframe.durationMs ?? 300000;
                final barDelta = intent.dxBars.sign.round();
                final vp = chart?.buildViewport(plotRect);
                final priceSpan = vp != null
                    ? (vp.maxPrice - vp.minPrice).abs()
                    : 100.0;
                final priceDelta = priceSpan * intent.dyFraction;
                widget.drawController.updateDrawing(
                  selected.copyWith(
                    anchors: <DrawingAnchorPoint>[
                      for (final a in selected.anchors)
                        a.copyWith(
                          timestampMs: a.timestampMs + barDelta * tfMs,
                          price: a.price + priceDelta,
                        ),
                    ],
                  ),
                );
                return;
              }

              if (chart != null && intent.dxBars != 0.0) {
                chart.scrollByPixels(
                  -intent.dxBars * chart.barSpacing,
                  plotWidth: plotRect.width,
                );
              }
            },
          ),
        },
        child: Focus(
          focusNode: _focusNode,
          autofocus: true,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) {
              if (!_focusNode.hasFocus && !_isEditingTextFocused) {
                _focusNode.requestFocus();
              }
            },
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _ChartShortcutAction<T extends Intent> extends Action<T> {
  _ChartShortcutAction({required this.isEnabledCheck, required this.onInvoke});

  final bool Function() isEnabledCheck;
  final void Function(T intent) onInvoke;

  @override
  bool isEnabled(T intent) => isEnabledCheck();

  @override
  Object? invoke(T intent) {
    onInvoke(intent);
    return null;
  }
}

/// Floating step prompt pill displayed while placing a drawing.
class _CancelDrawingAction extends Action<CancelDrawingIntent> {
  _CancelDrawingAction({
    required this.builderController,
    required this.drawController,
    this.crossHairController,
  });

  final ChartDrawingBuilderController builderController;
  final ChartDrawController drawController;
  final CrossHairController? crossHairController;

  bool get _isStepping => crossHairController?.state.isStepped ?? false;

  @override
  bool isEnabled(CancelDrawingIntent intent) =>
      builderController.isBuilding ||
      drawController.selectedDrawing != null ||
      _isStepping;

  @override
  Object? invoke(CancelDrawingIntent intent) {
    if (builderController.isBuilding) {
      builderController.cancel();
    } else if (drawController.selectedDrawing != null) {
      drawController.selectDrawing(null);
    } else if (_isStepping) {
      crossHairController!.hide();
    }
    return null;
  }
}

class ChartDrawingStepBanner extends StatelessWidget {
  /// Creates a [ChartDrawingStepBanner].
  const ChartDrawingStepBanner({
    super.key,
    required this.builderController,
    this.backgroundColor = const Color(0xDD0F172A),
    this.foregroundColor = const Color(0xFFF8FAFC),
    this.accentColor = const Color(0xFF38BDF8),
  });

  /// Builder controller observed for active tool & step prompt.
  final ChartDrawingBuilderController builderController;

  /// Banner fill color.
  final Color backgroundColor;

  /// Text color.
  final Color foregroundColor;

  /// Accent color for tool label and action buttons.
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: builderController,
      builder: (BuildContext context, _) {
        final prompt = builderController.stepPrompt;
        if (!builderController.isBuilding || prompt == null) {
          return const SizedBox.shrink();
        }
        final strategy = builderController.activeStrategy;
        final canFinish =
            strategy != null &&
            strategy.requiredPointCount == null &&
            !strategy.isFreehandStroke &&
            builderController.draftAnchors.length >= 2;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accentColor.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: Text(
                  '${builderController.activeTool.label}: $prompt',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(color: foregroundColor, fontSize: 12),
                ),
              ),
              if (canFinish) ...<Widget>[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: builderController.finishMultiPoint,
                  child: Text(
                    'Done',
                    style: TextStyle(
                      color: accentColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              GestureDetector(
                onTap: builderController.cancel,
                child: Text(
                  '×',
                  style: TextStyle(
                    color: foregroundColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _toolShortIcon(DrawingType t) {
  return switch (t) {
    DrawingType.pointerCursor => '↖',
    DrawingType.crosshair => '┼',
    DrawingType.trendline => '╱',
    DrawingType.horizontalLine => '─',
    DrawingType.horizontalRay => '⊢',
    DrawingType.ray => '↗',
    DrawingType.extendedLine => '⟷',
    DrawingType.verticalLine => '│',
    DrawingType.arrow => '➔',
    DrawingType.parallelChannel => '∥',
    DrawingType.fibonacciRetracement => '≡',
    DrawingType.fibonacciExtension => '⫸',
    DrawingType.gannBox => '⊞',
    DrawingType.gannFan => '⚹',
    DrawingType.gannSquare || DrawingType.gannSquareFixed => '⊡',
    DrawingType.rectangle => '▭',
    DrawingType.circle => '◯',
    DrawingType.triangle => '△',
    DrawingType.brush => '✎',
    DrawingType.path => '☍',
    _ => t.label.substring(0, 2),
  };
}

String? _toolShortcutBadge(DrawingType t) {
  return switch (t) {
    DrawingType.trendline => 'Alt+T',
    DrawingType.horizontalLine => 'Alt+H',
    DrawingType.verticalLine => 'Alt+V',
    DrawingType.fibonacciRetracement => 'Alt+F',
    DrawingType.rectangle => 'Alt+Shift+R',
    _ => null,
  };
}

class _ToolGroupFlyoutButton extends StatefulWidget {
  const _ToolGroupFlyoutButton({
    required this.group,
    required this.activeTool,
    required this.axis,
    required this.flyoutColor,
    required this.borderColor,
    required this.activeColor,
    required this.foregroundColor,
    required this.favorites,
    required this.onToggleFavorite,
    required this.onSelectTool,
  });

  final DrawingToolGroup group;
  final DrawingType activeTool;
  final Axis axis;
  final Color flyoutColor;
  final Color borderColor;
  final Color activeColor;
  final Color foregroundColor;
  final Set<DrawingType> favorites;
  final ValueChanged<DrawingType> onToggleFavorite;
  final ValueChanged<DrawingType> onSelectTool;

  @override
  State<_ToolGroupFlyoutButton> createState() => _ToolGroupFlyoutButtonState();
}

class _ToolGroupFlyoutButtonState extends State<_ToolGroupFlyoutButton> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final FocusNode _popupFocus = FocusNode();

  @override
  void dispose() {
    _popupFocus.dispose();
    super.dispose();
  }

  void _togglePortal() {
    _portal.toggle();
    if (_portal.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _portal.isShowing) {
          _popupFocus.requestFocus();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isGroupActive = widget.activeTool.group == widget.group;
    final tools = DrawingType.values
        .where((t) => t.group == widget.group)
        .toList(growable: false);
    final hasOverlay = Overlay.maybeOf(context) != null;

    final button = _ToolbarGlyphButton(
      semanticsLabel: widget.group.label,
      glyph: _glyphForGroup(widget.group),
      active: isGroupActive,
      activeColor: widget.activeColor,
      foregroundColor: widget.foregroundColor,
      onPressed: hasOverlay
          ? _togglePortal
          : () {
              final curIdx = tools.indexOf(widget.activeTool);
              final nextTool = tools[(curIdx + 1) % tools.length];
              widget.onSelectTool(nextTool);
            },
    );

    if (!hasOverlay) {
      return button;
    }

    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (BuildContext ctx) {
          return CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.escape): _portal.hide,
            },
            child: Focus(
              focusNode: _popupFocus,
              autofocus: true,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: _portal.hide,
                    ),
                  ),
                  CompositedTransformFollower(
                    link: _link,
                    targetAnchor: widget.axis == Axis.vertical
                        ? Alignment.topRight
                        : Alignment.bottomLeft,
                    followerAnchor: Alignment.topLeft,
                    offset: const Offset(6, 0),
                    child: Container(
                      width: 248,
                      constraints: const BoxConstraints(maxHeight: 310),
                      decoration: BoxDecoration(
                        color: widget.flyoutColor,
                        border: Border.all(color: widget.borderColor),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                              child: Text(
                                widget.group.label.toUpperCase(),
                                style: TextStyle(
                                  color: widget.foregroundColor.withValues(
                                    alpha: 0.5,
                                  ),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                            for (final t in tools)
                              Container(
                                color: t == widget.activeTool
                                    ? widget.activeColor.withValues(alpha: 0.14)
                                    : const Color(0x00000000),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          _portal.hide();
                                          widget.onSelectTool(t);
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 7,
                                          ),
                                          child: Row(
                                            children: <Widget>[
                                              SizedBox(
                                                width: 18,
                                                child: Text(
                                                  _toolShortIcon(t),
                                                  style: TextStyle(
                                                    color:
                                                        t == widget.activeTool
                                                        ? widget.activeColor
                                                        : widget
                                                              .foregroundColor,
                                                    fontSize: 11.5,
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                child: Text(
                                                  t.label,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color:
                                                        t == widget.activeTool
                                                        ? widget.activeColor
                                                        : widget
                                                              .foregroundColor,
                                                    fontSize: 11.5,
                                                    fontWeight:
                                                        t == widget.activeTool
                                                        ? FontWeight.w600
                                                        : FontWeight.w400,
                                                  ),
                                                ),
                                              ),
                                              if (_toolShortcutBadge(t) != null)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        left: 4,
                                                      ),
                                                  child: Text(
                                                    _toolShortcutBadge(t)!,
                                                    style: TextStyle(
                                                      color: widget
                                                          .foregroundColor
                                                          .withValues(
                                                            alpha: 0.45,
                                                          ),
                                                      fontSize: 9.5,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => widget.onToggleFavorite(t),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 6,
                                        ),
                                        child: Text(
                                          widget.favorites.contains(t)
                                              ? '★'
                                              : '☆',
                                          style: TextStyle(
                                            color: widget.favorites.contains(t)
                                                ? const Color(0xFFF59E0B)
                                                : widget.foregroundColor
                                                      .withValues(alpha: 0.4),
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        child: button,
      ),
    );
  }

  static _ToolbarGlyph _glyphForGroup(DrawingToolGroup group) {
    return switch (group) {
      DrawingToolGroup.cursors => _ToolbarGlyph.cursor,
      DrawingToolGroup.lines => _ToolbarGlyph.trendline,
      DrawingToolGroup.fibAndGann => _ToolbarGlyph.fib,
      DrawingToolGroup.elliotWaves => _ToolbarGlyph.elliot,
      DrawingToolGroup.shapes => _ToolbarGlyph.shape,
      DrawingToolGroup.annotations => _ToolbarGlyph.text,
      DrawingToolGroup.measurementAndTrading => _ToolbarGlyph.measure,
    };
  }
}

class _MagnetFlyoutButton extends StatefulWidget {
  const _MagnetFlyoutButton({
    required this.mode,
    required this.axis,
    required this.flyoutColor,
    required this.borderColor,
    required this.activeColor,
    required this.foregroundColor,
    required this.onSelectMode,
  });

  final ChartMagnetMode mode;
  final Axis axis;
  final Color flyoutColor;
  final Color borderColor;
  final Color activeColor;
  final Color foregroundColor;
  final ValueChanged<ChartMagnetMode> onSelectMode;

  @override
  State<_MagnetFlyoutButton> createState() => _MagnetFlyoutButtonState();
}

class _MagnetFlyoutButtonState extends State<_MagnetFlyoutButton> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final FocusNode _popupFocus = FocusNode();

  @override
  void dispose() {
    _popupFocus.dispose();
    super.dispose();
  }

  void _togglePortal() {
    _portal.toggle();
    if (_portal.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _portal.isShowing) {
          _popupFocus.requestFocus();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasOverlay = Overlay.maybeOf(context) != null;
    final button = _ToolbarGlyphButton(
      key: const ValueKey<String>('toolbar_magnet'),
      semanticsLabel: 'Magnet: ${widget.mode.label}',
      glyph: _ToolbarGlyph.magnet,
      active: widget.mode != ChartMagnetMode.off,
      activeColor: widget.activeColor,
      foregroundColor: widget.foregroundColor,
      onPressed: hasOverlay
          ? _togglePortal
          : () {
              final nextIdx =
                  (widget.mode.index + 1) % ChartMagnetMode.values.length;
              widget.onSelectMode(ChartMagnetMode.values[nextIdx]);
            },
    );

    if (!hasOverlay) {
      return button;
    }

    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (BuildContext ctx) {
          return CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.escape): _portal.hide,
            },
            child: Focus(
              focusNode: _popupFocus,
              autofocus: true,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: _portal.hide,
                    ),
                  ),
                  CompositedTransformFollower(
                    link: _link,
                    targetAnchor: widget.axis == Axis.vertical
                        ? Alignment.topRight
                        : Alignment.bottomLeft,
                    followerAnchor: Alignment.topLeft,
                    offset: const Offset(6, 0),
                    child: Container(
                      width: 170,
                      decoration: BoxDecoration(
                        color: widget.flyoutColor,
                        border: Border.all(color: widget.borderColor),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          for (final m in ChartMagnetMode.values)
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                _portal.hide();
                                widget.onSelectMode(m);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                child: Text(
                                  m.label,
                                  style: TextStyle(
                                    color: m == widget.mode
                                        ? widget.activeColor
                                        : widget.foregroundColor,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        child: button,
      ),
    );
  }
}

class _TrashFlyoutButton extends StatefulWidget {
  const _TrashFlyoutButton({
    required this.drawController,
    required this.indicatorController,
    required this.tradeOverlayController,
    required this.axis,
    required this.flyoutColor,
    required this.borderColor,
    required this.activeColor,
    required this.foregroundColor,
    required this.onClearDrawings,
    required this.onClearIndicators,
    required this.onClearTradesAndAlerts,
  });

  final ChartDrawController drawController;
  final IndicatorController? indicatorController;
  final TradeOverlayController? tradeOverlayController;
  final Axis axis;
  final Color flyoutColor;
  final Color borderColor;
  final Color activeColor;
  final Color foregroundColor;
  final VoidCallback? onClearDrawings;
  final VoidCallback? onClearIndicators;
  final VoidCallback? onClearTradesAndAlerts;

  @override
  State<_TrashFlyoutButton> createState() => _TrashFlyoutButtonState();
}

class _TrashFlyoutButtonState extends State<_TrashFlyoutButton> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final FocusNode _popupFocus = FocusNode();

  int get _indicatorCount => widget.indicatorController?.totalCount ?? 0;

  int get _tradeCount {
    final trade = widget.tradeOverlayController;
    return trade == null
        ? 0
        : trade.orders.length + trade.alerts.length + trade.positions.length;
  }

  late (int, int) _counts = (_indicatorCount, _tradeCount);

  @override
  void initState() {
    super.initState();
    widget.indicatorController?.addListener(_onCountsMayChange);
    widget.tradeOverlayController?.addListener(_onCountsMayChange);
  }

  @override
  void didUpdateWidget(_TrashFlyoutButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.indicatorController != widget.indicatorController) {
      oldWidget.indicatorController?.removeListener(_onCountsMayChange);
      widget.indicatorController?.addListener(_onCountsMayChange);
    }
    if (oldWidget.tradeOverlayController != widget.tradeOverlayController) {
      oldWidget.tradeOverlayController?.removeListener(_onCountsMayChange);
      widget.tradeOverlayController?.addListener(_onCountsMayChange);
    }
  }

  // Both controllers notify on every live tick, but only the counts are shown.
  void _onCountsMayChange() {
    if (mounted && (_indicatorCount, _tradeCount) != _counts) setState(() {});
  }

  @override
  void dispose() {
    widget.indicatorController?.removeListener(_onCountsMayChange);
    widget.tradeOverlayController?.removeListener(_onCountsMayChange);
    _popupFocus.dispose();
    super.dispose();
  }

  void _clearDrawingsUnlocked() {
    if (widget.onClearDrawings != null) {
      widget.onClearDrawings!();
    } else {
      widget.drawController.clearDrawings(includeLocked: false);
    }
  }

  void _clearIndicators() {
    if (widget.onClearIndicators != null) {
      widget.onClearIndicators!();
    } else {
      widget.indicatorController?.clearAll();
    }
  }

  void _clearTradesAndAlerts() {
    if (widget.onClearTradesAndAlerts != null) {
      widget.onClearTradesAndAlerts!();
      return;
    }
    final trade = widget.tradeOverlayController;
    if (trade == null) return;
    trade.setOrders(const <ChartTradeOrder>[]);
    trade.setAlerts(const <ChartPriceAlert>[]);
    trade.setPositions(const <ChartTradePosition>[]);
  }

  @override
  Widget build(BuildContext context) {
    final hasOverlay = Overlay.maybeOf(context) != null;
    final drawCtrl = widget.drawController;
    final indCtrl = widget.indicatorController;
    final tradeCtrl = widget.tradeOverlayController;

    final drawingCount = drawCtrl.length;
    final lockedCount = drawCtrl.lockedDrawingCount;
    final unlockedCount = drawingCount - lockedCount;
    final indicatorCount = _indicatorCount;
    final tradeCount = _tradeCount;
    _counts = (indicatorCount, tradeCount);
    final selected = drawCtrl.selectedDrawing;
    final hasAnyTarget =
        drawingCount > 0 || indicatorCount > 0 || tradeCount > 0;

    final button = _ToolbarGlyphButton(
      key: const ValueKey<String>('toolbar_clear'),
      semanticsLabel: 'Remove drawings or indicators',
      glyph: _ToolbarGlyph.trash,
      active: _portal.isShowing,
      enabled: hasOverlay || drawingCount > 0,
      dimmed: !hasAnyTarget,
      activeColor: widget.activeColor,
      foregroundColor: widget.foregroundColor,
      onPressed: hasOverlay
          ? () {
              setState(() => _portal.toggle());
              if (_portal.isShowing) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && _portal.isShowing) {
                    _popupFocus.requestFocus();
                  }
                });
              }
            }
          : _clearDrawingsUnlocked,
    );

    if (!hasOverlay) return button;

    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (BuildContext ctx) {
          return CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  setState(() => _portal.hide()),
            },
            child: Focus(
              focusNode: _popupFocus,
              autofocus: true,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: () => setState(() => _portal.hide()),
                    ),
                  ),
                  CompositedTransformFollower(
                    link: _link,
                    targetAnchor: widget.axis == Axis.vertical
                        ? Alignment.topRight
                        : Alignment.bottomLeft,
                    followerAnchor: Alignment.topLeft,
                    offset: const Offset(6, 0),
                    child: Container(
                      key: const ValueKey<String>('trash_popup_menu'),
                      width: 244,
                      decoration: BoxDecoration(
                        color: widget.flyoutColor,
                        border: Border.all(color: widget.borderColor),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                            child: Text(
                              'REMOVE FROM CHART',
                              style: TextStyle(
                                color: widget.foregroundColor.withValues(
                                  alpha: 0.5,
                                ),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                          if (selected != null &&
                              !selected.locked &&
                              !drawCtrl.lockAll)
                            _TrashMenuItem(
                              key: const ValueKey<String>(
                                'trash_remove_selected',
                              ),
                              label: 'Remove selected (${selected.type.label})',
                              shortcut: 'Del',
                              enabled: true,
                              foregroundColor: widget.foregroundColor,
                              accentColor: widget.activeColor,
                              onTap: () {
                                setState(() => _portal.hide());
                                drawCtrl.removeDrawing(selected.id);
                              },
                            ),
                          _TrashMenuItem(
                            key: const ValueKey<String>(
                              'trash_remove_drawings',
                            ),
                            label: lockedCount > 0
                                ? 'Remove unlocked drawings ($unlockedCount)'
                                : 'Remove drawings ($unlockedCount)',
                            enabled: unlockedCount > 0,
                            foregroundColor: widget.foregroundColor,
                            accentColor: widget.activeColor,
                            onTap: () {
                              setState(() => _portal.hide());
                              _clearDrawingsUnlocked();
                            },
                          ),
                          if (lockedCount > 0)
                            _TrashMenuItem(
                              key: const ValueKey<String>(
                                'trash_remove_all_drawings',
                              ),
                              label: 'Remove all drawings ($drawingCount)',
                              enabled: drawingCount > 0,
                              foregroundColor: widget.foregroundColor,
                              accentColor: widget.activeColor,
                              onTap: () {
                                setState(() => _portal.hide());
                                drawCtrl.clearDrawings(includeLocked: true);
                              },
                            ),
                          if (indCtrl != null ||
                              widget.onClearIndicators != null)
                            _TrashMenuItem(
                              key: const ValueKey<String>(
                                'trash_remove_indicators',
                              ),
                              label: 'Remove indicators ($indicatorCount)',
                              enabled: indicatorCount > 0,
                              foregroundColor: widget.foregroundColor,
                              accentColor: widget.activeColor,
                              onTap: () {
                                setState(() => _portal.hide());
                                _clearIndicators();
                              },
                            ),
                          if (tradeCtrl != null ||
                              widget.onClearTradesAndAlerts != null)
                            _TrashMenuItem(
                              key: const ValueKey<String>(
                                'trash_remove_trades',
                              ),
                              label: 'Remove orders & alerts ($tradeCount)',
                              enabled: tradeCount > 0,
                              foregroundColor: widget.foregroundColor,
                              accentColor: widget.activeColor,
                              onTap: () {
                                setState(() => _portal.hide());
                                _clearTradesAndAlerts();
                              },
                            ),
                          Container(
                            height: 1,
                            margin: const EdgeInsets.symmetric(
                              vertical: 4,
                              horizontal: 10,
                            ),
                            color: widget.borderColor,
                          ),
                          _TrashMenuItem(
                            key: const ValueKey<String>('trash_remove_all'),
                            label: tradeCount > 0
                                ? 'Remove all ($drawingCount/$indicatorCount/$tradeCount)'
                                : 'Remove drawings & indicators',
                            enabled: hasAnyTarget,
                            foregroundColor: const Color(0xFFEF4444),
                            accentColor: const Color(0xFFEF4444),
                            onTap: () {
                              setState(() => _portal.hide());
                              _clearDrawingsUnlocked();
                              _clearIndicators();
                              _clearTradesAndAlerts();
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        child: button,
      ),
    );
  }
}

class _TrashMenuItem extends StatefulWidget {
  const _TrashMenuItem({
    super.key,
    required this.label,
    this.shortcut,
    required this.enabled,
    required this.foregroundColor,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final String? shortcut;
  final bool enabled;
  final Color foregroundColor;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  State<_TrashMenuItem> createState() => _TrashMenuItemState();
}

class _TrashMenuItemState extends State<_TrashMenuItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final textColor = widget.enabled
        ? widget.foregroundColor
        : widget.foregroundColor.withValues(alpha: 0.35);

    return MouseRegion(
      cursor: widget.enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? widget.onTap : null,
        child: Container(
          color: (_hovered && widget.enabled)
              ? widget.accentColor.withValues(alpha: 0.12)
              : const Color(0x00000000),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  widget.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (widget.shortcut != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    widget.shortcut!,
                    style: TextStyle(
                      color: widget.foregroundColor.withValues(alpha: 0.45),
                      fontSize: 10,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolbarGlyphButton extends StatefulWidget {
  const _ToolbarGlyphButton({
    super.key,
    required this.semanticsLabel,
    required this.glyph,
    required this.active,
    this.enabled = true,
    this.dimmed = false,
    required this.activeColor,
    required this.foregroundColor,
    required this.onPressed,
  });

  final String semanticsLabel;
  final _ToolbarGlyph glyph;
  final bool active;
  final bool enabled;
  final bool dimmed;
  final Color activeColor;
  final Color foregroundColor;
  final VoidCallback onPressed;

  @override
  State<_ToolbarGlyphButton> createState() => _ToolbarGlyphButtonState();
}

class _ToolbarGlyphButtonState extends State<_ToolbarGlyphButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = (!widget.enabled || widget.dimmed)
        ? widget.foregroundColor.withValues(alpha: 0.35)
        : (widget.active ? widget.activeColor : widget.foregroundColor);

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticsLabel,
      child: MouseRegion(
        cursor: widget.enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.enabled ? widget.onPressed : null,
          child: Container(
            decoration: BoxDecoration(
              color: (_hovered && widget.enabled)
                  ? widget.foregroundColor.withValues(alpha: 0.08)
                  : const Color(0x00000000),
              borderRadius: BorderRadius.circular(6),
            ),
            padding: const EdgeInsets.all(7),
            child: SizedBox(
              width: 18,
              height: 18,
              child: CustomPaint(
                painter: _GlyphPainter(glyph: widget.glyph, color: color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter({required this.glyph, required this.color});

  final _ToolbarGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    switch (glyph) {
      case _ToolbarGlyph.cursor:
        final path = Path()
          ..moveTo(w * 0.2, h * 0.15)
          ..lineTo(w * 0.2, h * 0.8)
          ..lineTo(w * 0.45, h * 0.62)
          ..lineTo(w * 0.72, h * 0.82)
          ..lineTo(w * 0.55, h * 0.5)
          ..lineTo(w * 0.82, h * 0.45)
          ..close();
        canvas.drawPath(path, p);
      case _ToolbarGlyph.trendline:
        canvas.drawLine(
          Offset(w * 0.15, h * 0.8),
          Offset(w * 0.85, h * 0.2),
          p,
        );
        canvas.drawCircle(Offset(w * 0.15, h * 0.8), 2, p);
        canvas.drawCircle(Offset(w * 0.85, h * 0.2), 2, p);
      case _ToolbarGlyph.fib:
        canvas.drawLine(
          Offset(w * 0.1, h * 0.22),
          Offset(w * 0.9, h * 0.22),
          p,
        );
        canvas.drawLine(Offset(w * 0.1, h * 0.5), Offset(w * 0.9, h * 0.5), p);
        canvas.drawLine(
          Offset(w * 0.1, h * 0.78),
          Offset(w * 0.9, h * 0.78),
          p,
        );
      case _ToolbarGlyph.elliot:
        final path = Path()
          ..moveTo(w * 0.1, h * 0.75)
          ..lineTo(w * 0.35, h * 0.3)
          ..lineTo(w * 0.55, h * 0.65)
          ..lineTo(w * 0.9, h * 0.2);
        canvas.drawPath(path, p);
      case _ToolbarGlyph.shape:
        canvas.drawRect(
          Rect.fromLTWH(w * 0.18, h * 0.22, w * 0.64, h * 0.56),
          p,
        );
      case _ToolbarGlyph.text:
        canvas.drawLine(
          Offset(w * 0.2, h * 0.22),
          Offset(w * 0.8, h * 0.22),
          p,
        );
        canvas.drawLine(
          Offset(w * 0.5, h * 0.22),
          Offset(w * 0.5, h * 0.82),
          p,
        );
      case _ToolbarGlyph.measure:
        canvas.drawLine(
          Offset(w * 0.15, h * 0.5),
          Offset(w * 0.85, h * 0.5),
          p,
        );
        canvas.drawLine(
          Offset(w * 0.15, h * 0.3),
          Offset(w * 0.15, h * 0.7),
          p,
        );
        canvas.drawLine(
          Offset(w * 0.85, h * 0.3),
          Offset(w * 0.85, h * 0.7),
          p,
        );
      case _ToolbarGlyph.magnet:
        final path = Path()
          ..moveTo(w * 0.25, h * 0.25)
          ..lineTo(w * 0.25, h * 0.6)
          ..arcToPoint(
            Offset(w * 0.75, h * 0.6),
            radius: Radius.circular(w * 0.25),
            clockwise: false,
          )
          ..lineTo(w * 0.75, h * 0.25);
        canvas.drawPath(path, p);
      case _ToolbarGlyph.lock:
        canvas.drawRect(
          Rect.fromLTWH(w * 0.22, h * 0.45, w * 0.56, h * 0.4),
          p,
        );
        canvas.drawArc(
          Rect.fromLTWH(w * 0.3, h * 0.15, w * 0.4, h * 0.45),
          3.14159,
          3.14159,
          false,
          p,
        );
      case _ToolbarGlyph.eye:
        final path = Path()
          ..moveTo(w * 0.1, h * 0.5)
          ..quadraticBezierTo(w * 0.5, h * 0.15, w * 0.9, h * 0.5)
          ..quadraticBezierTo(w * 0.5, h * 0.85, w * 0.1, h * 0.5);
        canvas.drawPath(path, p);
        canvas.drawCircle(Offset(w * 0.5, h * 0.5), 2.2, p);
      case _ToolbarGlyph.stayInTool:
        // Infinite / pin loop glyph for "Keep drawing" mode
        canvas.drawLine(Offset(w * 0.2, h * 0.5), Offset(w * 0.8, h * 0.5), p);
        canvas.drawCircle(Offset(w * 0.3, h * 0.5), w * 0.16, p);
        canvas.drawCircle(Offset(w * 0.7, h * 0.5), w * 0.16, p);
      case _ToolbarGlyph.undo:
        final path = Path()
          ..moveTo(w * 0.25, h * 0.4)
          ..lineTo(w * 0.75, h * 0.4)
          ..arcToPoint(
            Offset(w * 0.75, h * 0.78),
            radius: Radius.circular(h * 0.19),
          )
          ..lineTo(w * 0.4, h * 0.78);
        canvas.drawPath(path, p);
        canvas.drawLine(
          Offset(w * 0.25, h * 0.4),
          Offset(w * 0.4, h * 0.25),
          p,
        );
        canvas.drawLine(
          Offset(w * 0.25, h * 0.4),
          Offset(w * 0.4, h * 0.55),
          p,
        );
      case _ToolbarGlyph.redo:
        final path = Path()
          ..moveTo(w * 0.75, h * 0.4)
          ..lineTo(w * 0.25, h * 0.4)
          ..arcToPoint(
            Offset(w * 0.25, h * 0.78),
            radius: Radius.circular(h * 0.19),
            clockwise: false,
          )
          ..lineTo(w * 0.6, h * 0.78);
        canvas.drawPath(path, p);
        canvas.drawLine(
          Offset(w * 0.75, h * 0.4),
          Offset(w * 0.6, h * 0.25),
          p,
        );
        canvas.drawLine(
          Offset(w * 0.75, h * 0.4),
          Offset(w * 0.6, h * 0.55),
          p,
        );
      case _ToolbarGlyph.trash:
        canvas.drawLine(
          Offset(w * 0.38, h * 0.2),
          Offset(w * 0.62, h * 0.2),
          p,
        );
        canvas.drawLine(
          Offset(w * 0.18, h * 0.3),
          Offset(w * 0.82, h * 0.3),
          p,
        );
        canvas.drawRect(
          Rect.fromLTWH(w * 0.27, h * 0.3, w * 0.46, h * 0.54),
          p,
        );
        canvas.drawLine(
          Offset(w * 0.42, h * 0.44),
          Offset(w * 0.42, h * 0.72),
          p,
        );
        canvas.drawLine(
          Offset(w * 0.58, h * 0.44),
          Offset(w * 0.58, h * 0.72),
          p,
        );
      case _ToolbarGlyph.star:
        final star = Path()
          ..moveTo(w * 0.5, h * 0.14)
          ..lineTo(w * 0.61, h * 0.38)
          ..lineTo(w * 0.88, h * 0.42)
          ..lineTo(w * 0.68, h * 0.6)
          ..lineTo(w * 0.73, h * 0.86)
          ..lineTo(w * 0.5, h * 0.73)
          ..lineTo(w * 0.27, h * 0.86)
          ..lineTo(w * 0.32, h * 0.6)
          ..lineTo(w * 0.12, h * 0.42)
          ..lineTo(w * 0.39, h * 0.38)
          ..close();
        canvas.drawPath(star, p);
    }
  }

  @override
  bool shouldRepaint(covariant _GlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}

class _ToolbarDivider extends StatelessWidget {
  const _ToolbarDivider({required this.axis, required this.color});

  final Axis axis;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: axis == Axis.vertical ? 20 : 1,
      height: axis == Axis.vertical ? 1 : 20,
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      color: color,
    );
  }
}
