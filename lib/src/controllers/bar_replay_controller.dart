import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/candle.dart';
import '../utils/frame_safe_notifier.dart';
import 'candle_chart_controller.dart';

/// TradingView-style historical candle replay engine.
///
/// Slices an underlying historical candle buffer into [chartController] at an
/// interactive cutoff index and supports step-forward (`O(1)` via
/// [CandleChartController.enqueueLiveCandle] / incremental update), step-back,
/// variable-speed playback (`0.5x`–`10x`), and clean exit back to full history.
class BarReplayController extends ChangeNotifier with FrameSafeNotifier {
  /// Creates a [BarReplayController] bound to [chartController].
  BarReplayController({required this.chartController});

  /// Target chart controller updated during replay.
  final CandleChartController chartController;

  List<Candle> _fullHistory = const <Candle>[];
  bool _isActive = false;
  bool _isPlaying = false;
  int _currentIndex = 0;
  double _speedMultiplier = 1.0;
  Timer? _playTimer;

  /// Whether replay mode is currently active.
  bool get isActive => _isActive;

  /// Whether auto-playback timer is running.
  bool get isPlaying => _isPlaying;

  /// Active playback speed multiplier (default `1.0`).
  double get speedMultiplier => _speedMultiplier;

  /// Current last visible candle index inside the replayed history.
  int get currentIndex => _currentIndex;

  /// Total candles in the captured full replay buffer.
  int get totalBars => _fullHistory.length;

  /// Latest candle revealed in the replay, or `null` when inactive/empty.
  Candle? get currentCandle =>
      (_isActive && _currentIndex >= 0 && _currentIndex < _fullHistory.length)
          ? _fullHistory[_currentIndex]
          : null;

  /// Starts replay mode anchored at [startIndex] (defaults to roughly 60% of
  /// history so both context and future bars exist).
  void startReplay({
    int? startIndex,
    List<Candle>? fullHistory,
  }) {
    final source = fullHistory ??
        (_isActive ? _fullHistory : chartController.candles);
    if (source.length < 2) return;

    pause();
    _fullHistory = List<Candle>.unmodifiable(source);
    final defaultIdx = math.max(1, (_fullHistory.length * 0.6).floor());
    _currentIndex = (startIndex ?? defaultIdx).clamp(0, _fullHistory.length - 1);
    _isActive = true;

    chartController.setCandles(
      _fullHistory.sublist(0, _currentIndex + 1),
      resetViewport: false,
    );
    chartController.scrollToLatest();
    notifyListenersFrameSafe();
  }

  /// Advances replay by one bar forward. Returns `false` if already at the end.
  bool stepForward() {
    if (!_isActive) return false;
    if (_currentIndex >= _fullHistory.length - 1) {
      pause();
      return false;
    }
    _currentIndex++;
    chartController.appendOrUpdateLiveCandle(_fullHistory[_currentIndex]);
    chartController.scrollToLatest();
    notifyListenersFrameSafe();
    return true;
  }

  /// Moves replay one bar backward. Returns `false` if already at the first bar.
  bool stepBackward() {
    if (!_isActive || _currentIndex <= 0) return false;
    pause();
    _currentIndex--;
    chartController.setCandles(
      _fullHistory.sublist(0, _currentIndex + 1),
      resetViewport: false,
    );
    chartController.scrollToLatest();
    notifyListenersFrameSafe();
    return true;
  }

  /// Jumps directly to [barIndex] in the captured history.
  void seekToIndex(int barIndex) {
    if (!_isActive || _fullHistory.isEmpty) return;
    final target = barIndex.clamp(0, _fullHistory.length - 1);
    if (target == _currentIndex) return;
    _currentIndex = target;
    chartController.setCandles(
      _fullHistory.sublist(0, _currentIndex + 1),
      resetViewport: false,
    );
    chartController.scrollToLatest();
    notifyListenersFrameSafe();
  }

  /// Starts automatic bar playback at [speedMultiplier].
  void play() {
    if (!_isActive) return;
    if (_currentIndex >= _fullHistory.length - 1) return;
    _isPlaying = true;
    _restartTimer();
    notifyListenersFrameSafe();
  }

  /// Pauses automatic playback.
  void pause() {
    _playTimer?.cancel();
    _playTimer = null;
    if (!_isPlaying) return;
    _isPlaying = false;
    notifyListenersFrameSafe();
  }

  /// Toggles play/pause state.
  void togglePlayPause() {
    if (_isPlaying) {
      pause();
    } else {
      play();
    }
  }

  /// Cycles or sets playback speed multiplier (clamped `0.25x`–`20x`).
  void setSpeed(double multiplier) {
    final clamped = multiplier.clamp(0.25, 20.0).toDouble();
    if ((clamped - _speedMultiplier).abs() < 1e-6) return;
    _speedMultiplier = clamped;
    if (_isPlaying) {
      _restartTimer();
    }
    notifyListenersFrameSafe();
  }

  /// Exits replay mode and restores the complete full historical buffer.
  void exitReplay() {
    _playTimer?.cancel();
    _playTimer = null;
    if (!_isActive) return;
    final full = _fullHistory;
    _isActive = false;
    _isPlaying = false;
    _fullHistory = const <Candle>[];
    _currentIndex = 0;
    if (full.isNotEmpty) {
      chartController.setCandles(full, resetViewport: false);
      chartController.scrollToLatest();
    }
    notifyListenersFrameSafe();
  }

  void _restartTimer() {
    _playTimer?.cancel();
    final intervalMs = math.max(50, (800 / _speedMultiplier).round());
    _playTimer = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
      if (!_isPlaying || !_isActive) {
        _playTimer?.cancel();
        _playTimer = null;
        return;
      }
      if (!stepForward()) {
        pause();
      }
    });
  }

  @override
  void dispose() {
    _playTimer?.cancel();
    _playTimer = null;
    super.dispose();
  }
}
