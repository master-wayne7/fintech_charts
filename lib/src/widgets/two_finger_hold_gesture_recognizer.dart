import 'dart:async';
import 'dart:ui' show VoidCallback;

import 'package:flutter/gestures.dart';

/// Callback details for a two-finger hold gesture.
class TwoFingerHoldDetails {
  /// Creates [TwoFingerHoldDetails].
  const TwoFingerHoldDetails({
    required this.globalPosition,
    required this.localPosition,
  });

  /// Midpoint between the two active pointers in global coordinates.
  final Offset globalPosition;

  /// Midpoint between the two active pointers in local coordinates.
  final Offset localPosition;
}

/// Custom [OneSequenceGestureRecognizer] that triggers when two pointers remain
/// down and stationary within [moveSlop] for [holdDuration].
///
/// Used on touch devices to enter crosshair tracking mode cleanly without
/// competing with single-finger panning or two-finger pinch zooming.
class TwoFingerHoldGestureRecognizer extends OneSequenceGestureRecognizer {
  /// Creates a [TwoFingerHoldGestureRecognizer].
  TwoFingerHoldGestureRecognizer({
    this.holdDuration = const Duration(milliseconds: 250),
    this.moveSlop = kTouchSlop,
    super.debugOwner,
    super.supportedDevices,
  });

  /// Duration two pointers must remain within [moveSlop] to activate.
  final Duration holdDuration;

  /// Maximum pointer travel allowed before the hold timer is cancelled.
  final double moveSlop;

  /// Called once [holdDuration] elapses with two stationary pointers.
  void Function(TwoFingerHoldDetails details)? onHoldStart;

  /// Called as pointers move after the hold has been accepted.
  void Function(TwoFingerHoldDetails details)? onHoldUpdate;

  /// Called when fewer than two pointers remain or gesture is cancelled.
  VoidCallback? onHoldEnd;

  final Map<int, Offset> _initialGlobal = <int, Offset>{};
  final Map<int, Offset> _currentGlobal = <int, Offset>{};
  final Map<int, Offset> _currentLocal = <int, Offset>{};

  Timer? _timer;
  bool _accepted = false;
  bool _rejected = false;

  @override
  String get debugDescription => 'two-finger hold';

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _initialGlobal[event.pointer] = event.position;
    _currentGlobal[event.pointer] = event.position;
    _currentLocal[event.pointer] = event.localPosition;

    if (_initialGlobal.length == 2 && !_accepted && !_rejected) {
      _startHoldTimer();
    } else if (_initialGlobal.length > 2 && !_accepted) {
      _rejectAll();
    }
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      _currentGlobal[event.pointer] = event.position;
      _currentLocal[event.pointer] = event.localPosition;

      if (_accepted) {
        if (_currentGlobal.length >= 2) {
          onHoldUpdate?.call(_midpointDetails());
        }
      } else if (!_rejected) {
        final origin = _initialGlobal[event.pointer];
        if (origin != null && (event.position - origin).distance > moveSlop) {
          _rejectAll();
        }
      }
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _removePointer(event.pointer);
      if (!_accepted) {
        resolvePointer(event.pointer, GestureDisposition.rejected);
      }
      stopTrackingPointer(event.pointer);
      if (_accepted && _currentGlobal.length < 2) {
        _endHold();
      }
    }
  }

  @override
  void acceptGesture(int pointer) {
    // Acceptance is resolved when the hold timer fires.
  }

  @override
  void rejectGesture(int pointer) {
    _removePointer(pointer);
    stopTrackingPointer(pointer);
    _cancelTimer();
    if (_accepted) {
      _endHold();
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _cancelTimer();
    if (_accepted) {
      _endHold();
    } else {
      resolve(GestureDisposition.rejected);
    }
    _rejected = false;
  }

  @override
  void dispose() {
    _cancelTimer();
    super.dispose();
  }

  void _startHoldTimer() {
    _cancelTimer();
    _timer = Timer(holdDuration, () {
      if (_currentGlobal.length != 2 || _rejected) return;
      _accepted = true;
      resolve(GestureDisposition.accepted);
      onHoldStart?.call(_midpointDetails());
    });
  }

  void _rejectAll() {
    _cancelTimer();
    _rejected = true;
    resolve(GestureDisposition.rejected);
  }

  void _endHold() {
    if (!_accepted) return;
    _accepted = false;
    onHoldEnd?.call();
  }

  void _removePointer(int pointer) {
    _initialGlobal.remove(pointer);
    _currentGlobal.remove(pointer);
    _currentLocal.remove(pointer);
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  TwoFingerHoldDetails _midpointDetails() {
    final globals = _currentGlobal.values.take(2).toList(growable: false);
    final locals = _currentLocal.values.take(2).toList(growable: false);
    final gMid = (globals[0] + globals[1]) * 0.5;
    final lMid = (locals[0] + locals[1]) * 0.5;
    return TwoFingerHoldDetails(globalPosition: gMid, localPosition: lMid);
  }
}
