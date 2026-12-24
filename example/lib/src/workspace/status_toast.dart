import 'package:flutter/widgets.dart';

import '../core/palette.dart';
import '../state/workspace.dart';
import '../widgets/line_icon.dart';

/// Dismissible message about the last action.
class StatusToast extends StatelessWidget {
  const StatusToast({
    super.key,
    required this.left,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double right;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final s = Workspace.of(context).session;
    final p = Palette.of(context);
    return ValueListenableBuilder<String?>(
      valueListenable: s.status,
      builder: (BuildContext context, String? message, _) {
        if (message == null) return const SizedBox.shrink();
        return Positioned(
          left: left,
          right: right,
          bottom: bottom,
          child: Align(
            alignment: Alignment.bottomRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      message,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.fg, fontSize: 11),
                    ),
                  ),
                  IconTap(
                    AppIcon.close,
                    label: 'Dismiss',
                    color: p.muted,
                    size: 12,
                    padding: const EdgeInsets.only(left: 8),
                    onTap: () => s.showStatus(null),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
