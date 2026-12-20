import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcalc_express/calculator.dart';

void main() {
  testWidgets('calculator exposes meaningful control and result semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: CalculatorScreen(
          showCalcButtonsDesktop: true,
          themeColor: Colors.red,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Enter Expression'), findsOneWidget);
    expect(find.bySemanticsLabel('Decimal result'), findsOneWidget);
    expect(find.bySemanticsLabel('Hexadecimal result'), findsOneWidget);
    expect(find.bySemanticsLabel('Binary result'), findsOneWidget);
    expect(find.bySemanticsLabel('Floating Point result'), findsOneWidget);
    expect(find.bySemanticsLabel('Copy Decimal result'), findsOneWidget);
    expect(find.bySemanticsLabel('Calculate'), findsWidgets);
    expect(find.bySemanticsLabel('Divide'), findsOneWidget);
    expect(find.bySemanticsLabel('Multiply'), findsOneWidget);
    expect(find.bySemanticsLabel('Decimal point'), findsOneWidget);
    expect(find.bySemanticsLabel('Application menu'), findsOneWidget);
    expect(find.bySemanticsLabel('Close'), findsOneWidget);

    // A name alone is insufficient: keyboard focus must reach the same
    // accessible node that exposes the button's activation action.
    final menu = find.bySemanticsLabel('Application menu');
    for (var step = 0; step < 80; step++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      if (tester
          .getSemantics(menu)
          .getSemanticsData()
          .hasFlag(SemanticsFlag.isFocused)) {
        break;
      }
    }
    final data = tester.getSemantics(menu).getSemanticsData();
    expect(data.hasFlag(SemanticsFlag.isFocusable), isTrue);
    expect(data.hasFlag(SemanticsFlag.isFocused), isTrue);
    expect(data.hasAction(SemanticsAction.tap), isTrue);

    // Result labels must augment the real selectable text, retaining its
    // editing protocol even though results are read-only.
    final decimal = find.bySemanticsLabel('Decimal result');
    await tester.tap(decimal);
    await tester.pump();
    final resultData = tester.getSemantics(decimal).getSemanticsData();
    expect(resultData.hasFlag(SemanticsFlag.isTextField), isTrue);
    expect(resultData.hasFlag(SemanticsFlag.isReadOnly), isTrue);
    expect(resultData.hasFlag(SemanticsFlag.isFocused), isTrue);
    expect(resultData.hasAction(SemanticsAction.setSelection), isTrue);
    semantics.dispose();
  });
}
