import 'package:fintech_charts_example/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Guards against listening too broadly: before the app was split up, each
/// streaming frame rebuilt 273 widgets on desktop and 142 on mobile.
void main() {
  for (final (size, charts, limit) in const <(Size, int, int)>[
    (Size(1440, 900), 1, 100),
    (Size(390, 844), 1, 60),
    (Size(390, 844), 4, 100),
  ]) {
    testWidgets(
      'streaming $charts at ${size.width.toInt()}px rebuilds little',
      (WidgetTester tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const FintechChartsDemoApp());
        await tester.pump();
        Future<void> tap(String key) async {
          await tester.tap(find.byKey(ValueKey<String>(key)));
          await tester.pump();
        }

        if (charts > 1) {
          await tap('mob_card_layout');
          await tap('layout_$charts');
        }
        final counts = <String, int>{};
        Future<double> perFrame(int frames, Future<void> Function() run) async {
          counts.clear();
          debugOnRebuildDirtyWidget = (Element e, _) => counts.update(
            '${e.widget.runtimeType}',
            (n) => n + 1,
            ifAbsent: () => 1,
          );
          await run();
          debugOnRebuildDirtyWidget = null;
          return counts.values.fold(0, (a, b) => a + b) / frames;
        }

        await tap('lab_menu_btn');
        await tap('stream_hz500');
        await tap('modal_backdrop');
        final streaming = await perFrame(25, () async {
          for (var i = 0; i < 25; i++) {
            await tester.pump(const Duration(milliseconds: 20));
          }
        });
        final top = (counts.entries.toList()..sort((a, b) => b.value - a.value))
            .take(12)
            .map((e) => '${e.key} ${e.value / 25}')
            .join(', ');
        expect(streaming, lessThan(limit), reason: top);

        await tap('lab_menu_btn');
        await tap('stream_paused');
      },
    );
  }
}
