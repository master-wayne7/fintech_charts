import 'package:fintech_charts/fintech_charts.dart';
import 'package:flutter_test/flutter_test.dart';

/// Renders the block structure: `if(a b)else(c)`, one word per statement.
String _shape(String source) {
  String list(List<ScriptStmt> stmts) => stmts
      .map((ScriptStmt s) {
        return switch (s) {
          ScriptIfStmt() =>
            'if(${list(s.thenBranch)})'
                '${s.elseBranch.isEmpty ? '' : 'else(${list(s.elseBranch)})'}',
          ScriptAssignStmt() => s.name,
          ScriptTupleAssignStmt() => s.names.join(','),
          ScriptExprStmt(:final expr) => switch (expr) {
            ScriptVarExpr() => expr.name,
            ScriptCallExpr() => expr.callee,
            _ => '?',
          },
        };
      })
      .join(' ');
  return list(ScriptParser.parseSource(source).statements);
}

Matcher _failsAt(int line, String message) => throwsA(
  isA<ScriptCompileException>()
      .having((ScriptCompileException e) => e.line, 'line', line)
      .having(
        (ScriptCompileException e) => e.message,
        'message',
        contains(message),
      ),
);

void main() {
  const shapes = <String, (String, String)>{
    'a multi-line body': ('if x\n    a\n    b\nc', 'if(a b) c'),
    'else and else if': (
      'if x\n  a\n  b\nelse if y\n  c\n  d\nelse\n  e\n  f\ng',
      'if(a b)else(if(c d)else(e f)) g',
    ),
    'nested blocks closing together': (
      'if x\n  a\n  if y\n    b\n    c\nd',
      'if(a if(b c)) d',
    ),
    'an outer else after a nested if': (
      'if x\n  if y\n    a\nelse\n  b',
      'if(if(a))else(b)',
    ),
    'an inner else after a nested if': (
      'if x\n  if y\n    a\n  else\n    b\n  c\nd',
      'if(if(a)else(b) c) d',
    ),
    'blank lines and comments at any indentation': (
      'if x\n\n    a\n// note\n\n        // note\n    /* n */ b\n  \nc',
      'if(a b) c',
    ),
    'Windows line endings': ('if x\r\n    a\r\n    b\r\nc\r\n', 'if(a b) c'),
    'a tab matching four spaces': ('if x\n\ta\n    b\n  \tc\nd', 'if(a b c) d'),
    'wrapped conditions and arguments': (
      'if (x and\n  y)\n    f(1,\n2); a\n    b\nc',
      'if(f a b) c',
    ),
    'statements separated by semicolons': (
      'if x\n  a; b;\n  c\nd',
      'if(a b c) d',
    ),
    'a block ending the script': ('if x\n  a\n  b', 'if(a b)'),
    'a script that is indented as a whole': (
      '  a\n  if x\n    b\n    c\n  d',
      'a if(b c) d',
    ),
    'braces inside an indented block': (
      'if x\n    if y {\na\n  b\n} else {\nc\n}\n    d\ne',
      'if(if(a b)else(c) d) e',
    ),
    'an outer else after a nested braced if': (
      'if x\n    if y {\n        a\n    }\nelse\n    b',
      'if(if(a))else(b)',
    ),
    'free indentation in braces inside an indented block': (
      'if x\n    if y {\nif z\n  a\nelse\n  b\n}\n    c',
      'if(if(if(a)else(b)) c)',
    ),
    'an indented block inside braces': (
      'if x {\n  if y\n    a\n    b\n  c\n}\nd',
      'if(if(a b) c) d',
    ),
  };

  group('indentation groups', () {
    for (final MapEntry(key: name, value: (source, shape)) in shapes.entries) {
      test(name, () => expect(_shape(source), shape));
    }
  });

  group('forms that already worked are unchanged:', () {
    const kept = <String, (String, String)>{
      'braces with free indentation': (
        'if x {\n    a\n  b\nc\n      } else {\n d\n   e\n}\nf',
        'if(a b c)else(d e) f',
      ),
      'a brace on the next line': (
        'if x\n{\n  a\n}\nelse\n{\n  b\n}',
        'if(a)else(b)',
      ),
      'one-line bodies': ('if x a\nelse b\nc', 'if(a)else(b) c'),
      'an unindented single statement': ('if x\na\nb', 'if(a) b'),
      'stray indentation outside an if': ('a\n    b\nc', 'a b c'),
    };
    for (final MapEntry(key: name, value: (source, shape)) in kept.entries) {
      test(name, () => expect(_shape(source), shape));
    }
  });

  group('uneven indentation is an error:', () {
    test('a line deeper than its block', () {
      expect(() => _shape('if x\n  a\n    b'), _failsAt(3, 'line 1'));
    });
    test('a line between the if and its block', () {
      expect(() => _shape('if x\n    a\n  b'), _failsAt(3, 'line 1'));
    });
    test('an indented line after a one-line body', () {
      expect(() => _shape('if x a\n    b'), _failsAt(2, 'line 1'));
    });
    test('an uneven else body', () {
      expect(
        () => _shape('if x\n  a\nelse\n    b\n  c'),
        _failsAt(5, '"else" on line 3'),
      );
    });
    test('a nested if without a body', () {
      expect(
        () => _shape('if x\n    if y\na'),
        _failsAt(3, 'Expected an indented statement'),
      );
    });
  });

  test('an indented strategy trades exactly like the braced one', () {
    const head = 'strategy("S", overlay=true)\n';
    final bars = <Candle>[
      for (var i = 0; i < 60; i++)
        Candle(
          timestampMs: 1700000000000 + i * 60000,
          open: 100,
          high: 112,
          low: 88,
          close: 100.0 + (i * 7) % 11 - 5,
          volume: 10,
        ),
    ];
    ScriptExecutionResult run(String body) =>
        ScriptEngine.run(source: head + body, candles: bars);
    final braced = run('''
if close > 103 {
strategy.entry("L", strategy.long)
barcolor(color.green)
} else if close < 97 {
strategy.close("L")
barcolor(color.red)
}
''');
    final indented = run('''
if close > 103
    strategy.entry("L", strategy.long)
    barcolor(color.green)
else if close < 97
    strategy.close("L")
    barcolor(color.red)
''');
    expect(braced.backtestReport!.trades, isNotEmpty);
    expect(braced.barColors, contains(null));
    expect(indented.barColors, braced.barColors);
    expect(
      indented.backtestReport!.equityCurve,
      braced.backtestReport!.equityCurve,
    );
  });
}
