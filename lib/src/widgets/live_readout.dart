import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Limits how often live numbers are laid out as text.
///
/// Text layout is the most expensive part of a live tick, and nobody can read
/// values that change on every frame. The first change shows at once, later
/// ones at most every [interval], and the last one is never dropped.
class LiveReadoutThrottle {
  /// Creates a throttle that calls [onUpdate].
  LiveReadoutThrottle(this.onUpdate);

  /// Shortest time between two updates.
  static const Duration interval = Duration(milliseconds: 100);

  /// Refreshes the text.
  final VoidCallback onUpdate;

  Timer? _timer;
  bool _pending = false;

  /// Asks for an update, skipping the wait if [immediate].
  void request({bool immediate = false}) {
    if (!immediate && _timer != null) {
      _pending = true;
      return;
    }
    _update();
  }

  void _update() {
    _pending = false;
    _timer?.cancel();
    _timer = Timer(interval, () {
      _timer = null;
      if (_pending) _update();
    });
    onUpdate();
  }

  /// Cancels any update still waiting.
  void dispose() => _timer?.cancel();
}

/// Rebuilds live text through a [LiveReadoutThrottle], but at once when
/// [structure] changes.
class LiveReadoutBuilder extends StatefulWidget {
  /// Creates a [LiveReadoutBuilder].
  const LiveReadoutBuilder({
    super.key,
    required this.listenable,
    required this.structure,
    required this.builder,
  });

  /// Notifies when anything shown may have changed.
  final Listenable listenable;

  /// Everything shown except the live numbers, such as names and order.
  final List<Object?> Function() structure;

  /// Builds the readout.
  final WidgetBuilder builder;

  @override
  State<LiveReadoutBuilder> createState() => _LiveReadoutBuilderState();
}

class _LiveReadoutBuilderState extends State<LiveReadoutBuilder> {
  late final LiveReadoutThrottle _throttle = LiveReadoutThrottle(() {
    if (mounted) setState(() {});
  });
  List<Object?> _structure = const <Object?>[];

  void _onChanged() =>
      _throttle.request(immediate: !listEquals(widget.structure(), _structure));

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(LiveReadoutBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable.removeListener(_onChanged);
      widget.listenable.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChanged);
    _throttle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _structure = widget.structure();
    return widget.builder(context);
  }
}
