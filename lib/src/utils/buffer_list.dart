import 'dart:collection';

/// Fixed-capacity or bounded ring buffer list optimized for time-series data.
///
/// Unlike a standard growable [List], [BufferList] avoids repeated heap
/// reallocations under live tick streams by maintaining a pre-allocated ring
/// array. When [growable] is false and the buffer is at [capacity], appending an
/// item either drops the oldest element (when [overwriteOldest] is true) or
/// throws a [StateError].
class BufferList<T> extends ListBase<T> {
  /// Creates a [BufferList] with the given [capacity].
  ///
  /// When [overwriteOldest] is true (the default), appending past [capacity]
  /// overwrites the oldest entry in O(1) time. When false, exceeding
  /// [capacity] throws a [StateError] unless [growable] is true.
  BufferList({
    int capacity = 4096,
    this.overwriteOldest = true,
    this.growable = false,
  }) : assert(capacity > 0, 'capacity must be positive'),
       _buffer = List<T?>.filled(capacity, null, growable: false);

  /// Creates a [BufferList] initialized from [items].
  factory BufferList.from(
    Iterable<T> items, {
    int? capacity,
    bool overwriteOldest = true,
    bool growable = false,
  }) {
    final list = items is List<T> ? items : items.toList(growable: false);
    final effectiveCapacity = capacity ?? (list.isEmpty ? 64 : list.length);
    final result = BufferList<T>(
      capacity: effectiveCapacity < list.length
          ? list.length
          : effectiveCapacity,
      overwriteOldest: overwriteOldest,
      growable: growable,
    );
    result.addAll(list);
    return result;
  }

  List<T?> _buffer;
  int _head = 0;
  int _length = 0;

  /// Whether appending when full overwrites the oldest element.
  final bool overwriteOldest;

  /// Whether the internal backing storage can double on overflow when
  /// [overwriteOldest] is false.
  final bool growable;

  /// Maximum number of elements held before wrapping or growing.
  int get capacity => _buffer.length;

  @override
  int get length => _length;

  @override
  set length(int newLength) {
    if (newLength < 0 || newLength > _length) {
      throw RangeError.range(newLength, 0, _length, 'newLength');
    }
    while (_length > newLength) {
      _length--;
      _buffer[(_head + _length) % _buffer.length] = null;
    }
  }

  /// Whether the buffer currently contains zero items.
  @override
  bool get isEmpty => _length == 0;

  /// Whether the buffer currently contains at least one item.
  @override
  bool get isNotEmpty => _length > 0;

  @override
  T operator [](int index) {
    RangeError.checkValidIndex(index, this, 'index', _length);
    return _buffer[(_head + index) % _buffer.length] as T;
  }

  @override
  void operator []=(int index, T value) {
    RangeError.checkValidIndex(index, this, 'index', _length);
    _buffer[(_head + index) % _buffer.length] = value;
  }

  @override
  void add(T element) {
    if (_length == _buffer.length) {
      if (overwriteOldest) {
        _buffer[_head] = element;
        _head = (_head + 1) % _buffer.length;
        return;
      }
      if (growable) {
        _grow(_buffer.length * 2);
      } else {
        throw StateError('Cannot grow BufferList beyond capacity $_length');
      }
    }
    _buffer[(_head + _length) % _buffer.length] = element;
    _length++;
  }

  @override
  void addAll(Iterable<T> iterable) {
    for (final item in iterable) {
      add(item);
    }
  }

  /// Prepends [items] in order before the current oldest element (used when
  /// paging older historical candles).
  ///
  /// If the combined length exceeds [capacity] and [growable] is true, capacity
  /// expands automatically; if [overwriteOldest] is true and [growable] is false,
  /// older elements beyond [capacity] are trimmed from the front.
  void prependAll(Iterable<T> items) {
    final incoming = items is List<T> ? items : items.toList(growable: false);
    if (incoming.isEmpty) return;

    final needed = incoming.length + _length;
    if (needed > _buffer.length && growable) {
      var nextCap = _buffer.length;
      while (nextCap < needed) {
        nextCap *= 2;
      }
      _grow(nextCap);
    }

    if (needed > _buffer.length && !overwriteOldest) {
      throw StateError(
        'Cannot grow BufferList beyond capacity ${_buffer.length}',
      );
    }

    // Rebuild sequentially into a clean ring layout when prepending batches.
    final cap = _buffer.length;
    final combined = <T>[...incoming, ...this];
    final start = combined.length > cap ? combined.length - cap : 0;
    final keptCount = combined.length - start;
    for (var i = 0; i < cap; i++) {
      _buffer[i] = i < keptCount ? combined[start + i] : null;
    }
    _head = 0;
    _length = keptCount;
  }

  /// Replaces the last element if non-empty, or appends if empty.
  void replaceLastOrAdd(T element) {
    if (_length == 0) {
      add(element);
    } else {
      this[_length - 1] = element;
    }
  }

  @override
  void clear() {
    for (var i = 0; i < _buffer.length; i++) {
      _buffer[i] = null;
    }
    _head = 0;
    _length = 0;
  }

  /// Binary search returning the smallest index `i` in `[0, length]` such that
  /// `compare(this[i]) >= 0`, assuming the buffer is sorted ascending.
  int lowerBound(int Function(T element) compare) {
    var low = 0;
    var high = _length;
    while (low < high) {
      final mid = low + ((high - low) >> 1);
      if (compare(this[mid]) < 0) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  void _grow(int newCapacity) {
    final next = List<T?>.filled(newCapacity, null, growable: false);
    for (var i = 0; i < _length; i++) {
      next[i] = this[i];
    }
    _buffer = next;
    _head = 0;
  }
}
