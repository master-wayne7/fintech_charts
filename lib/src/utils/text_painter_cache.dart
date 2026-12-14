import 'dart:collection';

import 'package:flutter/painting.dart';

class _TextCacheKey {
  const _TextCacheKey({
    required this.text,
    required this.style,
    required this.textAlign,
    required this.maxWidth,
  });

  final String text;
  final TextStyle style;
  final TextAlign textAlign;
  final double maxWidth;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is _TextCacheKey &&
            other.text == text &&
            other.style == style &&
            other.textAlign == textAlign &&
            other.maxWidth == maxWidth);
  }

  @override
  int get hashCode => Object.hash(text, style, textAlign, maxWidth);
}

/// Bounded LRU cache of laid-out [TextPainter] instances for high-frequency
/// axis ticks, LTP badges, and crosshair pills.
class ChartTextPainterCache {
  /// Creates a cache holding at most [maxEntries] laid-out [TextPainter]s.
  ChartTextPainterCache({this.maxEntries = 256})
      : assert(maxEntries > 0, 'maxEntries must be positive');

  /// Maximum number of cached [TextPainter] entries.
  final int maxEntries;

  final LinkedHashMap<_TextCacheKey, TextPainter> _cache =
      LinkedHashMap<_TextCacheKey, TextPainter>();

  /// Number of entries currently cached.
  int get length => _cache.length;

  /// Returns a laid-out [TextPainter] for [text] and [style], reusing a cached
  /// instance when available.
  TextPainter obtain(
    String text,
    TextStyle style, {
    TextAlign textAlign = TextAlign.left,
    double maxWidth = double.infinity,
  }) {
    final key = _TextCacheKey(
      text: text,
      style: style,
      textAlign: textAlign,
      maxWidth: maxWidth,
    );

    final existing = _cache.remove(key);
    if (existing != null) {
      // Re-insert at the tail to maintain LRU ordering.
      _cache[key] = existing;
      return existing;
    }

    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: textAlign,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);

    if (_cache.length >= maxEntries) {
      final oldestKey = _cache.keys.first;
      _cache.remove(oldestKey)?.dispose();
    }
    _cache[key] = painter;
    return painter;
  }

  /// Disposes all cached [TextPainter]s and clears the cache.
  void clear() {
    for (final painter in _cache.values) {
      painter.dispose();
    }
    _cache.clear();
  }
}
