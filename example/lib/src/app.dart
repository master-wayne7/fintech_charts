import 'package:flutter/widgets.dart';

import 'workspace/workspace_page.dart';

/// Pure-`widgets.dart` showcase app demonstrating all capabilities of
/// `package:fintech_charts` on web, desktop and mobile.
class FintechChartsDemoApp extends StatelessWidget {
  const FintechChartsDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'Fintech Charts Studio',
      color: const Color(0xFF38BDF8),
      pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) {
        return PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (BuildContext ctx, _, _) => builder(ctx),
        );
      },
      home: const WorkspacePage(),
    );
  }
}
