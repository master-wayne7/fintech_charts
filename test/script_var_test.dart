import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter_test/flutter_test.dart';

/// Closes used by every test.
const List<double> _closes = <double>[10, 12, 11, 15, 14];

/// Values of the script's first plot, one per close.
List<double?> _plot(String source) => ScriptEngine.run(
  source: source,
  candles: <Candle>[
    for (final (i, close) in _closes.indexed)
      Candle(
        timestampMs: i * 60000,
        open: close,
        high: close,
        low: close,
        close: close,
        volume: 1,
      ),
  ],
).output.series.first.values;

Matcher _fails(int line, String message) => throwsA(
  isA<ScriptCompileException>()
      .having((ScriptCompileException e) => e.line, 'line', line)
      .having(
        (ScriptCompileException e) => e.message,
        'message',
        contains(message),
      ),
);

void main() {
  group('var', () {
    test('keeps its value from bar to bar', () {
      expect(_plot('var n = 0\nn := n + 1\nplot(n)'), <double>[1, 2, 3, 4, 5]);
    });

    test('evaluates its initial value once', () {
      expect(_plot('var first = close\nplot(first)'), List.filled(5, 10));
    });

    test('is updated by a conditional reassignment', () {
      expect(
        _plot(
          'var float top = na\nif na(top) or close > top\n'
          '    top := close\nplot(top)',
        ),
        <double>[10, 12, 12, 15, 15],
      );
    });

    test('starting as na stays na until assigned', () {
      expect(
        _plot('var x = na\nif bar_index == 2\n    x := close\nplot(x)'),
        <double?>[null, null, 11, 11, 11],
      );
    });

    test('has a history on every bar', () {
      expect(
        _plot('var n = 0\nif close > 11\n    n := n + 1\nplot(n[1])'),
        <double?>[null, 0, 1, 1, 2],
      );
    });

    test('inside an if starts when the branch first runs', () {
      expect(
        _plot('if close > 11\n    var n = close\n    n := n + 1\n    plot(n)'),
        <double?>[null, 13, null, 14, 15],
      );
    });

    test('variables are independent', () {
      expect(
        _plot('var a = 0\nvar b = 100\na := a + 1\nb := b - a\nplot(b)'),
        <double>[99, 97, 94, 90, 85],
      );
    });

    test('a plain variable is still set on every bar', () {
      expect(_plot('n = 0\nn := n + 1\nplot(n)'), List.filled(5, 1));
    });
  });

  group('type names', () {
    for (final prefix in <String>[
      'float ',
      'int ',
      'series float ',
      'simple int ',
      'const float ',
    ]) {
      test('"$prefix" is accepted', () {
        expect(_plot('${prefix}y = close\nplot(y)'), _closes);
        expect(_plot('var ${prefix}y = close\nplot(y)'), List.filled(5, 10));
      });
    }

    test('color, bool and string variables work', () {
      expect(
        _plot(
          'color c = color.red\nvar bool on = true\nstring t = "T"\n'
          'plot(on ? close : na, title=t, color=c)',
        ),
        _closes,
      );
    });
  });

  test('na(x) tests a value and na is still a value', () {
    expect(_plot('x = close > 11 ? close : na\nplot(na(x) ? -1 : x)'), <double>[
      -1,
      12,
      -1,
      15,
      14,
    ]);
  });

  test('these words can still be used as variable names', () {
    expect(_plot('var = close\nfloat = var\nplot(float)'), _closes);
  });

  group('errors', () {
    test('a declaration without a value', () {
      expect(() => _plot('plot(close)\nvar x'), _fails(2, 'Expected "="'));
      expect(() => _plot('var float x := 1'), _fails(1, 'Expected "="'));
    });

    test('varip', () {
      expect(() => _plot('varip x = 0'), _fails(1, '"varip" is not supported'));
    });

    test('statements run together', () {
      expect(
        () => _plot('a = close\nplot(a) plot(a)'),
        _fails(2, 'Unexpected "plot"'),
      );
      expect(() => _plot('label x = close'), _fails(1, 'Unexpected "x"'));
    });

    test('but not when separated or closed by a brace', () {
      expect(_plot('a = 1; if a > 0 { a := 2 } plot(a)'), List.filled(5, 2));
      expect(_plot('if close > 11 a = 1 else a = 0\nplot(a)'), <double>[
        0,
        1,
        0,
        1,
        1,
      ]);
    });
  });
}
