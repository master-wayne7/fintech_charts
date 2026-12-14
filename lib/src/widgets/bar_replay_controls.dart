import 'package:flutter/widgets.dart';

import '../controllers/bar_replay_controller.dart';

/// Compact pure-Flutter TradingView-style Bar Replay transport bar.
class BarReplayControls extends StatelessWidget {
  /// Creates a [BarReplayControls] strip bound to [replayController].
  const BarReplayControls({
    super.key,
    required this.replayController,
    this.backgroundColor = const Color(0xFF1E1E1E),
    this.surfaceColor = const Color(0xFF282828),
    this.borderColor = const Color(0xFF333333),
    this.foregroundColor = const Color(0xFFEEEEEE),
    this.mutedColor = const Color(0xFF9CA3AF),
    this.accentColor = const Color(0xFF38BDF8),
    this.onExit,
  });

  /// Replay controller driving playback.
  final BarReplayController replayController;

  /// Background surface color.
  final Color backgroundColor;

  /// Button fill color.
  final Color surfaceColor;

  /// Border stroke color.
  final Color borderColor;

  /// Primary text color.
  final Color foregroundColor;

  /// Secondary label color.
  final Color mutedColor;

  /// Active highlight color.
  final Color accentColor;

  /// Optional callback invoked when Exit is tapped.
  final VoidCallback? onExit;

  static const List<double> _speeds = <double>[0.5, 1.0, 2.0, 5.0, 10.0];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: replayController,
      builder: (BuildContext context, _) {
        if (!replayController.isActive) return const SizedBox.shrink();

        final speed = replayController.speedMultiplier;
        final speedLabel = speed == speed.roundToDouble()
            ? '${speed.toInt()}x'
            : '${speed}x';
        final progress =
            '${replayController.currentIndex + 1}/${replayController.totalBars}';

        return Container(
          key: const ValueKey<String>('bar_replay_toolbar'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'REPLAY $progress',
                    style: TextStyle(
                      color: accentColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _ReplayBtn(
                  key: const ValueKey<String>('replay_step_back'),
                  label: '⏮',
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onTap: replayController.stepBackward,
                ),
                const SizedBox(width: 6),
                _ReplayBtn(
                  key: const ValueKey<String>('replay_play_pause'),
                  label: replayController.isPlaying ? '⏸' : '▶',
                  surfaceColor: replayController.isPlaying
                      ? accentColor.withValues(alpha: 0.2)
                      : surfaceColor,
                  borderColor: replayController.isPlaying
                      ? accentColor
                      : borderColor,
                  foregroundColor: replayController.isPlaying
                      ? accentColor
                      : foregroundColor,
                  onTap: replayController.togglePlayPause,
                ),
                const SizedBox(width: 6),
                _ReplayBtn(
                  key: const ValueKey<String>('replay_step_forward'),
                  label: '⏭',
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onTap: replayController.stepForward,
                ),
                const SizedBox(width: 8),
                _ReplayBtn(
                  key: const ValueKey<String>('replay_speed'),
                  label: speedLabel,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  onTap: () {
                    final idx = _speeds.indexOf(speed);
                    replayController.setSpeed(
                      _speeds[(idx + 1) % _speeds.length],
                    );
                  },
                ),
                const SizedBox(width: 8),
                _ReplayBtn(
                  key: const ValueKey<String>('replay_exit'),
                  label: 'Exit',
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  foregroundColor: mutedColor,
                  onTap: () {
                    replayController.exitReplay();
                    onExit?.call();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ReplayBtn extends StatelessWidget {
  const _ReplayBtn({
    super.key,
    required this.label,
    required this.surfaceColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.onTap,
  });

  final String label;
  final Color surfaceColor;
  final Color borderColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: foregroundColor,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
