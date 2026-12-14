import 'dart:ui';

import '../core/chart_coordinates.dart';
import 'drawing_types.dart';

/// Immutable anchor point stored in chart domain coordinates (UTC timestamp +
/// price) so drawings stay locked to candles across pan, zoom, and resizing.
class DrawingAnchorPoint {
  /// Creates a [DrawingAnchorPoint].
  const DrawingAnchorPoint({
    required this.timestampMs,
    required this.price,
    this.label,
  });

  /// Deserializes a [DrawingAnchorPoint] from JSON.
  factory DrawingAnchorPoint.fromJson(Map<String, dynamic> json) {
    return DrawingAnchorPoint(
      timestampMs: (json['timestampMs'] as num).toInt(),
      price: (json['price'] as num).toDouble(),
      label: json['label'] as String?,
    );
  }

  /// UTC timestamp in milliseconds.
  final int timestampMs;

  /// Price value on the Y axis.
  final double price;

  /// Optional semantic tag (e.g. `'entry'`, `'target'`, `'stop'`, `'1'`).
  final String? label;

  /// Checks whether two anchors represent the same domain coordinate.
  bool isIdentity(DrawingAnchorPoint other) =>
      timestampMs == other.timestampMs && (price - other.price).abs() < 1e-9;

  /// Returns a copy with overridden fields.
  DrawingAnchorPoint copyWith({
    int? timestampMs,
    double? price,
    String? label,
  }) {
    return DrawingAnchorPoint(
      timestampMs: timestampMs ?? this.timestampMs,
      price: price ?? this.price,
      label: label ?? this.label,
    );
  }

  /// Serializes to JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'timestampMs': timestampMs,
        'price': price,
        if (label != null) 'label': label,
      };

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DrawingAnchorPoint &&
            other.timestampMs == timestampMs &&
            other.price == price &&
            other.label == label);
  }

  @override
  int get hashCode => Object.hash(timestampMs, price, label);
}

/// Converts between domain [DrawingAnchorPoint]s and screen-space [Offset]s
/// using a bound [ChartCoordinateMapper].
abstract final class DrawingBarCoordinates {
  /// Resolves a domain [anchor] into screen coordinates.
  static Offset toScreenOffset(
    DrawingAnchorPoint anchor,
    ChartCoordinateMapper mapper,
  ) {
    final x = mapper.xOffsetByTime(anchor.timestampMs);
    final y = mapper.viewport.yForPrice(anchor.price);
    return Offset(x, y);
  }

  /// Resolves all [anchors] to screen [Offset]s.
  static List<Offset> toScreenOffsets(
    List<DrawingAnchorPoint> anchors,
    ChartCoordinateMapper mapper,
  ) {
    return List<Offset>.generate(
      anchors.length,
      (i) => toScreenOffset(anchors[i], mapper),
      growable: false,
    );
  }

  /// Converts a screen [offset] into a domain [DrawingAnchorPoint].
  static DrawingAnchorPoint fromScreenOffset(
    Offset offset,
    ChartCoordinateMapper mapper, {
    String? label,
  }) {
    return DrawingAnchorPoint(
      timestampMs: mapper.timeByXOffset(offset.dx),
      price: mapper.viewport.priceForY(offset.dy),
      label: label,
    );
  }
}

/// Complete serializable state of a chart drawing instance.
class ChartDrawingData {
  /// Creates a [ChartDrawingData].
  const ChartDrawingData({
    required this.id,
    required this.type,
    required this.anchors,
    this.style = const DrawingStyle(),
    this.text = '',
    this.locked = false,
    this.isHidden = false,
    this.zIndex = 0,
    this.properties = const <String, dynamic>{},
  });

  /// Deserializes a [ChartDrawingData] from JSON.
  factory ChartDrawingData.fromJson(Map<String, dynamic> json) {
    final rawAnchors = (json['anchors'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    return ChartDrawingData(
      id: json['id'] as String,
      type: DrawingType.values.byName(json['type'] as String),
      anchors: rawAnchors
          .map(DrawingAnchorPoint.fromJson)
          .toList(growable: false),
      style: json['style'] is Map<String, dynamic>
          ? DrawingStyle.fromJson(json['style'] as Map<String, dynamic>)
          : const DrawingStyle(),
      text: json['text'] as String? ?? '',
      locked: json['locked'] as bool? ?? false,
      isHidden: json['isHidden'] as bool? ?? false,
      zIndex: (json['zIndex'] as num?)?.toInt() ?? 0,
      properties: Map<String, dynamic>.unmodifiable(
        (json['properties'] as Map<String, dynamic>?) ??
            const <String, dynamic>{},
      ),
    );
  }

  /// Unique drawing identifier.
  final String id;

  /// Drawing tool kind.
  final DrawingType type;

  /// Ordered domain anchor points defining the drawing geometry.
  final List<DrawingAnchorPoint> anchors;

  /// Visual stroke, fill, and text styling.
  final DrawingStyle style;

  /// Optional inline annotation text.
  final String text;

  /// Whether interactive selection/editing is locked.
  final bool locked;

  /// Whether rendering is temporarily hidden.
  final bool isHidden;

  /// Paint and hit-test stacking order (higher paints on top).
  final int zIndex;

  /// Tool-specific settings (e.g. `extendLeft`, `extendRight`, `fibLevels`,
  /// `vwapSource`, `degree`).
  final Map<String, dynamic> properties;

  /// Earliest timestamp among [anchors], or `null` when empty.
  int? get earliestTimestampMs {
    if (anchors.isEmpty) return null;
    var minTs = anchors.first.timestampMs;
    for (var i = 1; i < anchors.length; i++) {
      if (anchors[i].timestampMs < minTs) {
        minTs = anchors[i].timestampMs;
      }
    }
    return minTs;
  }

  /// Returns a copy with overridden fields.
  ChartDrawingData copyWith({
    String? id,
    DrawingType? type,
    List<DrawingAnchorPoint>? anchors,
    DrawingStyle? style,
    String? text,
    bool? locked,
    bool? isHidden,
    int? zIndex,
    Map<String, dynamic>? properties,
  }) {
    return ChartDrawingData(
      id: id ?? this.id,
      type: type ?? this.type,
      anchors: anchors ?? this.anchors,
      style: style ?? this.style,
      text: text ?? this.text,
      locked: locked ?? this.locked,
      isHidden: isHidden ?? this.isHidden,
      zIndex: zIndex ?? this.zIndex,
      properties: properties ?? this.properties,
    );
  }

  /// Serializes this drawing to a JSON-compatible map.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'type': type.name,
        'anchors': anchors.map((a) => a.toJson()).toList(growable: false),
        'style': style.toJson(),
        'text': text,
        'locked': locked,
        'isHidden': isHidden,
        'zIndex': zIndex,
        'properties': properties,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ChartDrawingData) return false;
    if (other.id != id ||
        other.type != type ||
        other.style != style ||
        other.text != text ||
        other.locked != locked ||
        other.isHidden != isHidden ||
        other.zIndex != zIndex ||
        other.anchors.length != anchors.length ||
        other.properties.length != properties.length) {
      return false;
    }
    for (var i = 0; i < anchors.length; i++) {
      if (other.anchors[i] != anchors[i]) return false;
    }
    for (final entry in properties.entries) {
      if (other.properties[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        id,
        type,
        Object.hashAll(anchors),
        style,
        text,
        locked,
        isHidden,
        zIndex,
      );
}

/// Reusable saved style/parameter preset for a [DrawingType].
class DrawingTemplate {
  /// Creates a [DrawingTemplate].
  const DrawingTemplate({
    required this.id,
    required this.name,
    required this.type,
    required this.style,
    this.properties = const <String, dynamic>{},
  });

  /// Deserializes a [DrawingTemplate] from JSON.
  factory DrawingTemplate.fromJson(Map<String, dynamic> json) {
    return DrawingTemplate(
      id: json['id'] as String,
      name: json['name'] as String,
      type: DrawingType.values.byName(json['type'] as String),
      style: DrawingStyle.fromJson(json['style'] as Map<String, dynamic>),
      properties: Map<String, dynamic>.unmodifiable(
        (json['properties'] as Map<String, dynamic>?) ??
            const <String, dynamic>{},
      ),
    );
  }

  /// Template identifier.
  final String id;

  /// User-facing template name.
  final String name;

  /// Drawing tool this template applies to.
  final DrawingType type;

  /// Saved visual styling.
  final DrawingStyle style;

  /// Saved tool-specific defaults.
  final Map<String, dynamic> properties;

  /// Serializes to JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'type': type.name,
        'style': style.toJson(),
        'properties': properties,
      };
}

/// Persistence interface for drawings and drawing templates (e.g. keyed by
/// instrument symbol or chart workspace).
abstract interface class DrawingsStoreService {
  /// Loads saved drawings for [scopeKey].
  Future<List<ChartDrawingData>> loadDrawings(String scopeKey);

  /// Saves all [drawings] for [scopeKey].
  Future<void> saveDrawings(String scopeKey, List<ChartDrawingData> drawings);

  /// Loads saved templates for [type].
  Future<List<DrawingTemplate>> loadTemplates(DrawingType type);

  /// Saves or overwrites a [template].
  Future<void> saveTemplate(DrawingTemplate template);

  /// Deletes a template by [templateId].
  Future<void> deleteTemplate(DrawingType type, String templateId);
}

/// Default in-memory implementation of [DrawingsStoreService].
class InMemoryDrawingsStoreService implements DrawingsStoreService {
  final Map<String, List<ChartDrawingData>> _drawings =
      <String, List<ChartDrawingData>>{};
  final Map<DrawingType, List<DrawingTemplate>> _templates =
      <DrawingType, List<DrawingTemplate>>{};

  @override
  Future<List<ChartDrawingData>> loadDrawings(String scopeKey) async {
    return List<ChartDrawingData>.unmodifiable(
      _drawings[scopeKey] ?? const <ChartDrawingData>[],
    );
  }

  @override
  Future<void> saveDrawings(
    String scopeKey,
    List<ChartDrawingData> drawings,
  ) async {
    _drawings[scopeKey] = List<ChartDrawingData>.of(drawings);
  }

  @override
  Future<List<DrawingTemplate>> loadTemplates(DrawingType type) async {
    return List<DrawingTemplate>.unmodifiable(
      _templates[type] ?? const <DrawingTemplate>[],
    );
  }

  @override
  Future<void> saveTemplate(DrawingTemplate template) async {
    final list = _templates.putIfAbsent(
      template.type,
      () => <DrawingTemplate>[],
    );
    final idx = list.indexWhere((t) => t.id == template.id);
    if (idx >= 0) {
      list[idx] = template;
    } else {
      list.add(template);
    }
  }

  @override
  Future<void> deleteTemplate(DrawingType type, String templateId) async {
    _templates[type]?.removeWhere((t) => t.id == templateId);
  }
}
