import 'dart:ui';

/// Syntax or semantic compilation error thrown when parsing a chart script.
class ScriptCompileException implements Exception {
  /// Creates a [ScriptCompileException].
  const ScriptCompileException(
    this.message, {
    required this.line,
    required this.column,
  });

  /// Human-readable error message.
  final String message;

  /// 1-based source line number.
  final int line;

  /// 1-based column number.
  final int column;

  @override
  String toString() => 'ScriptCompileException($line:$column): $message';
}

/// Lexical token kinds for the chart scripting DSL.
enum ScriptTokenType {
  number,
  color,
  string,
  identifier,
  boolLiteral,
  naLiteral,
  kwIf,
  kwElse,
  kwAnd,
  kwOr,
  kwNot,
  plus,
  minus,
  star,
  slash,
  percent,
  eq,
  reassign,
  eqEq,
  notEq,
  lt,
  ltEq,
  gt,
  gtEq,
  andAnd,
  orOr,
  bang,
  question,
  colon,
  comma,
  dot,
  lParen,
  rParen,
  lBracket,
  rBracket,
  lBrace,
  rBrace,
  newline,
  eof,
}

/// Single lexed token with source coordinates.
class ScriptToken {
  /// Creates a [ScriptToken].
  const ScriptToken({
    required this.type,
    required this.lexeme,
    required this.line,
    required this.column,
    this.literal,
  });

  /// Token kind.
  final ScriptTokenType type;

  /// Raw source text.
  final String lexeme;

  /// 1-based line number.
  final int line;

  /// 1-based column number.
  final int column;

  /// Parsed constant value for literals (`double`, `Color`, `String`, `bool`).
  final Object? literal;
}

/// Tokenizes chart DSL source code into [ScriptToken]s.
abstract final class ScriptLexer {
  /// Scans [source] and returns tokens ending with [ScriptTokenType.eof].
  static List<ScriptToken> tokenize(String source) {
    final tokens = <ScriptToken>[];
    var index = 0;
    var line = 1;
    var col = 1;
    var parenDepth = 0;
    var bracketDepth = 0;

    bool getAtEnd() => index >= source.length;
    String peek([int offset = 0]) {
      final pos = index + offset;
      return pos >= source.length ? '\u0000' : source[pos];
    }

    String advance() {
      final ch = source[index++];
      if (ch == '\n') {
        line++;
        col = 1;
      } else {
        col++;
      }
      return ch;
    }

    void addTok(
      ScriptTokenType type,
      String lexeme,
      int tokLine,
      int tokCol, [
      Object? literal,
    ]) {
      tokens.add(
        ScriptToken(
          type: type,
          lexeme: lexeme,
          line: tokLine,
          column: tokCol,
          literal: literal,
        ),
      );
    }

    while (!getAtEnd()) {
      final ch = peek();
      final tokLine = line;
      final tokCol = col;

      // Horizontal whitespace
      if (ch == ' ' || ch == '\t' || ch == '\r') {
        advance();
        continue;
      }

      // Statement breaks (ignored inside parentheses or brackets)
      if (ch == '\n' || ch == ';') {
        advance();
        if (parenDepth == 0 &&
            bracketDepth == 0 &&
            tokens.isNotEmpty &&
            tokens.last.type != ScriptTokenType.newline) {
          addTok(ScriptTokenType.newline, ch, tokLine, tokCol);
        }
        continue;
      }

      // Line comments `//`
      if (ch == '/' && peek(1) == '/') {
        while (!getAtEnd() && peek() != '\n') {
          advance();
        }
        continue;
      }

      // Block comments `/* ... */`
      if (ch == '/' && peek(1) == '*') {
        advance();
        advance();
        while (!getAtEnd() && !(peek() == '*' && peek(1) == '/')) {
          advance();
        }
        if (getAtEnd()) {
          throw ScriptCompileException(
            'Unterminated block comment.',
            line: tokLine,
            column: tokCol,
          );
        }
        advance();
        advance();
        continue;
      }

      // String literal
      if (ch == "'" || ch == '"') {
        final quote = advance();
        final buf = StringBuffer();
        while (!getAtEnd() && peek() != quote) {
          final next = advance();
          if (next == r'\' && !getAtEnd()) {
            final esc = advance();
            switch (esc) {
              case 'n':
                buf.write('\n');
              case 't':
                buf.write('\t');
              default:
                buf.write(esc);
            }
          } else {
            buf.write(next);
          }
        }
        if (getAtEnd()) {
          throw ScriptCompileException(
            'Unterminated string literal.',
            line: tokLine,
            column: tokCol,
          );
        }
        advance();
        final str = buf.toString();
        addTok(ScriptTokenType.string, str, tokLine, tokCol, str);
        continue;
      }

      // Hex color `#RRGGBB` or `#AARRGGBB`
      if (ch == '#') {
        advance();
        final buf = StringBuffer();
        while (!getAtEnd() && _isHexDigit(peek())) {
          buf.write(advance());
        }
        final hex = buf.toString();
        if (hex.length != 6 && hex.length != 8) {
          throw ScriptCompileException(
            'Invalid hex color "#$hex". Expected 6 or 8 hex digits.',
            line: tokLine,
            column: tokCol,
          );
        }
        final fullHex = hex.length == 6 ? 'FF$hex' : hex;
        final colorVal = Color(int.parse(fullHex, radix: 16));
        addTok(ScriptTokenType.color, '#$hex', tokLine, tokCol, colorVal);
        continue;
      }

      // Numeric literal (including 0xAARRGGBB)
      if (_isDigit(ch) || (ch == '.' && _isDigit(peek(1)))) {
        if (ch == '0' && (peek(1) == 'x' || peek(1) == 'X')) {
          advance();
          advance();
          final buf = StringBuffer();
          while (!getAtEnd() && _isHexDigit(peek())) {
            buf.write(advance());
          }
          final raw = buf.toString();
          if (raw.isEmpty) {
            throw ScriptCompileException(
              'Expected hexadecimal digits after 0x.',
              line: tokLine,
              column: tokCol,
            );
          }
          final numVal = int.parse(raw, radix: 16);
          addTok(
            ScriptTokenType.number,
            '0x$raw',
            tokLine,
            tokCol,
            numVal.toDouble(),
          );
          continue;
        }

        final buf = StringBuffer();
        var hasDot = false;
        while (!getAtEnd() && (_isDigit(peek()) || (!hasDot && peek() == '.'))) {
          if (peek() == '.') hasDot = true;
          buf.write(advance());
        }
        final lex = buf.toString();
        final parsed = double.tryParse(lex);
        if (parsed == null) {
          throw ScriptCompileException(
            'Invalid numeric literal "$lex".',
            line: tokLine,
            column: tokCol,
          );
        }
        addTok(ScriptTokenType.number, lex, tokLine, tokCol, parsed);
        continue;
      }

      // Identifiers & keywords
      if (_isIdentStart(ch)) {
        final buf = StringBuffer();
        while (!getAtEnd() && _isIdentPart(peek())) {
          buf.write(advance());
        }
        final word = buf.toString();
        switch (word) {
          case 'true':
            addTok(ScriptTokenType.boolLiteral, word, tokLine, tokCol, true);
          case 'false':
            addTok(ScriptTokenType.boolLiteral, word, tokLine, tokCol, false);
          case 'na':
            addTok(
              ScriptTokenType.naLiteral,
              word,
              tokLine,
              tokCol,
              double.nan,
            );
          case 'if':
            addTok(ScriptTokenType.kwIf, word, tokLine, tokCol);
          case 'else':
            addTok(ScriptTokenType.kwElse, word, tokLine, tokCol);
          case 'and':
            addTok(ScriptTokenType.kwAnd, word, tokLine, tokCol);
          case 'or':
            addTok(ScriptTokenType.kwOr, word, tokLine, tokCol);
          case 'not':
            addTok(ScriptTokenType.kwNot, word, tokLine, tokCol);
          default:
            addTok(ScriptTokenType.identifier, word, tokLine, tokCol, word);
        }
        continue;
      }

      // Multi-char & single-char operators
      switch (ch) {
        case '+':
          advance();
          addTok(ScriptTokenType.plus, '+', tokLine, tokCol);
        case '-':
          advance();
          addTok(ScriptTokenType.minus, '-', tokLine, tokCol);
        case '*':
          advance();
          addTok(ScriptTokenType.star, '*', tokLine, tokCol);
        case '/':
          advance();
          addTok(ScriptTokenType.slash, '/', tokLine, tokCol);
        case '%':
          advance();
          addTok(ScriptTokenType.percent, '%', tokLine, tokCol);
        case '?':
          advance();
          addTok(ScriptTokenType.question, '?', tokLine, tokCol);
        case ',':
          advance();
          addTok(ScriptTokenType.comma, ',', tokLine, tokCol);
        case '.':
          advance();
          addTok(ScriptTokenType.dot, '.', tokLine, tokCol);
        case '(':
          advance();
          parenDepth++;
          addTok(ScriptTokenType.lParen, '(', tokLine, tokCol);
        case ')':
          advance();
          if (parenDepth > 0) parenDepth--;
          addTok(ScriptTokenType.rParen, ')', tokLine, tokCol);
        case '[':
          advance();
          bracketDepth++;
          addTok(ScriptTokenType.lBracket, '[', tokLine, tokCol);
        case ']':
          advance();
          if (bracketDepth > 0) bracketDepth--;
          addTok(ScriptTokenType.rBracket, ']', tokLine, tokCol);
        case '{':
          advance();
          addTok(ScriptTokenType.lBrace, '{', tokLine, tokCol);
        case '}':
          advance();
          addTok(ScriptTokenType.rBrace, '}', tokLine, tokCol);
        case ':':
          advance();
          if (peek() == '=') {
            advance();
            addTok(ScriptTokenType.reassign, ':=', tokLine, tokCol);
          } else {
            addTok(ScriptTokenType.colon, ':', tokLine, tokCol);
          }
        case '=':
          advance();
          if (peek() == '=') {
            advance();
            addTok(ScriptTokenType.eqEq, '==', tokLine, tokCol);
          } else {
            addTok(ScriptTokenType.eq, '=', tokLine, tokCol);
          }
        case '!':
          advance();
          if (peek() == '=') {
            advance();
            addTok(ScriptTokenType.notEq, '!=', tokLine, tokCol);
          } else {
            addTok(ScriptTokenType.bang, '!', tokLine, tokCol);
          }
        case '<':
          advance();
          if (peek() == '=') {
            advance();
            addTok(ScriptTokenType.ltEq, '<=', tokLine, tokCol);
          } else {
            addTok(ScriptTokenType.lt, '<', tokLine, tokCol);
          }
        case '>':
          advance();
          if (peek() == '=') {
            advance();
            addTok(ScriptTokenType.gtEq, '>=', tokLine, tokCol);
          } else {
            addTok(ScriptTokenType.gt, '>', tokLine, tokCol);
          }
        case '&':
          advance();
          if (peek() == '&') {
            advance();
            addTok(ScriptTokenType.andAnd, '&&', tokLine, tokCol);
          } else {
            throw ScriptCompileException(
              'Unexpected character "&" (did you mean "&&"?).',
              line: tokLine,
              column: tokCol,
            );
          }
        case '|':
          advance();
          if (peek() == '|') {
            advance();
            addTok(ScriptTokenType.orOr, '||', tokLine, tokCol);
          } else {
            throw ScriptCompileException(
              'Unexpected character "|" (did you mean "||"?).',
              line: tokLine,
              column: tokCol,
            );
          }
        default:
          throw ScriptCompileException(
            'Unexpected character "$ch".',
            line: tokLine,
            column: tokCol,
          );
      }
    }

    addTok(ScriptTokenType.eof, '', line, col);
    return tokens;
  }

  static bool _isDigit(String c) =>
      c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;

  static bool _isHexDigit(String c) {
    final code = c.codeUnitAt(0);
    return (code >= 48 && code <= 57) ||
        (code >= 65 && code <= 70) ||
        (code >= 97 && code <= 102);
  }

  static bool _isIdentStart(String c) {
    final code = c.codeUnitAt(0);
    return (code >= 65 && code <= 90) ||
        (code >= 97 && code <= 122) ||
        code == 95;
  }

  static bool _isIdentPart(String c) => _isIdentStart(c) || _isDigit(c);
}

// ---------------------------------------------------------------------------
// AST Nodes
// ---------------------------------------------------------------------------

/// Base class for parsed DSL statements.
sealed class ScriptStmt {
  const ScriptStmt();
}

/// Variable declaration/assignment (`x = expr`) or mutable update (`x := expr`).
class ScriptAssignStmt extends ScriptStmt {
  const ScriptAssignStmt({
    required this.name,
    required this.value,
    this.isReassign = false,
  });

  final String name;
  final ScriptExpr value;
  final bool isReassign;
}

/// Conditional execution block (`if cond { ... } else { ... }`).
class ScriptIfStmt extends ScriptStmt {
  const ScriptIfStmt({
    required this.condition,
    required this.thenBranch,
    this.elseBranch = const <ScriptStmt>[],
  });

  final ScriptExpr condition;
  final List<ScriptStmt> thenBranch;
  final List<ScriptStmt> elseBranch;
}

/// Standalone expression statement (`indicator(...)`, `plot(...)`, etc.).
class ScriptExprStmt extends ScriptStmt {
  const ScriptExprStmt(this.expr);

  final ScriptExpr expr;
}

/// Base class for parsed DSL expressions.
sealed class ScriptExpr {
  const ScriptExpr({required this.line, required this.column});

  final int line;
  final int column;
}

/// Literal constant expression (`double`, `bool`, `String`, `Color`).
class ScriptLiteralExpr extends ScriptExpr {
  const ScriptLiteralExpr(
    this.value, {
    required super.line,
    required super.column,
  });

  final Object? value;
}

/// Identifier or dotted namespace variable reference (e.g. `close`, `color.red`).
class ScriptVarExpr extends ScriptExpr {
  const ScriptVarExpr(
    this.name, {
    required super.line,
    required super.column,
  });

  final String name;
}

/// Unary prefix operation (`-x`, `+x`, `!flag`, `not flag`).
class ScriptUnaryExpr extends ScriptExpr {
  const ScriptUnaryExpr(
    this.op,
    this.operand, {
    required super.line,
    required super.column,
  });

  final String op;
  final ScriptExpr operand;
}

/// Binary arithmetic, comparison, or logical expression.
class ScriptBinaryExpr extends ScriptExpr {
  const ScriptBinaryExpr(
    this.left,
    this.op,
    this.right, {
    required super.line,
    required super.column,
  });

  final ScriptExpr left;
  final String op;
  final ScriptExpr right;
}

/// Ternary conditional expression (`cond ? a : b`).
class ScriptTernaryExpr extends ScriptExpr {
  const ScriptTernaryExpr(
    this.condition,
    this.thenExpr,
    this.elseExpr, {
    required super.line,
    required super.column,
  });

  final ScriptExpr condition;
  final ScriptExpr thenExpr;
  final ScriptExpr elseExpr;
}

/// Historical bar offset indexing (`series[offset]`).
class ScriptIndexExpr extends ScriptExpr {
  const ScriptIndexExpr(
    this.target,
    this.offset, {
    required super.line,
    required super.column,
  });

  final ScriptExpr target;
  final ScriptExpr offset;
}

/// Positional or keyword function call argument.
class ScriptCallArgument {
  const ScriptCallArgument({
    this.name,
    required this.value,
  });

  final String? name;
  final ScriptExpr value;
}

/// Function or namespace directive call (`sma(close, 20)`, `plot(x, title='X')`).
class ScriptCallExpr extends ScriptExpr {
  const ScriptCallExpr(
    this.callee,
    this.args, {
    required super.line,
    required super.column,
  });

  final String callee;
  final List<ScriptCallArgument> args;
}

/// Parsed program AST.
class ScriptProgram {
  const ScriptProgram(this.statements);

  final List<ScriptStmt> statements;
}

/// Recursive-descent parser converting [ScriptToken]s into a [ScriptProgram].
class ScriptParser {
  ScriptParser(this._tokens);

  final List<ScriptToken> _tokens;
  int _pos = 0;

  /// Lexes and parses [source] into a [ScriptProgram].
  static ScriptProgram parseSource(String source) {
    final tokens = ScriptLexer.tokenize(source);
    return ScriptParser(tokens).parse();
  }

  /// Parses the token stream into statements.
  ScriptProgram parse() {
    final statements = <ScriptStmt>[];
    _skipNewlines();
    while (!_isAtEnd) {
      statements.add(_parseStatement());
      _skipNewlines();
    }
    return ScriptProgram(statements);
  }

  bool get _isAtEnd => _peek().type == ScriptTokenType.eof;

  ScriptToken _peek([int offset = 0]) {
    final idx = _pos + offset;
    if (idx >= _tokens.length) return _tokens.last;
    return _tokens[idx];
  }

  ScriptToken _advance() {
    final tok = _peek();
    if (!_isAtEnd) _pos++;
    return tok;
  }

  bool _match(ScriptTokenType type) {
    if (_peek().type != type) return false;
    _advance();
    return true;
  }

  ScriptToken _expect(ScriptTokenType type, String message) {
    if (_peek().type == type) return _advance();
    final t = _peek();
    throw ScriptCompileException(message, line: t.line, column: t.column);
  }

  void _skipNewlines() {
    while (_peek().type == ScriptTokenType.newline) {
      _advance();
    }
  }

  ScriptStmt _parseStatement() {
    if (_match(ScriptTokenType.kwIf)) {
      return _parseIfStatement();
    }

    // Variable assignment (`name = expr`) or mutable reassignment (`name := expr`)
    if (_peek().type == ScriptTokenType.identifier &&
        (_peek(1).type == ScriptTokenType.eq ||
            _peek(1).type == ScriptTokenType.reassign)) {
      final ident = _advance();
      final isReassign = _advance().type == ScriptTokenType.reassign;
      final value = _parseExpression();
      return ScriptAssignStmt(
        name: ident.lexeme,
        value: value,
        isReassign: isReassign,
      );
    }

    final expr = _parseExpression();
    return ScriptExprStmt(expr);
  }

  ScriptIfStmt _parseIfStatement() {
    final condition = _parseExpression();
    final thenBranch = _parseBlockOrSingleStmt();
    _skipNewlines();
    var elseBranch = const <ScriptStmt>[];
    if (_match(ScriptTokenType.kwElse)) {
      elseBranch = _parseBlockOrSingleStmt();
    }
    return ScriptIfStmt(
      condition: condition,
      thenBranch: thenBranch,
      elseBranch: elseBranch,
    );
  }

  List<ScriptStmt> _parseBlockOrSingleStmt() {
    _skipNewlines();
    if (_match(ScriptTokenType.lBrace)) {
      final stmts = <ScriptStmt>[];
      _skipNewlines();
      while (!_isAtEnd && _peek().type != ScriptTokenType.rBrace) {
        stmts.add(_parseStatement());
        _skipNewlines();
      }
      _expect(ScriptTokenType.rBrace, 'Expected "}" after block.');
      return stmts;
    }
    return <ScriptStmt>[_parseStatement()];
  }

  ScriptExpr _parseExpression() => _parseTernary();

  ScriptExpr _parseTernary() {
    final cond = _parseOr();
    if (_match(ScriptTokenType.question)) {
      final thenExpr = _parseExpression();
      _expect(ScriptTokenType.colon, 'Expected ":" in ternary expression.');
      final elseExpr = _parseTernary();
      return ScriptTernaryExpr(
        cond,
        thenExpr,
        elseExpr,
        line: cond.line,
        column: cond.column,
      );
    }
    return cond;
  }

  ScriptExpr _parseOr() {
    var left = _parseAnd();
    while (_peek().type == ScriptTokenType.orOr ||
        _peek().type == ScriptTokenType.kwOr) {
      final op = _advance();
      final right = _parseAnd();
      left = ScriptBinaryExpr(
        left,
        '||',
        right,
        line: op.line,
        column: op.column,
      );
    }
    return left;
  }

  ScriptExpr _parseAnd() {
    var left = _parseEquality();
    while (_peek().type == ScriptTokenType.andAnd ||
        _peek().type == ScriptTokenType.kwAnd) {
      final op = _advance();
      final right = _parseEquality();
      left = ScriptBinaryExpr(
        left,
        '&&',
        right,
        line: op.line,
        column: op.column,
      );
    }
    return left;
  }

  ScriptExpr _parseEquality() {
    var left = _parseComparison();
    while (_peek().type == ScriptTokenType.eqEq ||
        _peek().type == ScriptTokenType.notEq) {
      final op = _advance();
      final right = _parseComparison();
      left = ScriptBinaryExpr(
        left,
        op.lexeme,
        right,
        line: op.line,
        column: op.column,
      );
    }
    return left;
  }

  ScriptExpr _parseComparison() {
    var left = _parseTerm();
    while (_peek().type == ScriptTokenType.lt ||
        _peek().type == ScriptTokenType.ltEq ||
        _peek().type == ScriptTokenType.gt ||
        _peek().type == ScriptTokenType.gtEq) {
      final op = _advance();
      final right = _parseTerm();
      left = ScriptBinaryExpr(
        left,
        op.lexeme,
        right,
        line: op.line,
        column: op.column,
      );
    }
    return left;
  }

  ScriptExpr _parseTerm() {
    var left = _parseFactor();
    while (_peek().type == ScriptTokenType.plus ||
        _peek().type == ScriptTokenType.minus) {
      final op = _advance();
      final right = _parseFactor();
      left = ScriptBinaryExpr(
        left,
        op.lexeme,
        right,
        line: op.line,
        column: op.column,
      );
    }
    return left;
  }

  ScriptExpr _parseFactor() {
    var left = _parseUnary();
    while (_peek().type == ScriptTokenType.star ||
        _peek().type == ScriptTokenType.slash ||
        _peek().type == ScriptTokenType.percent) {
      final op = _advance();
      final right = _parseUnary();
      left = ScriptBinaryExpr(
        left,
        op.lexeme,
        right,
        line: op.line,
        column: op.column,
      );
    }
    return left;
  }

  ScriptExpr _parseUnary() {
    if (_peek().type == ScriptTokenType.minus ||
        _peek().type == ScriptTokenType.plus ||
        _peek().type == ScriptTokenType.bang ||
        _peek().type == ScriptTokenType.kwNot) {
      final op = _advance();
      final operand = _parseUnary();
      final normalized =
          op.type == ScriptTokenType.kwNot ? '!' : op.lexeme;
      return ScriptUnaryExpr(
        normalized,
        operand,
        line: op.line,
        column: op.column,
      );
    }
    return _parsePostfix();
  }

  ScriptExpr _parsePostfix() {
    var expr = _parsePrimary();
    while (_match(ScriptTokenType.lBracket)) {
      final offset = _parseExpression();
      _expect(ScriptTokenType.rBracket, 'Expected "]" after series index.');
      expr = ScriptIndexExpr(
        expr,
        offset,
        line: expr.line,
        column: expr.column,
      );
    }
    return expr;
  }

  ScriptExpr _parsePrimary() {
    final tok = _peek();

    if (_match(ScriptTokenType.number) ||
        _match(ScriptTokenType.color) ||
        _match(ScriptTokenType.string) ||
        _match(ScriptTokenType.boolLiteral) ||
        _match(ScriptTokenType.naLiteral)) {
      return ScriptLiteralExpr(tok.literal, line: tok.line, column: tok.column);
    }

    if (_match(ScriptTokenType.lParen)) {
      final inner = _parseExpression();
      _expect(ScriptTokenType.rParen, 'Expected ")" after expression.');
      return inner;
    }

    if (_match(ScriptTokenType.identifier)) {
      final buf = StringBuffer(tok.lexeme);
      while (_match(ScriptTokenType.dot)) {
        final member = _expect(
          ScriptTokenType.identifier,
          'Expected member identifier after ".".',
        );
        buf.write('.${member.lexeme}');
      }
      final fullName = buf.toString();

      if (_match(ScriptTokenType.lParen)) {
        final args = <ScriptCallArgument>[];
        if (_peek().type != ScriptTokenType.rParen) {
          do {
            if (_peek().type == ScriptTokenType.identifier &&
                _peek(1).type == ScriptTokenType.eq) {
              final argName = _advance().lexeme;
              _advance(); // consume `=`
              args.add(
                ScriptCallArgument(name: argName, value: _parseExpression()),
              );
            } else {
              args.add(ScriptCallArgument(value: _parseExpression()));
            }
          } while (_match(ScriptTokenType.comma));
        }
        _expect(ScriptTokenType.rParen, 'Expected ")" after call arguments.');
        return ScriptCallExpr(
          fullName,
          args,
          line: tok.line,
          column: tok.column,
        );
      }

      return ScriptVarExpr(fullName, line: tok.line, column: tok.column);
    }

    throw ScriptCompileException(
      'Unexpected token "${tok.lexeme.isEmpty ? tok.type.name : tok.lexeme}".',
      line: tok.line,
      column: tok.column,
    );
  }
}
