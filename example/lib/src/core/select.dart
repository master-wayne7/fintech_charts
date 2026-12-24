import 'package:flutter/widgets.dart';

/// Rebuilds only when the value picked from [listenable] changes.
///
/// Chart controllers notify on every tick, so listening to them directly would
/// rebuild buttons whose state has not changed. Pick several values at once
/// with a record: `select: () => (chart.timeframe, chart.chartType)`.
class Select<T> extends StatefulWidget {
  const Select({
    super.key,
    required this.listenable,
    required this.select,
    required this.builder,
  });

  final Listenable listenable;
  final T Function() select;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<Select<T>> createState() => _SelectState<T>();
}

class _SelectState<T> extends State<Select<T>> {
  late T _value;

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(Select<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable.removeListener(_onChanged);
      widget.listenable.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted && widget.select() != _value) setState(() {});
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _value = widget.select());
}
