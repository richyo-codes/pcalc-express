import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcalc_express/backend_preferences.dart';
import 'package:pcalc_express/settings_page.dart';
import 'package:pcalc_expression_engine/pcalc_expression_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('missing or unknown model falls back to little-endian ILP32', () async {
    SharedPreferences.setMockInitialValues({'clangTarget': 'unknown'});
    expect(await loadClangTarget(), ClangTarget.little32);
  });

  group('Clang targets', () {
    test('model changes affect only the selected session', () async {
      final session = ExpressionSession(
        preferredBackend: BackendKind.clangConstexpr,
      );
      await session.initialize();
      for (final target in [...ClangTarget.values, ClangTarget.little32]) {
        session.setClangTarget(target);
        int? value(String input) => session.evaluate(input).integerValue;
        final wide = session.evaluate('0x8000000000000001ULL');
        expect(wide.exactInteger, BigInt.parse('9223372036854775809'));
        expect(value('sizeof(long)'), target.lp64 ? 8 : 4);
        expect(value('sizeof(void*)'), target.lp64 ? 8 : 4);
        expect(value('sizeof(double)'), 8);
        expect(value('sizeof(int)'), 4);
        expect(session.evaluate('1L << 40').isError, !target.lp64);
        expect(value('htons(0x1234)'), target.bigEndian ? 0x1234 : 0x3412);
        expect(
          value('htole32(0x12345678)'),
          target.bigEndian ? 0x78563412 : 0x12345678,
        );
        expect(value('bswap16(0x1234)'), 0x3412);
        expect(value('ntohl(htonl(42))'), 42);
        expect(clangTarget, ClangTarget.little32);
      }
    });
    testWidgets('settings persist width and byte order independently', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(() => setClangTarget(ClangTarget.little32));
      await tester.pumpWidget(
        const MaterialApp(
          home: SettingsDialog(
            themeColor: Colors.red,
            showCalcButtonsDesktop: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Advanced'));
      await tester.tap(find.text('Advanced'));
      await tester.pumpAndSettle();
      for (final label in ['64-bit long and pointers', 'Big-endian']) {
        final toggle = find.text(label);
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
      }
      expect(clangTarget, ClangTarget.big64);
      expect(await loadClangTarget(), ClangTarget.big64);
    });
  }, skip: !canUseClangConstexpr);
}
