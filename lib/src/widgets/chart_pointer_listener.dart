import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Base normalized pointer event emitted by [ChartPointerListener].
sealed class ChartPointerEvent {
  /// Creates a [ChartPointerEvent].
  const ChartPointerEvent({
    required this.pointer,
    required this.kind,
    required this.localPosition,
    required this.position,
  });

  /// Pointer identifier.
  final int pointer;

  /// Input device kind (touch, mouse, trackpad, stylus).
  final PointerDeviceKind kind;

  /// Position in the chart widget's local coordinate space.
  final Offset localPosition;

  /// Global pointer position.
  final Offset position;
}

/// Pointer press event.
final class ChartPointerDownEvent extends ChartPointerEvent {
  /// Creates a [ChartPointerDownEvent].
  const ChartPointerDownEvent({
    required super.pointer,
    required super.kind,
    required super.localPosition,
    required super.position,
    required this.buttons,
  });

  /// Active mouse/stylus buttons bitmask.
  final int buttons;
}

/// Pointer movement event while pressed.
final class ChartPointerMoveEvent extends ChartPointerEvent {
  /// Creates a [ChartPointerMoveEvent].
  const ChartPointerMoveEvent({
    required super.pointer,
    required super.kind,
    required super.localPosition,
    required super.position,
    required this.delta,
  });

  /// Local delta since the previous pointer event.
  final Offset delta;
}

/// Pointer release event.
final class ChartPointerUpEvent extends ChartPointerEvent {
  /// Creates a [ChartPointerUpEvent].
  const ChartPointerUpEvent({
    required super.pointer,
    required super.kind,
    required super.localPosition,
    required super.position,
  });
}

/// Pointer cancellation event.
final class ChartPointerCancelEvent extends ChartPointerEvent {
  /// Creates a [ChartPointerCancelEvent].
  const ChartPointerCancelEvent({
    required super.pointer,
    required super.kind,
    required super.localPosition,
    required super.position,
  });
}

/// Mouse/stylus hover movement without active button press.
final class ChartPointerHoverEvent extends ChartPointerEvent {
  /// Creates a [ChartPointerHoverEvent].
  const ChartPointerHoverEvent({
    required super.pointer,
    required super.kind,
    required super.localPosition,
    required super.position,
  });
}

/// Mouse pointer leave event.
final class ChartPointerExitEvent extends ChartPointerEvent {
  /// Creates a [ChartPointerExitEvent].
  const ChartPointerExitEvent({
    required super.pointer,
    required super.kind,
    required super.localPosition,
    required super.position,
  });
}

/// Mouse wheel scroll event.
final class ChartPointerScrollEvent extends ChartPointerEvent {
  /// Creates a [ChartPointerScrollEvent].
  const ChartPointerScrollEvent({
    required super.pointer,
    required super.kind,
    required super.localPosition,
    required super.position,
    required this.scrollDelta,
  });

  /// Scroll delta in logical pixels.
  final Offset scrollDelta;
}

/// Trackpad pan/zoom start event.
final class ChartPointerPanZoomStartEvent extends ChartPointerEvent {
  /// Creates a [ChartPointerPanZoomStartEvent].
  const ChartPointerPanZoomStartEvent({
    required super.pointer,
    required super.kind,
    required super.localPosition,
    required super.position,
  });
}

/// Trackpad pan/zoom update event.
final class ChartPointerPanZoomUpdateEvent extends ChartPointerEvent {
  /// Creates a [ChartPointerPanZoomUpdateEvent].
  const ChartPointerPanZoomUpdateEvent({
    required super.pointer,
    required super.kind,
    required super.localPosition,
    required super.position,
    required this.panDelta,
    required this.scale,
  });

  /// Incremental pan delta.
  final Offset panDelta;

  /// Cumulative scale factor relative to gesture start.
  final double scale;
}

/// Trackpad pan/zoom end event.
final class ChartPointerPanZoomEndEvent extends ChartPointerEvent {
  /// Creates a [ChartPointerPanZoomEndEvent].
  const ChartPointerPanZoomEndEvent({
    required super.pointer,
    required super.kind,
    required super.localPosition,
    required super.position,
  });
}

/// Signature for normalized chart pointer callbacks.
typedef ChartPointerEventCallback = void Function(ChartPointerEvent event);

/// Normalizes raw Flutter pointer, hover, wheel, and trackpad pan/zoom events
/// before the [GestureArena] can swallow them.
class ChartPointerListener extends StatelessWidget {
  /// Creates a [ChartPointerListener].
  const ChartPointerListener({
    super.key,
    required this.child,
    required this.onChartPointerEvent,
    this.behavior = HitTestBehavior.opaque,
    this.cursor = MouseCursor.defer,
  });

  /// Child subtree.
  final Widget child;

  /// Called synchronously for every normalized [ChartPointerEvent].
  final ChartPointerEventCallback onChartPointerEvent;

  /// Hit test behavior of the underlying [Listener] and [MouseRegion].
  final HitTestBehavior behavior;

  /// Active mouse cursor displayed while hovering over the chart surface.
  final MouseCursor cursor;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: cursor,
      opaque: false,
      hitTestBehavior: HitTestBehavior.translucent,
      onEnter: (PointerEnterEvent e) {
        onChartPointerEvent(
          ChartPointerHoverEvent(
            pointer: e.pointer,
            kind: e.kind,
            localPosition: e.localPosition,
            position: e.position,
          ),
        );
      },
      onHover: (PointerHoverEvent e) {
        onChartPointerEvent(
          ChartPointerHoverEvent(
            pointer: e.pointer,
            kind: e.kind,
            localPosition: e.localPosition,
            position: e.position,
          ),
        );
      },
      onExit: (PointerExitEvent e) {
        onChartPointerEvent(
          ChartPointerExitEvent(
            pointer: e.pointer,
            kind: e.kind,
            localPosition: e.localPosition,
            position: e.position,
          ),
        );
      },
      child: Listener(
        behavior: behavior,
        onPointerDown: (PointerDownEvent e) {
          onChartPointerEvent(
            ChartPointerDownEvent(
              pointer: e.pointer,
              kind: e.kind,
              localPosition: e.localPosition,
              position: e.position,
              buttons: e.buttons,
            ),
          );
        },
        onPointerMove: (PointerMoveEvent e) {
          onChartPointerEvent(
            ChartPointerMoveEvent(
              pointer: e.pointer,
              kind: e.kind,
              localPosition: e.localPosition,
              position: e.position,
              delta: e.localDelta,
            ),
          );
        },
        onPointerUp: (PointerUpEvent e) {
          onChartPointerEvent(
            ChartPointerUpEvent(
              pointer: e.pointer,
              kind: e.kind,
              localPosition: e.localPosition,
              position: e.position,
            ),
          );
        },
        onPointerCancel: (PointerCancelEvent e) {
          onChartPointerEvent(
            ChartPointerCancelEvent(
              pointer: e.pointer,
              kind: e.kind,
              localPosition: e.localPosition,
              position: e.position,
            ),
          );
        },
        onPointerSignal: (PointerSignalEvent e) {
          if (e is PointerScrollEvent) {
            onChartPointerEvent(
              ChartPointerScrollEvent(
                pointer: e.pointer,
                kind: e.kind,
                localPosition: e.localPosition,
                position: e.position,
                scrollDelta: e.scrollDelta,
              ),
            );
          }
        },
        onPointerPanZoomStart: (PointerPanZoomStartEvent e) {
          onChartPointerEvent(
            ChartPointerPanZoomStartEvent(
              pointer: e.pointer,
              kind: e.kind,
              localPosition: e.localPosition,
              position: e.position,
            ),
          );
        },
        onPointerPanZoomUpdate: (PointerPanZoomUpdateEvent e) {
          onChartPointerEvent(
            ChartPointerPanZoomUpdateEvent(
              pointer: e.pointer,
              kind: e.kind,
              localPosition: e.localPosition,
              position: e.position,
              panDelta: e.localPanDelta,
              scale: e.scale,
            ),
          );
        },
        onPointerPanZoomEnd: (PointerPanZoomEndEvent e) {
          onChartPointerEvent(
            ChartPointerPanZoomEndEvent(
              pointer: e.pointer,
              kind: e.kind,
              localPosition: e.localPosition,
              position: e.position,
            ),
          );
        },
        child: child,
      ),
    );
  }
}
