import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pcalc_express/app_brand.dart';
import 'package:pcalc_express/calculator_keypad.dart';
import 'package:pcalc_express/operator_palette.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pcalc_express/platform_capabilities.dart';
import 'package:pcalc_express/theme_preferences.dart';
import 'package:pcalc_express/input_preferences.dart';
import 'package:pcalc_express/result_preferences.dart';
import 'package:pcalc_express/result_display.dart';
import 'package:pcalc_express/share_expression_dialog.dart';
import 'package:pcalc_express/window_drag_controller.dart';
import 'package:pcalc_express/settings_page.dart';

import 'package:pcalc_expression_engine/pcalc_expression_engine.dart';

import 'feature_flags.dart';
import 'endian_buttons.dart';
import 'container_explorer.dart';

import 'package:pcalc_express/help_screen.dart';

import 'licenses_screen.dart';

import 'package:pcalc_express/format_helper.dart';

part 'notebook.dart';
part 'expression_keypad.dart';

final Uri _sourceCodeUri = Uri.parse(
  'https://github.com/richyo-codes/pcalc-express',
);

final Uri _privacyPolicyUri = Uri.parse(
  'https://richyo-codes.github.io/pcalc-express/privacy.html',
);

class AppScrollBehavior extends MaterialScrollBehavior {
  // Enable drag with mouse/trackpad on desktop (touch already works on mobile)
  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };
}

class _FocusExpressionIntent extends Intent {
  const _FocusExpressionIntent();
}

class _CalculateExpressionIntent extends Intent {
  const _CalculateExpressionIntent();
}

final class _BracketAnalysis {
  const _BracketAnalysis({
    required this.pairs,
    required this.unmatchedOffsets,
    required this.activePair,
  });

  final Map<int, int> pairs;
  final Set<int> unmatchedOffsets;
  final Set<int> activePair;

  bool get hasError => unmatchedOffsets.isNotEmpty;
  bool get hasActivePair => activePair.isNotEmpty;

  String get statusMessage {
    if (unmatchedOffsets.isEmpty) {
      return hasActivePair ? 'Matching brackets' : 'Brackets balanced';
    }
    return unmatchedOffsets.length == 1
        ? 'Unmatched bracket'
        : '${unmatchedOffsets.length} unmatched brackets';
  }

  factory _BracketAnalysis.forText(String text, int cursorOffset) {
    final pairs = <int, int>{};
    final unmatched = <int>{};
    final openings = <({int offset, String character})>[];
    const closingFor = {')': '(', ']': '[', '}': '{'};

    for (var index = 0; index < text.length; index++) {
      final character = text[index];
      if (character == '(' || character == '[' || character == '{') {
        openings.add((offset: index, character: character));
        continue;
      }
      final opening = closingFor[character];
      if (opening == null) continue;
      if (openings.isEmpty || openings.last.character != opening) {
        unmatched.add(index);
        continue;
      }
      final matchedOpening = openings.removeLast();
      pairs[matchedOpening.offset] = index;
      pairs[index] = matchedOpening.offset;
    }
    unmatched.addAll(openings.map((bracket) => bracket.offset));

    final activePair = <int>{};
    final candidates = <int>{
      if (cursorOffset >= 0 && cursorOffset < text.length) cursorOffset,
      if (cursorOffset > 0 && cursorOffset <= text.length) cursorOffset - 1,
    };
    for (final candidate in candidates) {
      final matching = pairs[candidate];
      if (matching != null) {
        activePair.add(candidate);
        activePair.add(matching);
        break;
      }
    }

    return _BracketAnalysis(
      pairs: pairs,
      unmatchedOffsets: unmatched,
      activePair: activePair,
    );
  }
}

final class _BracketHighlightingController extends TextEditingController {
  _BracketHighlightingController({super.text});

  // Consume identifiers and quoted literals as complete tokens so their digits
  // and operator characters do not get highlighted as separate expressions.
  static final _tokens = RegExp(
    r'''(?:"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')|(?:0[xX][0-9a-fA-F]+(?:[uUlL]*)|0[bB][01]+(?:[uUlL]*)|0[oO][0-7]+|(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?[fFuUlL]*)|(?:[a-zA-Z_][a-zA-Z_0-9]*)|(?:[+\-*/%&|^~!=<>?:]+)''',
  );

  _BracketAnalysis get bracketAnalysis => _BracketAnalysis.forText(
    text,
    selection.isValid ? selection.extentOffset : text.length,
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final analysis = bracketAnalysis;
    if (text.isEmpty) return TextSpan(style: style);
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final literalColor = isEinkTheme(context)
        ? Colors.black
        : isDark
        ? const Color(0xFFA6C5B0)
        : const Color(0xFF35634A);
    final operatorColor = isEinkTheme(context)
        ? Colors.black
        : isDark
        ? const Color(0xFF9EBBD7)
        : const Color(0xFF345D86);
    final tokenColors = <int, Color>{};
    for (final token in _tokens.allMatches(text)) {
      final value = token.group(0)!;
      final first = value[0];
      final isLiteral =
          RegExp(r'[0-9.]').hasMatch(first) ||
          first == '"' ||
          first == "'" ||
          value == 'true' ||
          value == 'false';
      final isOperator = RegExp(r'[+\-*/%&|^~!=<>?:]').hasMatch(first);
      if (!isLiteral && !isOperator) continue;
      for (var offset = token.start; offset < token.end; offset++) {
        tokenColors[offset] = isLiteral ? literalColor : operatorColor;
      }
    }
    final composing = value.composing;
    final showComposing =
        withComposing &&
        composing.isValid &&
        !composing.isCollapsed &&
        composing.end <= text.length;
    return TextSpan(
      style: style,
      children: [
        for (var index = 0; index < text.length; index++)
          TextSpan(
            text: text[index],
            style: analysis.unmatchedOffsets.contains(index)
                ? TextStyle(
                    color: colors.error,
                    decoration: TextDecoration.underline,
                    decorationColor: colors.error,
                    decorationStyle: TextDecorationStyle.wavy,
                  )
                : analysis.activePair.contains(index)
                ? TextStyle(
                    color: isDark
                        ? const Color(0xFFA8BED5)
                        : const Color(0xFF294D70),
                    decoration: TextDecoration.underline,
                    decorationColor: isDark
                        ? const Color(0xFF587998)
                        : const Color(0xFF5B7B9B),
                    decorationThickness: 1.5,
                  )
                : TextStyle(
                    color: tokenColors[index],
                    decoration:
                        showComposing &&
                            index >= composing.start &&
                            index < composing.end
                        ? TextDecoration.underline
                        : null,
                  ),
          ),
      ],
    );
  }
}

class HistoryEntry {
  final String expression;
  final String decimal;
  final String hex;
  final String binary;
  final String floatValue;

  const HistoryEntry({
    required this.expression,
    required this.decimal,
    required this.hex,
    required this.binary,
    required this.floatValue,
  });
}

class CalculatorScreen extends StatefulWidget {
  final bool? showCalcButtonsDesktop;
  final MaterialColor? themeColor;
  final int initialPanel;
  const CalculatorScreen({
    super.key,
    this.showCalcButtonsDesktop,
    this.themeColor,
    this.initialPanel = 0,
  }) : assert(initialPanel >= 0 && initialPanel <= 1);

  @override
  _CalculatorScreenState createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final _notebook = _Notebook();

  Future<void> _openNotebook() async {
    if (_notebook.cells.isEmpty) _notebook.add(_controller.text);
    final expression = await Navigator.of(context).push<String>(
      PageRouteBuilder(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) =>
            ScaffoldMessenger(child: _NotebookScreen(notebook: _notebook)),
      ),
    );
    if (!mounted) return;
    if (expression != null) {
      _controller.value = TextEditingValue(
        text: expression,
        selection: TextSelection.collapsed(offset: expression.length),
      );
      _calculateResult();
    }
    _focusExpression();
  }

  void _showAddVariableDialog() {
    final nameController = TextEditingController();
    final valueController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Add Custom Variable'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(labelText: 'Variable Name'),
              ),
              TextField(
                controller: valueController,
                decoration: InputDecoration(labelText: 'Value'),
                keyboardType: TextInputType.numberWithOptions(decimal: true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final name = nameController.text.trim();
                final value = double.tryParse(valueController.text.trim());
                if (name.isNotEmpty && value != null) {
                  // Call FFI to set variable
                  //setCustomVariable(name, value);
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Variable "$name" set to $value')),
                  );
                }
              },
              child: Text('Add'),
            ),
          ],
        );
      },
    );
  }

  bool get _isDesktopPlatform => isDesktopPlatform;
  bool get _usesWideLayoutPlatform =>
      _isDesktopPlatform || (!isAndroid && !isIOS);

  late final _BracketHighlightingController _controller;
  final FocusNode _focusNode = FocusNode(); // Added focus node
  late _BracketAnalysis _bracketAnalysis;
  String decimalResult = "";
  String _rawHexResult = "";
  String get hexResult => formatHexDisplay(
    _rawHexResult,
    groupDigits: hexGroupDigitsNotifier.value,
    showPrefix: hexPrefixNotifier.value,
  );
  String binaryResult = "";
  String floatResult = "";
  double? _lastNumericResult;
  ContainerSnapshot? _containerResult;

  void _refreshFloatPrecision() {
    if (!mounted) return;
    setState(() {
      if (_lastNumericResult != null && floatResult.isNotEmpty) {
        floatResult = formatFloatResult(
          _lastNumericResult!,
          decimalPlaces: floatPrecisionNotifier.value,
        );
      }
    });
  }

  ({String input, String message})? _calculationError;
  List<HistoryEntry> history = [];
  bool showCalcButtons = false;
  bool _expressionExpanded = false;
  double? _expressionEditorHeight;
  String? _copiedResultLabel;
  String _selectedResultLabel = "Dec";
  ResultDisplayMode _resultDisplayMode = ResultDisplayMode.adaptive;

  @override
  void initState() {
    super.initState();

    _controller = _BracketHighlightingController(
      text: expressionFromLaunchUri(Uri.base) ?? '',
    );
    _bracketAnalysis = _controller.bracketAnalysis;
    _controller.addListener(_updateBracketAnalysis);
    useSystemKeyboardNotifier.addListener(_updateInputMode);
    floatPrecisionNotifier.addListener(_refreshFloatPrecision);
    hexGroupDigitsNotifier.addListener(_refreshFloatPrecision);
    hexPrefixNotifier.addListener(_refreshFloatPrecision);

    // Determine if calculator buttons should be shown
    if (isAndroid || isIOS || kIsWeb) {
      showCalcButtons = true;
    } else {
      showCalcButtons = widget.showCalcButtonsDesktop ?? false;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus(); // Set focus to the TextField by default
    });
  }

  @override
  void dispose() {
    useSystemKeyboardNotifier.removeListener(_updateInputMode);
    floatPrecisionNotifier.removeListener(_refreshFloatPrecision);
    hexGroupDigitsNotifier.removeListener(_refreshFloatPrecision);
    hexPrefixNotifier.removeListener(_refreshFloatPrecision);
    _controller.removeListener(_updateBracketAnalysis);
    _notebook.dispose();
    _controller.dispose();
    _focusNode.dispose(); // Dispose of the focus node
    super.dispose();
  }

  Future<void> _copyResult(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) {
      return;
    }

    setState(() => _copiedResultLabel = label);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (mounted && _copiedResultLabel == label) {
      setState(() => _copiedResultLabel = null);
    }
  }

  void _updateInputMode() {
    if (!useSystemKeyboardNotifier.value) {
      SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    }
    setState(() {});
  }

  void _updateBracketAnalysis() {
    final analysis = _controller.bracketAnalysis;
    if (mounted) {
      setState(() {
        _bracketAnalysis = analysis;
        if (_calculationError?.input != _controller.text) {
          _calculationError = null;
        }
      });
    }
  }

  void _clearResult() {
    _controller.clear();

    _focusNode.requestFocus();
  }

  void _focusExpression() {
    if (!_controller.selection.isValid) {
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
    }
    _focusNode.requestFocus();
  }

  void _showCalculationError(String input, String message) {
    setState(() {
      _calculationError = (
        input: input,
        message: message.trim().isEmpty ? 'Invalid expression' : message.trim(),
      );
      _containerResult = null;
      _lastNumericResult = null;
      decimalResult = _rawHexResult = binaryResult = floatResult = '';
    });
  }

  void _calculateResult() {
    String input = _controller.text;

    //final inputProcessed = preprocessExpression(input);

    try {
      final result = evaluateExpression(input);

      if (!result.isError && result.container != null) {
        setState(() {
          _containerResult = result.container;
          _calculationError = null;
          decimalResult = result.displayText;
          _rawHexResult = binaryResult = floatResult = '';
          _lastNumericResult = null;
        });
        return;
      }
      _containerResult = null;

      if (result.isError || !result.hasNumericValue) {
        final errMsg =
            result.errorMessage?.trim() ?? getLastErrorMessage().trim();
        final displayError = errMsg.isEmpty ? result.displayText : errMsg;

        _showCalculationError(input, displayError);
        return;
      }

      final numericValue = result.numericValue!;
      final integerValue =
          result.exactInteger ??
          BigInt.from(result.integerValue ?? numericValue.truncate());
      final bitWidth = result.bitWidth ?? 32;

      setState(() {
        _calculationError = null;
        decimalResult = integerValue.toString();
        _rawHexResult = formatIntegerBytes(
          integerValue,
          radix: 16,
          bitWidth: bitWidth,
          isSigned: result.isSigned ?? true,
        );
        binaryResult = formatIntegerBytes(
          integerValue,
          radix: 2,
          bitWidth: bitWidth,
          isSigned: result.isSigned ?? true,
        );
        _lastNumericResult = numericValue;
        floatResult = formatFloatResult(
          numericValue,
          decimalPlaces: floatPrecisionNotifier.value,
        );
        if (enableHistory) {
          history.add(
            HistoryEntry(
              expression: input,
              decimal: decimalResult,
              hex: hexResult,
              binary: binaryResult,
              floatValue: floatResult,
            ),
          );
        }
      });
    } catch (e) {
      _showCalculationError(input, e.toString());
    }

    _focusNode.requestFocus();
  }

  // Panels of calculator buttons
  bool get _mobileKeypad => MediaQuery.sizeOf(context).width < 600;

  void _reuseHistoryEntry(HistoryEntry entry) {
    _controller.text = entry.expression;
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
    _focusNode.requestFocus();
  }

  void _openHistorySheet() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'History',
                          style: Theme.of(sheetContext).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close history',
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(sheetContext).pop(),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: history.isEmpty
                      ? const Center(
                          heightFactor: 1,
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No calculations yet.\nSuccessful results will appear here during this session.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          itemCount: history.length,
                          itemBuilder: (context, index) {
                            final entry = history[history.length - 1 - index];
                            void reuse() {
                              Navigator.of(sheetContext).pop();
                              _reuseHistoryEntry(entry);
                            }

                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  InkWell(
                                    onTap: reuse,
                                    child: Text(
                                      '${entry.expression} = ${entry.decimal}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 16,
                                    runSpacing: 4,
                                    children: [
                                      Text('Hex  ${entry.hex}'),
                                      Text('Bin  ${entry.binary}'),
                                      Text('Float  ${entry.floatValue}'),
                                    ],
                                  ),
                                  Wrap(
                                    children: [
                                      TextButton.icon(
                                        onPressed: reuse,
                                        icon: const Icon(Icons.replay),
                                        label: const Text('Reuse expression'),
                                      ),
                                      TextButton.icon(
                                        onPressed: () => Clipboard.setData(
                                          ClipboardData(text: entry.decimal),
                                        ),
                                        icon: const Icon(Icons.copy),
                                        label: const Text('Copy result'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                          separatorBuilder: (_, __) => const Divider(height: 8),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _moveCursor(int delta) =>
      _KeypadInput(_controller, _focusNode).moveCursor(delta);

  void _handleCalcButtonTap(CalcButtonConfig button) =>
      _KeypadInput(_controller, _focusNode).press(button, _calculateResult);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final useWideLayout = _usesWideLayoutPlatform;
    final phoneResults = _mobileKeypad;
    final availableHeight =
        size.height - MediaQuery.viewInsetsOf(context).bottom;
    final adaptiveResultsExpanded =
        (useWideLayout && !phoneResults) ||
        (size.width >= 360 &&
            (phoneResults ? availableHeight >= 740 : size.height >= 760));
    final bool useCompactResults = switch (_resultDisplayMode) {
      ResultDisplayMode.adaptive => !adaptiveResultsExpanded,
      ResultDisplayMode.expanded => false,
      ResultDisplayMode.compact => true,
    };
    // Reserve space for the results, window chrome, keypad selector and at
    // least one usable row of keys. Remaining keypad rows can scroll.
    final reservedHeight = showCalcButtons
        ? (useCompactResults ? 400.0 : 520.0)
        : 200.0;
    final maxEditorHeight = math
        .min(availableHeight * 0.6, availableHeight - reservedHeight)
        .clamp(80.0, 480.0)
        .toDouble();
    final defaultEditorHeight = (availableHeight * 0.22)
        .clamp(80.0, math.min(176.0, maxEditorHeight))
        .toDouble();
    final editorHeight = (_expressionEditorHeight ?? defaultEditorHeight).clamp(
      80.0,
      maxEditorHeight,
    );
    void resizeEditor(double delta) {
      setState(() {
        _expressionEditorHeight =
            ((_expressionEditorHeight ?? defaultEditorHeight).clamp(
                      80.0,
                      maxEditorHeight,
                    ) +
                    delta)
                .clamp(80.0, maxEditorHeight)
                .toDouble();
      });
    }

    final Widget inlineClearButton = MergeSemantics(
      child: Semantics(
        label: 'Clear expression',
        button: true,
        child: IconButton(
          icon: const Icon(Icons.delete_sweep_outlined),
          tooltip: 'Clear expression',
          onPressed: _clearResult,
        ),
      ),
    );

    final invalidExpression =
        _bracketAnalysis.hasError || _calculationError != null;
    final expressionBorderColor = isEinkTheme(context)
        ? Colors.black
        : invalidExpression
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.outlineVariant;
    final expressionBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(isEinkTheme(context) ? 4 : 12),
      borderSide: BorderSide(color: expressionBorderColor),
    );

    Widget buildResultsSection(bool compact) {
      if (_containerResult case final snapshot?) {
        return Card(
          child: ListTile(
            title: Text(snapshot.typeName),
            subtitle: Text(
              '${snapshot.totalCount} elements'
              '${snapshot.isTruncated ? ' · partial snapshot' : ''} · Explore contents',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showContainerExplorer(context, snapshot),
          ),
        );
      }
      return ResultsPanel(
        compact: compact,
        phoneLayout: phoneResults,
        decimal: decimalResult,
        hexadecimal: hexResult,
        binary: binaryResult,
        floatingPoint: floatResult,
        selectedLabel: _selectedResultLabel,
        copiedLabel: _copiedResultLabel,
        onSelectedLabelChanged: (label) {
          setState(() => _selectedResultLabel = label);
        },
        onDisplayModeChanged: (mode) {
          setState(() => _resultDisplayMode = mode);
        },
        onCopy: (label, value) => unawaited(_copyResult(label, value)),
      );
    }

    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final showKeypadToggle =
        (_isDesktopPlatform && size.width >= 440) ||
        (kIsWeb && size.width >= 760);
    final keypadToggle = WindowChromeActionButton(
      icon: showCalcButtons
          ? Icons.keyboard_hide_outlined
          : Icons.dialpad_outlined,
      tooltip: showCalcButtons
          ? 'Hide calculator buttons'
          : 'Show calculator buttons',
      onPressed: () => setState(() => showCalcButtons = !showCalcButtons),
    );
    final headerActions = [
      WindowChromeActionButton(
        icon: Icons.view_agenda_outlined,
        tooltip: 'Notebook',
        onPressed: _openNotebook,
      ),
      if (enableHistory)
        WindowChromeActionButton(
          icon: Icons.history,
          tooltip: 'History',
          onPressed: _openHistorySheet,
        ),
      WindowChromeActionButton(
        icon: Icons.share_outlined,
        tooltip: 'Share calculation',
        onPressed: () => showShareExpressionDialog(
          context: context,
          expression: _controller.text,
        ),
      ),
      if (enableCustomVariables)
        WindowChromeActionButton(
          icon: Icons.add,
          tooltip: 'Add Variable',
          onPressed: _showAddVariableDialog,
        ),
      if (!showKeypadToggle) keypadToggle,
      WindowChromeActionButton(
        icon: isDarkTheme
            ? Icons.light_mode_outlined
            : Icons.dark_mode_outlined,
        tooltip: isDarkTheme ? 'Switch to light theme' : 'Switch to dark theme',
        onPressed: () async {
          final mode = isDarkTheme ? AppTheme.light : AppTheme.dark;
          themeModeNotifier.value = mode;
          await saveThemeMode(mode);
        },
      ),
      WindowChromeActionButton(
        icon: Icons.settings,
        tooltip: 'Settings',
        onPressed: () async {
          final previousTarget = clangTarget;
          final result = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (context) => SettingsDialog(
              themeColor: widget.themeColor ?? Colors.red,
              showCalcButtonsDesktop: showCalcButtons,
            ),
          );
          if (!mounted) return;
          if (previousTarget != clangTarget &&
              _controller.text.trim().isNotEmpty) {
            _calculateResult();
          }
          if (result is bool) {
            setState(() {
              showCalcButtons = result;
            });
          }
        },
      ),
      WindowChromeActionButton(
        icon: Icons.help_outline,
        tooltip: 'Help',
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  HelpScreen(themeColor: widget.themeColor ?? Colors.red),
            ),
          );
        },
      ),
      WindowChromeActionButton(
        icon: Icons.info_outline,
        tooltip: 'About',
        onPressed: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Row(
              children: [
                Image.asset(
                  appIconAsset,
                  width: 44,
                  height: 44,
                  excludeFromSemantics: true,
                ),
                const SizedBox(width: 12),
                const Flexible(child: Text(appTitle)),
              ],
            ),
            content: SizedBox(
              width: 320,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(appDescription),
                  const SizedBox(height: 4),
                  Text(
                    'Copyright © 2026 Richard Young',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const Divider(height: 24),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.code),
                    title: const Text('Source code (AGPLv3)'),
                    trailing: const Icon(Icons.open_in_new, size: 16),
                    onTap: () => launchUrl(
                      _sourceCodeUri,
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: const Text('Privacy Policy'),
                    trailing: const Icon(Icons.open_in_new, size: 16),
                    onTap: () => launchUrl(
                      _privacyPolicyUri,
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.description_outlined),
                    title: const Text('Open-source licenses'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const LicensesScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    ];

    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter, control: true):
            _CalculateExpressionIntent(),
        SingleActivator(LogicalKeyboardKey.enter, meta: true):
            _CalculateExpressionIntent(),
        SingleActivator(LogicalKeyboardKey.keyE, control: true):
            _FocusExpressionIntent(),
      },
      child: Actions(
        actions: {
          _CalculateExpressionIntent:
              CallbackAction<_CalculateExpressionIntent>(
                onInvoke: (_) {
                  _calculateResult();
                  return null;
                },
              ),
          _FocusExpressionIntent: CallbackAction<_FocusExpressionIntent>(
            onInvoke: (_) {
              _focusExpression();
              return null;
            },
          ),
        },
        child: FramelessWindowResizeFrame(
          child: Scaffold(
            appBar: WindowChromeHeader(
              title: const AppTitleLabel(),
              backgroundColor: Theme.of(context).colorScheme.surface,
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              actions: [
                if (showKeypadToggle) ...[
                  keypadToggle,
                  const SizedBox(width: 4),
                ],
                MenuAnchor(
                  menuChildren: headerActions.map((action) {
                    final button = action;
                    return MenuItemButton(
                      leadingIcon: Icon(button.icon),
                      onPressed: button.onPressed,
                      child: Text(button.tooltip),
                    );
                  }).toList(),
                  builder: (context, controller, child) =>
                      WindowChromeActionButton(
                        icon: Icons.menu,
                        tooltip: 'Application menu',
                        onPressed: () => controller.isOpen
                            ? controller.close()
                            : controller.open(),
                      ),
                ),
              ],
            ),
            body: SafeArea(
              top: false,
              left: isAndroid,
              right: isAndroid,
              bottom: isAndroid,
              minimum: isAndroid
                  ? const EdgeInsets.fromLTRB(16, 12, 16, 8)
                  : const EdgeInsets.all(16),
              child: Column(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        SizedBox(
                          height: _expressionExpanded ? editorHeight : 56,
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _controller,
                                  focusNode: _focusNode,
                                  decoration: InputDecoration(
                                    border: expressionBorder,
                                    enabledBorder: expressionBorder,
                                    focusedBorder: expressionBorder.copyWith(
                                      borderSide: BorderSide(
                                        color: invalidExpression
                                            ? Theme.of(context)
                                                  .colorScheme
                                                  .error
                                            : Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                        width: 1.5,
                                      ),
                                    ),
                                    floatingLabelStyle: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                    labelText: "Enter Expression",
                                    suffixIcon: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (_bracketAnalysis.hasError ||
                                            _bracketAnalysis.hasActivePair)
                                          Tooltip(
                                            message:
                                                _bracketAnalysis.statusMessage,
                                            child: Icon(
                                              _bracketAnalysis.hasError
                                                  ? Icons.error_outline
                                                  : Icons.link,
                                              color: expressionBorderColor,
                                            ),
                                          ),
                                        if (_expressionExpanded)
                                          MergeSemantics(
                                            child: Semantics(
                                              label: 'Insert newline',
                                              button: true,
                                              child: IconButton(
                                                tooltip: 'Insert newline',
                                                icon: const Icon(
                                                  Icons.keyboard_return,
                                                ),
                                                onPressed: () =>
                                                    _handleCalcButtonTap(
                                                      const CalcButtonConfig(
                                                        displayText: 'Newline',
                                                        insertText: '\n',
                                                      ),
                                                    ),
                                              ),
                                            ),
                                          ),
                                        MergeSemantics(
                                          child: Semantics(
                                            label: _expressionExpanded
                                                ? 'Collapse expression editor'
                                                : 'Expand expression editor',
                                            button: true,
                                            child: IconButton(
                                              tooltip: _expressionExpanded
                                                  ? 'Collapse expression editor'
                                                  : 'Expand expression editor',
                                              icon: Icon(
                                                _expressionExpanded
                                                    ? Icons.unfold_less
                                                    : Icons.unfold_more,
                                              ),
                                              onPressed: () {
                                                setState(() {
                                                  _expressionExpanded =
                                                      !_expressionExpanded;
                                                });
                                                _focusNode.requestFocus();
                                              },
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  style: TextStyle(fontSize: 20),
                                  maxLines: _expressionExpanded ? null : 1,
                                  expands: _expressionExpanded,
                                  textAlignVertical: _expressionExpanded
                                      ? TextAlignVertical.top
                                      : TextAlignVertical.center,
                                  textInputAction: _expressionExpanded
                                      ? TextInputAction.newline
                                      : TextInputAction.done,
                                  keyboardType: useSystemKeyboardNotifier.value
                                      ? (_expressionExpanded
                                            ? TextInputType.multiline
                                            : TextInputType.text)
                                      : TextInputType.none,
                                  showCursor: true,
                                  selectAllOnFocus: false,
                                  enableInteractiveSelection: true,
                                  onTap: () {
                                    if (isAndroid) {
                                      // Keep focus so user can use app keypad
                                      _focusNode.requestFocus();
                                    }
                                  },
                                  onSubmitted: _expressionExpanded
                                      ? null
                                      : (_) => _calculateResult(),
                                ),
                              ),
                              if (!showCalcButtons) ...[
                                const SizedBox(width: 8),
                                inlineClearButton,
                                if (size.width >= 480) ...[
                                  MergeSemantics(
                                    child: Semantics(
                                      label: 'Move cursor left',
                                      button: true,
                                      child: IconButton(
                                        icon: const Icon(Icons.arrow_left),
                                        tooltip: 'Move cursor left',
                                        onPressed: () => _moveCursor(-1),
                                      ),
                                    ),
                                  ),
                                  MergeSemantics(
                                    child: Semantics(
                                      label: 'Move cursor right',
                                      button: true,
                                      child: IconButton(
                                        icon: const Icon(Icons.arrow_right),
                                        tooltip: 'Move cursor right',
                                        onPressed: () => _moveCursor(1),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(width: 4),
                                Tooltip(
                                  message: 'Calculate',
                                  excludeFromSemantics: true,
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(56, 48),
                                      padding: EdgeInsets.zero,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: _calculateResult,
                                    child: const Text(
                                      '=',
                                      semanticsLabel: 'Calculate',
                                      style: TextStyle(fontSize: 26),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (_expressionExpanded)
                          TextFieldTapRegion(
                            child: Semantics(
                              label: 'Expression editor height',
                              value: '${editorHeight.round()} pixels',
                              increasedValue: editorHeight < maxEditorHeight
                                  ? '${math.min(editorHeight + 24, maxEditorHeight).round()} pixels'
                                  : null,
                              decreasedValue: editorHeight > 80
                                  ? '${math.max(editorHeight - 24, 80).round()} pixels'
                                  : null,
                              onIncrease: editorHeight < maxEditorHeight
                                  ? () => resizeEditor(24)
                                  : null,
                              onDecrease: editorHeight > 80
                                  ? () => resizeEditor(-24)
                                  : null,
                              child: Tooltip(
                                message: 'Drag to resize expression editor',
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.resizeUpDown,
                                  child: GestureDetector(
                                    key: const ValueKey(
                                      'expression-resize-handle',
                                    ),
                                    behavior: HitTestBehavior.opaque,
                                    onVerticalDragUpdate: (details) =>
                                        resizeEditor(details.delta.dy),
                                    child: SizedBox(
                                      height: 24,
                                      width: double.infinity,
                                      child: Center(
                                        child: Container(
                                          width: 36,
                                          height: 4,
                                          decoration: BoxDecoration(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .outlineVariant,
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                        else if (_calculationError == null)
                          const SizedBox(height: 16),
                        if (_calculationError case final error?)
                          Semantics(
                            liveRegion: true,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.error_outline,
                                    size: 18,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxHeight: 64,
                                      ),
                                      child: SingleChildScrollView(
                                        primary: false,
                                        child: Text(
                                          error.message,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .error,
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (showCalcButtons)
                          Align(
                            alignment: Alignment.topLeft,
                            child: buildResultsSection(useCompactResults),
                          )
                        else
                          Flexible(
                            fit: FlexFit.tight,
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: buildResultsSection(useCompactResults),
                            ),
                          ),
                        const SizedBox(height: 10),
                        if (showCalcButtons) ...[
                          Expanded(
                            child: _ExpressionKeypad(
                              initialPanel: widget.initialPanel,
                              onPressed: _handleCalcButtonTap,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
