import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcalc_express/calculator.dart';
import 'package:pcalc_express/input_preferences.dart';
import 'package:pcalc_express/theme_preferences.dart';

Future<void> openNotebook(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Application menu'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Notebook'));
  await tester.pumpAndSettle();
}

Future<void> start(WidgetTester tester, {bool eink = false}) async {
  await tester.binding.setSurfaceSize(const Size(360, 740));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: eink ? buildEinkTheme() : buildAppDarkTheme(),
      home: const CalculatorScreen(themeColor: Colors.red),
    ),
  );
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), '6 * 7');
  await openNotebook(tester);
}

void main() {
  testWidgets('touch keypad edits and runs only the selected notebook cell', (
    tester,
  ) async {
    final previous = useSystemKeyboardNotifier.value;
    addTearDown(() => useSystemKeyboardNotifier.value = previous);
    useSystemKeyboardNotifier.value = false;
    await start(tester, eink: true);
    final fields = find.byType(TextField);
    expect(
      tester.widget<TextField>(fields.first).keyboardType,
      TextInputType.none,
    );
    Future<void> press(String label) async {
      await tester.tap(find.widgetWithText(FilledButton, label).hitTestable());
      await tester.pumpAndSettle();
    }

    await press('=');
    await tester.tap(find.text('Add cell'));
    await tester.pumpAndSettle();
    await press('8');
    await press('+');
    await press('7');
    await press('=');
    expect(find.text('15'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    await tester.ensureVisible(fields.first);
    await tester.tap(fields.first);
    await tester.pumpAndSettle();
    await press('AC');
    expect(find.text('42'), findsNothing);
    expect(tester.widget<TextField>(fields.last).controller!.text, '8+7');
    await tester.tap(find.byTooltip('Hide calculator buttons'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(fields.first).keyboardType,
      TextInputType.multiline,
    );
    expect(find.text('15'), findsOneWidget);
  });

  testWidgets(
    'notebook keeps calculator input, independent results and errors',
    (tester) async {
      await start(tester);
      final fields = find.byType(TextField);
      expect(tester.widget<TextField>(fields).controller!.text, '6 * 7');
      await tester.tap(find.text('Add cell'));
      await tester.pumpAndSettle();
      await tester.enterText(fields.last, '1+!');
      await tester.tap(find.text('Run all'));
      await tester.pumpAndSettle();
      expect(find.text('42'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      await tester.enterText(fields.last, '0xAA | 0x55');
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.error_outline), findsNothing);
      await tester.tap(find.byTooltip('Run cell 2'));
      await tester.pumpAndSettle();
      expect(find.text('255'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to calculator'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(fields).controller!.text, '6 * 7');
      await openNotebook(tester);
      expect(find.text('255'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      await tester.tap(find.byTooltip('Cell 2 number base'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hexadecimal'));
      await tester.pumpAndSettle();
      expect(find.text('FF'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      await tester.tap(find.byTooltip('Cell 2 options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open in calculator'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(fields).controller!.text, '0xAA | 0x55');
    },
  );

  testWidgets('Shift Enter runs and advances, delete can be undone on e-ink', (
    tester,
  ) async {
    await start(tester, eink: true);
    final fields = find.byType(TextField);
    await tester.tap(fields.first);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(find.text('42'), findsOneWidget);
    expect(fields, findsNWidgets(2));
    expect(tester.widget<TextField>(fields.last).focusNode!.hasFocus, isTrue);
    await tester.tap(find.byTooltip('Cell 1 options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete cell'));
    await tester.pumpAndSettle();
    expect(fields, findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(fields.first).controller!.text, '6 * 7');
  });
}
