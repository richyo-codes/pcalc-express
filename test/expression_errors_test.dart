import 'package:flutter_test/flutter_test.dart';
import 'package:pcalc_expression_engine/pcalc_expression_engine.dart';

void main() {
  group('Clang expression errors', () {
    final session = ExpressionSession(
      preferredBackend: BackendKind.clangConstexpr,
    );
    setUpAll(session.initialize);

    void checkRejected(String input) {
      final result = session.evaluate(input);
      expect(
        result.isError,
        isTrue,
        reason: 'Accepted "$input" as ${result.displayText}',
      );
      expect(result.errorMessage?.trim(), isNotEmpty, reason: input);
      expect(result.numericValue, isNull, reason: input);
      expect(result.integerValue, isNull, reason: input);
      expect(session.getLastErrorMessage(), result.errorMessage);
      final recovered = session.evaluate('6 * 7');
      expect(
        recovered.integerValue,
        42,
        reason: 'Failed to recover after "$input"',
      );
      expect(session.getLastErrorMessage(), isEmpty);
    }

    const mistakes = <String, List<String>>{
      'missing operands': [
        '',
        '  \n ',
        '1+!',
        '42 +',
        '1 <<',
        '5 ? 1 :',
        '1 + / 2',
        '2 3',
      ],
      'brackets': ['()', '(1 + 2', '1 + 2)', '([3)]', '1 + (2 * )'],
      'numbers': ['0x', '0xGG', '0b102', '1.2.3', '1e+', '09'],
      'invalid arithmetic': ['1 / 0', '42 % 0', '1 << -1', '1u << 32'],
      'unfinished tokens': [
        "'a",
        '1 + /*',
        '1 + // missing operand',
        'unknown_name + 1',
      ],
      'pasted text': ['2 × 3', '3 − 2', '1\u0000+2', '1 + 🐛'],
    };
    for (final group in mistakes.entries) {
      test(group.key, () {
        for (final input in group.value) {
          checkRejected(input);
        }
      });
    }

    test('large shifts report a useful range without compiler internals', () {
      for (final input in ['1 << 32', '1 << 100', '1ULL >> 64', '1 << -1']) {
        final result = session.evaluate(input);
        expect(result.isError, isTrue, reason: input);
        expect(result.displayText.toLowerCase(), contains('shift count'));
        expect(result.displayText, isNot(contains('__dart_clang')));
        expect(result.errorMessage, session.getLastErrorMessage());
      }
      expect(session.evaluate('1ULL << 40').integerValue, 1099511627776);
      expect(session.evaluate('1u << 31').integerValue, 2147483648);
    });

    test('nested expressions and one missing delimiter', () {
      for (final depth in [1, 4, 16, 64]) {
        final expression = '${'(' * depth}0x2A${')' * depth}';
        expect(session.evaluate(expression).integerValue, 42);
        checkRejected(expression.substring(1));
        checkRejected(expression.substring(0, expression.length - 1));
      }
    });

    test('valid unary and binary operator combinations', () {
      for (final entry in {
        '1 + !0': 2,
        '1 - -2': 3,
        '3 * -2': -6,
        '0b1010 << 2 | 2': 42,
        '1 + /* note */ 2': 3,
      }.entries) {
        expect(
          session.evaluate(entry.key).integerValue,
          entry.value,
          reason: entry.key,
        );
      }
    });
  }, skip: !canUseClangConstexpr);
}
