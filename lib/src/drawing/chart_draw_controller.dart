import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../core/chart_coordinates.dart';
import '../utils/frame_safe_notifier.dart';
import 'drawing_hit_tester.dart';
import 'drawing_models.dart';
import 'drawing_types.dart';

/// Callback triggered when a drawing references timestamps earlier than the
/// earliest loaded candle so the host app can fetch older historical bars.
typedef VisibleDrawingPaginationCallback = void Function(
  int earliestRequiredTimestampMs,
);

/// Manages all persisted/interactive drawings on a chart, including selection,
/// hover, z-ordering, lock/hide toggles, undo/redo history, JSON serialization,
/// and pagination checks.
class ChartDrawController extends ChangeNotifier with FrameSafeNotifier {
  /// Creates a [ChartDrawController].
  ChartDrawController({
    List<ChartDrawingData> initialDrawings = const <ChartDrawingData>[],
    this.storeService,
    this.maxHistory = 100,
    this.onNeedHistoricalData,
  }) : assert(maxHistory > 0) {
    for (var i = 0; i < initialDrawings.length; i++) {
      _drawings.add(initialDrawings[i]);
      if (initialDrawings[i].zIndex >= _nextZIndex) {
        _nextZIndex = initialDrawings[i].zIndex + 1;
      }
    }
  }

  /// Optional persistence adapter.
  final DrawingsStoreService? storeService;

  /// Maximum undo snapshots retained.
  final int maxHistory;

  /// Optional callback invoked when drawings predate loaded candle history.
  VisibleDrawingPaginationCallback? onNeedHistoricalData;

  final List<ChartDrawingData> _drawings = <ChartDrawingData>[];
  final List<List<ChartDrawingData>> _undoStack = <List<ChartDrawingData>>[];
  final List<List<ChartDrawingData>> _redoStack = <List<ChartDrawingData>>[];

  int _nextZIndex = 1;
  int _idCounter = 1;
  String? _selectedDrawingId;
  String? _hoveredDrawingId;
  bool _lockAll = false;
  bool _hideAll = false;
  bool _inEditTransaction = false;
  bool _transactionSnapshotRecorded = false;
  int? _lastRequestedPaginationTs;
  List<ChartDrawingData>? _sortedCache;

  /// Unmodifiable list of drawings ordered by [ChartDrawingData.zIndex].
  ///
  /// Cached across frames until a drawing mutation occurs so hover/pan/zoom
  /// paint passes never re-sort or allocate.
  List<ChartDrawingData> get drawings {
    final cached = _sortedCache;
    if (cached != null) return cached;
    final copy = List<ChartDrawingData>.of(_drawings)
      ..sort((a, b) => a.zIndex.compareTo(b.zIndex));
    return _sortedCache = List<ChartDrawingData>.unmodifiable(copy);
  }

  /// Number of drawings currently managed.
  int get length => _drawings.length;

  /// Currently selected drawing ID, or `null`.
  String? get selectedDrawingId => _selectedDrawingId;

  /// Currently hovered drawing ID, or `null`.
  String? get hoveredDrawingId => _hoveredDrawingId;

  /// Currently selected [ChartDrawingData], or `null`.
  ChartDrawingData? get selectedDrawing =>
      _selectedDrawingId == null ? null : findById(_selectedDrawingId!);

  /// Whether all drawings are globally locked.
  bool get lockAll => _lockAll;

  /// Whether all drawings are globally hidden.
  bool get hideAll => _hideAll;

  /// Number of individually locked drawings.
  int get lockedDrawingCount => _drawings.where((d) => d.locked).length;

  /// Whether [undo] is currently available.
  bool get canUndo => _undoStack.isNotEmpty;

  /// Whether [redo] is currently available.
  bool get canRedo => _redoStack.isNotEmpty;

  /// Generates a unique drawing ID.
  String generateId([DrawingType? type]) {
    final prefix = type?.name ?? 'drawing';
    return '${prefix}_${_idCounter++}_${DateTime.now().microsecondsSinceEpoch}';
  }

  /// Returns the drawing matching [id], or `null`.
  ChartDrawingData? findById(String id) {
    for (final d in _drawings) {
      if (d.id == id) return d;
    }
    return null;
  }

  /// Adds [drawing] (assigning next `zIndex` if `zIndex == 0`) and selects it
  /// unless [select] is false.
  ChartDrawingData addDrawing(
    ChartDrawingData drawing, {
    bool select = true,
    bool recordHistory = true,
  }) {
    if (recordHistory) _pushUndoSnapshot();
    final effective = drawing.zIndex == 0
        ? drawing.copyWith(zIndex: _nextZIndex++)
        : drawing;
    if (effective.zIndex >= _nextZIndex) {
      _nextZIndex = effective.zIndex + 1;
    }
    _drawings.add(effective);
    _sortedCache = null;
    if (select) {
      _selectedDrawingId = effective.id;
    }
    notifyListenersFrameSafe();
    return effective;
  }

  /// Updates an existing drawing by ID.
  void updateDrawing(
    ChartDrawingData updated, {
    bool recordHistory = true,
  }) {
    final idx = _drawings.indexWhere((d) => d.id == updated.id);
    if (idx < 0) return;
    if (_drawings[idx] == updated) return;
    if (recordHistory) {
      _pushUndoSnapshot();
      _inEditTransaction = false;
      _transactionSnapshotRecorded = false;
    } else if (_inEditTransaction && !_transactionSnapshotRecorded) {
      // Capture the pre-drag snapshot once on the first real mutation so a
      // zero-movement click or magnet no-op never pollutes undo or wipes redo.
      _pushUndoSnapshot();
      _transactionSnapshotRecorded = true;
    }
    _drawings[idx] = updated;
    _sortedCache = null;
    notifyListenersFrameSafe();
  }

  /// Begins a continuous drag/edit batch so the pre-edit state is pushed
  /// once upon the first actual modification during the batch.
  void beginEditTransaction() {
    _inEditTransaction = true;
    _transactionSnapshotRecorded = false;
  }

  /// Ends the active continuous drag/edit batch.
  void endEditTransaction() {
    _inEditTransaction = false;
    _transactionSnapshotRecorded = false;
  }

  /// Removes drawing with [id].
  void removeDrawing(String id, {bool recordHistory = true}) {
    final idx = _drawings.indexWhere((d) => d.id == id);
    if (idx < 0) return;
    if (recordHistory) _pushUndoSnapshot();
    _drawings.removeAt(idx);
    _sortedCache = null;
    if (_selectedDrawingId == id) _selectedDrawingId = null;
    if (_hoveredDrawingId == id) _hoveredDrawingId = null;
    notifyListenersFrameSafe();
  }

  /// Duplicates [id] with a slight price/time offset or identical anchors.
  ChartDrawingData? duplicateDrawing(String id) {
    final source = findById(id);
    if (source == null) return null;
    final cloned = source.copyWith(
      id: generateId(source.type),
      zIndex: 0,
      locked: false,
    );
    return addDrawing(cloned);
  }

  /// Clears drawings, optionally preserving locked drawings unless
  /// [includeLocked] is true.
  int clearDrawings({bool includeLocked = false, bool recordHistory = true}) {
    final toRemove = _drawings
        .where((d) => includeLocked || !d.locked)
        .map((d) => d.id)
        .toSet();
    if (toRemove.isEmpty) return 0;
    if (recordHistory) _pushUndoSnapshot();
    _drawings.removeWhere((d) => toRemove.contains(d.id));
    _sortedCache = null;
    if (_selectedDrawingId != null && toRemove.contains(_selectedDrawingId)) {
      _selectedDrawingId = null;
    }
    if (_hoveredDrawingId != null && toRemove.contains(_hoveredDrawingId)) {
      _hoveredDrawingId = null;
    }
    notifyListenersFrameSafe();
    return toRemove.length;
  }

  /// Clears all recorded undo and redo history snapshots.
  void clearHistory() {
    if (_undoStack.isEmpty && _redoStack.isEmpty && !_inEditTransaction) {
      return;
    }
    _undoStack.clear();
    _redoStack.clear();
    _inEditTransaction = false;
    _transactionSnapshotRecorded = false;
    notifyListenersFrameSafe();
  }

  /// Moves drawing [id] above all other drawings.
  void bringToFront(String id) {
    final d = findById(id);
    if (d == null) return;
    updateDrawing(d.copyWith(zIndex: _nextZIndex++));
  }

  /// Moves drawing [id] behind all other drawings.
  void sendToBack(String id) {
    final d = findById(id);
    if (d == null) return;
    var minZ = 0;
    for (final item in _drawings) {
      if (item.zIndex < minZ) minZ = item.zIndex;
    }
    updateDrawing(d.copyWith(zIndex: minZ - 1));
  }

  /// Toggles lock state on drawing [id].
  void toggleLock(String id) {
    final d = findById(id);
    if (d == null) return;
    updateDrawing(d.copyWith(locked: !d.locked));
  }

  /// Toggles visibility on drawing [id].
  void toggleHide(String id) {
    final d = findById(id);
    if (d == null) return;
    updateDrawing(d.copyWith(isHidden: !d.isHidden));
  }

  /// Globally locks or unlocks all drawings.
  void setAllLocked(bool locked) {
    if (_lockAll == locked) return;
    _lockAll = locked;
    notifyListenersFrameSafe();
  }

  /// Globally hides or shows all drawings.
  void setAllHidden(bool hidden) {
    if (_hideAll == hidden) return;
    _hideAll = hidden;
    notifyListenersFrameSafe();
  }

  /// Sets [selectedDrawingId] (or clears selection when `null`).
  void selectDrawing(String? id) {
    if (_selectedDrawingId == id) return;
    _selectedDrawingId = id;
    notifyListenersFrameSafe();
  }

  /// Sets [hoveredDrawingId].
  void setHoveredDrawing(String? id) {
    if (_hoveredDrawingId == id) return;
    _hoveredDrawingId = id;
    notifyListenersFrameSafe();
  }

  /// Hit-tests drawings at [position] using [mapper].
  DrawingHitResult? hitTestAt(
    Offset position,
    ChartCoordinateMapper mapper, {
    PointerDeviceKind kind = PointerDeviceKind.touch,
    bool ignoreLocked = false,
  }) {
    if (_hideAll || _drawings.isEmpty) return null;
    return DrawingHitTester.hitTestAll(
      position: position,
      drawings: drawings,
      mapper: mapper,
      kind: kind,
      selectedDrawingId: _selectedDrawingId,
      ignoreLocked: ignoreLocked || _lockAll,
      assumeSortedAscending: true,
    );
  }

  /// Updates anchor at [anchorIndex] on drawing [id].
  void moveAnchor({
    required String id,
    required int anchorIndex,
    required DrawingAnchorPoint newAnchor,
    bool recordHistory = false,
  }) {
    final d = findById(id);
    if (d == null || d.locked || _lockAll) return;
    if (anchorIndex < 0 || anchorIndex >= d.anchors.length) return;
    final nextAnchors = List<DrawingAnchorPoint>.of(d.anchors);
    nextAnchors[anchorIndex] = newAnchor;
    updateDrawing(
      d.copyWith(anchors: List<DrawingAnchorPoint>.unmodifiable(nextAnchors)),
      recordHistory: recordHistory,
    );
  }

  /// Translates all anchors of [id] by `[deltaScreen]` using [mapper].
  void translateDrawingByScreenDelta({
    required String id,
    required Offset deltaScreen,
    required ChartCoordinateMapper mapper,
    bool recordHistory = false,
  }) {
    final d = findById(id);
    if (d == null || d.locked || _lockAll) return;
    final nextAnchors = <DrawingAnchorPoint>[];
    for (final anchor in d.anchors) {
      final oldScreen = DrawingBarCoordinates.toScreenOffset(anchor, mapper);
      nextAnchors.add(
        DrawingBarCoordinates.fromScreenOffset(
          oldScreen + deltaScreen,
          mapper,
          label: anchor.label,
        ),
      );
    }
    updateDrawing(
      d.copyWith(anchors: List<DrawingAnchorPoint>.unmodifiable(nextAnchors)),
      recordHistory: recordHistory,
    );
  }

  /// Reverts the last recorded edit/add/remove operation.
  bool undo() {
    if (_undoStack.isEmpty) return false;
    _inEditTransaction = false;
    _transactionSnapshotRecorded = false;
    _redoStack.add(List<ChartDrawingData>.of(_drawings));
    final prev = _undoStack.removeLast();
    _drawings
      ..clear()
      ..addAll(prev);
    _sortedCache = null;
    if (_selectedDrawingId != null && findById(_selectedDrawingId!) == null) {
      _selectedDrawingId = null;
    }
    if (_hoveredDrawingId != null && findById(_hoveredDrawingId!) == null) {
      _hoveredDrawingId = null;
    }
    notifyListenersFrameSafe();
    return true;
  }

  /// Re-applies the last undone operation.
  bool redo() {
    if (_redoStack.isEmpty) return false;
    _inEditTransaction = false;
    _transactionSnapshotRecorded = false;
    _undoStack.add(List<ChartDrawingData>.of(_drawings));
    final next = _redoStack.removeLast();
    _drawings
      ..clear()
      ..addAll(next);
    _sortedCache = null;
    if (_selectedDrawingId != null && findById(_selectedDrawingId!) == null) {
      _selectedDrawingId = null;
    }
    if (_hoveredDrawingId != null && findById(_hoveredDrawingId!) == null) {
      _hoveredDrawingId = null;
    }
    notifyListenersFrameSafe();
    return true;
  }

  /// Checks whether any visible drawing references timestamps earlier than
  /// `mapper.candles.first.timestampMs` and triggers [onNeedHistoricalData] once
  /// per earlier timestamp.
  void checkVisiblePagination(ChartCoordinateMapper mapper) {
    final callback = onNeedHistoricalData;
    if (callback == null || mapper.candles.isEmpty || _drawings.isEmpty) {
      return;
    }
    final earliestLoaded = mapper.candles.first.timestampMs;
    int? earliestNeeded;
    for (final d in _drawings) {
      if (d.isHidden) continue;
      final ts = d.earliestTimestampMs;
      if (ts != null && ts < earliestLoaded) {
        if (earliestNeeded == null || ts < earliestNeeded) {
          earliestNeeded = ts;
        }
      }
    }
    if (earliestNeeded != null &&
        (_lastRequestedPaginationTs == null ||
            earliestNeeded < _lastRequestedPaginationTs!)) {
      _lastRequestedPaginationTs = earliestNeeded;
      callback(earliestNeeded);
    }
  }

  /// Exports all drawings as a JSON string.
  String exportJson() {
    final list = drawings.map((d) => d.toJson()).toList(growable: false);
    return jsonEncode(list);
  }

  /// Replaces drawings from a JSON string exported by [exportJson].
  void importJson(String jsonStr) {
    final decoded = jsonDecode(jsonStr) as List<dynamic>;
    _pushUndoSnapshot();
    _drawings.clear();
    _sortedCache = null;
    _selectedDrawingId = null;
    _hoveredDrawingId = null;
    for (final item in decoded.cast<Map<String, dynamic>>()) {
      final d = ChartDrawingData.fromJson(item);
      _drawings.add(d);
      if (d.zIndex >= _nextZIndex) {
        _nextZIndex = d.zIndex + 1;
      }
    }
    notifyListenersFrameSafe();
  }

  /// Saves current drawings to [storeService] under [scopeKey].
  Future<void> saveToStore(String scopeKey) async {
    final store = storeService;
    if (store == null) return;
    await store.saveDrawings(scopeKey, drawings);
  }

  /// Loads drawings from [storeService] under [scopeKey].
  Future<void> loadFromStore(String scopeKey) async {
    final store = storeService;
    if (store == null) return;
    final loaded = await store.loadDrawings(scopeKey);
    _drawings
      ..clear()
      ..addAll(loaded);
    _sortedCache = null;
    _selectedDrawingId = null;
    _hoveredDrawingId = null;
    for (final d in loaded) {
      if (d.zIndex >= _nextZIndex) {
        _nextZIndex = d.zIndex + 1;
      }
    }
    notifyListenersFrameSafe();
  }

  void _pushUndoSnapshot() {
    _undoStack.add(List<ChartDrawingData>.of(_drawings));
    if (_undoStack.length > maxHistory) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }
}
