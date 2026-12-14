import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A [ChangeNotifier] mixin that safely defers listener notifications when
/// triggered during Flutter's build, layout, or paint phases, and supports
/// frame-rate-coalesced notifications for high-frequency data streams.
mixin FrameSafeNotifier on ChangeNotifier {
  bool _pendingPostFrameNotify = false;
  bool _disposed = false;

  /// Whether [dispose] has already been called on this notifier.
  bool get isDisposed => _disposed;

  /// Notifies listeners immediately when outside Flutter's protected
  /// build/layout/paint window (`persistentCallbacks` / `midFrameMicrotasks`),
  /// or coalesces into a single post-frame notification.
  ///
  /// Note: Notifications triggered during `transientCallbacks` (animations /
  /// tickers) execute synchronously in the same vsync frame so animation
  /// transforms render with zero 1-frame lag.
  @protected
  void notifyListenersFrameSafe() {
    if (_disposed) return;

    final binding = SchedulerBinding.instance;
    final phase = binding.schedulerPhase;
    final inProtectedPhase =
        phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks;

    if (!inProtectedPhase) {
      notifyListeners();
      return;
    }

    _scheduleCoalescedFlush(binding);
  }

  /// Coalesces bursts of high-frequency updates (e.g. hundreds of WebSocket
  /// ticks per second) into at most one notification per display frame.
  @protected
  void notifyListenersCoalesced() {
    if (_disposed) return;
    _scheduleTransientCoalescedFlush(SchedulerBinding.instance);
  }

  void _scheduleTransientCoalescedFlush(SchedulerBinding binding) {
    if (_pendingPostFrameNotify) return;
    _pendingPostFrameNotify = true;
    binding.scheduleFrameCallback((_) {
      _pendingPostFrameNotify = false;
      if (!_disposed) {
        notifyListeners();
      }
    });
  }

  void _scheduleCoalescedFlush(SchedulerBinding binding) {
    if (_pendingPostFrameNotify) return;
    _pendingPostFrameNotify = true;
    binding.addPostFrameCallback((_) {
      _pendingPostFrameNotify = false;
      if (!_disposed) {
        notifyListeners();
      }
    });
    if (binding.schedulerPhase == SchedulerPhase.idle) {
      binding.scheduleFrame();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _pendingPostFrameNotify = false;
    super.dispose();
  }
}
