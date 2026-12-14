import 'dart:ui';

import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestFrameSafeNotifier extends ChangeNotifier with FrameSafeNotifier {
  int count = 0;

  void trigger() {
    count++;
    notifyListenersFrameSafe();
  }
}

void main() {
  group('BufferList', () {
    test('overwrites oldest entries in O(1) ring mode', () {
      final buf = BufferList<int>(capacity: 3, overwriteOldest: true);
      buf.addAll(<int>[10, 20, 30, 40, 50]);

      expect(buf.length, 3);
      expect(buf.toList(), <int>[30, 40, 50]);
      expect(buf[0], 30);
      expect(buf[2], 50);
    });

    test(
      'throws StateError when fixed capacity exceeded and growable=false',
      () {
        final buf = BufferList<int>(
          capacity: 2,
          overwriteOldest: false,
          growable: false,
        );
        buf.addAll(<int>[1, 2]);
        expect(() => buf.add(3), throwsStateError);
      },
    );

    test('grows capacity when growable=true and overwriteOldest=false', () {
      final buf = BufferList<int>(
        capacity: 2,
        overwriteOldest: false,
        growable: true,
      );
      buf.addAll(<int>[1, 2, 3, 4, 5]);
      expect(buf.toList(), <int>[1, 2, 3, 4, 5]);
      expect(buf.capacity, greaterThanOrEqualTo(5));
    });

    test('prependAll inserts historical batch before existing items', () {
      final buf = BufferList<int>.from(
        <int>[4, 5, 6],
        capacity: 4,
        overwriteOldest: true,
        growable: true,
      );
      buf.prependAll(<int>[1, 2, 3]);
      expect(buf.toList(), <int>[1, 2, 3, 4, 5, 6]);
    });

    test('replaceLastOrAdd updates tail or appends when empty', () {
      final buf = BufferList<int>(capacity: 4);
      buf.replaceLastOrAdd(10);
      expect(buf.toList(), <int>[10]);
      buf.replaceLastOrAdd(20);
      expect(buf.toList(), <int>[20]);
    });

    test('lowerBound finds insertion point in sorted buffer', () {
      final buf = BufferList<int>.from(<int>[10, 20, 30, 40]);
      expect(buf.lowerBound((e) => e.compareTo(25)), 2);
      expect(buf.lowerBound((e) => e.compareTo(10)), 0);
      expect(buf.lowerBound((e) => e.compareTo(50)), 4);
    });
  });

  group('ChartTextPainterCache', () {
    test('evicts least recently used entry past maxEntries', () {
      final cache = ChartTextPainterCache(maxEntries: 2);
      const style = TextStyle(fontSize: 12);

      final a = cache.obtain('A', style);
      final b = cache.obtain('B', style);
      expect(cache.length, 2);

      // Touch A so B becomes LRU.
      expect(identical(cache.obtain('A', style), a), isTrue);

      final c = cache.obtain('C', style);
      expect(cache.length, 2);
      expect(identical(cache.obtain('A', style), a), isTrue);
      expect(identical(cache.obtain('C', style), c), isTrue);
      expect(identical(cache.obtain('B', style), b), isFalse);

      cache.clear();
      expect(cache.length, 0);
    });
  });

  group('ViewportDashedCanvas & clipSegmentToRect', () {
    test('clips horizontal and diagonal segments to viewport', () {
      const rect = Rect.fromLTWH(0, 0, 100, 100);

      final clipped = clipSegmentToRect(
        const Offset(-5000, 50),
        const Offset(5000, 50),
        rect,
      );
      expect(clipped, isNotNull);
      expect(clipped!.$1, const Offset(0, 50));
      expect(clipped.$2, const Offset(100, 50));

      final outside = clipSegmentToRect(
        const Offset(-50, -10),
        const Offset(150, -10),
        rect,
      );
      expect(outside, isNull);
    });

    test('drawDashedLineViewportAware draws only when inside viewport', () {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final paint = Paint()..strokeWidth = 1.0;
      const viewport = Rect.fromLTWH(0, 0, 200, 200);

      final drawn = canvas.drawDashedLineViewportAware(
        p1: const Offset(-10000, 100),
        p2: const Offset(10000, 100),
        viewport: viewport,
        paint: paint,
      );
      final skipped = canvas.drawDashedLineViewportAware(
        p1: const Offset(0, -50),
        p2: const Offset(200, -50),
        viewport: viewport,
        paint: paint,
      );

      expect(drawn, isTrue);
      expect(skipped, isFalse);
      recorder.endRecording().dispose();
    });
  });

  group('FrameSafeNotifier', () {
    testWidgets(
      'notifies synchronously when scheduler is idle and coalesces during frame',
      (WidgetTester tester) async {
        final notifier = _TestFrameSafeNotifier();
        var notifications = 0;
        notifier.addListener(() => notifications++);

        notifier.trigger();
        expect(notifications, 1);

        await tester.pumpWidget(
          Builder(
            builder: (context) {
              // Inside build (persistentCallbacks phase): notifications defer.
              notifier.trigger();
              notifier.trigger();
              return const SizedBox.shrink();
            },
          ),
        );
        // Coalesced into a single post-frame notification after pumpWidget.
        expect(notifications, 2);
        notifier.dispose();
      },
    );
  });
}
