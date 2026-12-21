part of 'calculator.dart';

class _KeypadInput {
  const _KeypadInput(this._controller, this._focusNode);
  final TextEditingController _controller;
  final FocusNode _focusNode;

  void moveCursor(int delta) {
    final text = _controller.text;
    final selection = _controller.selection;
    final baseOffset = selection.baseOffset == -1
        ? text.length
        : selection.baseOffset;
    final extentOffset = selection.extentOffset == -1
        ? text.length
        : selection.extentOffset;
    final newOffset = (delta.isNegative ? extentOffset : baseOffset) + delta;
    final clamped = newOffset.clamp(0, text.length);
    _controller.selection = TextSelection.collapsed(offset: clamped);
    _focusNode.requestFocus();
  }

  void press(CalcButtonConfig button, VoidCallback calculate) {
    final label = button.displayText;
    if (label == '←') {
      moveCursor(-1);
      return;
    }
    if (label == '→') {
      moveCursor(1);
      return;
    }
    if (label == '=' || label == 'ANS') {
      calculate();
      return;
    }

    if (label == 'AC') {
      _controller.clear();
      _focusNode.requestFocus();
      return;
    }

    if (label == 'DEL' || label == '<' || label == '⌫') {
      if (_controller.text.isEmpty) {
        return;
      }
      final text = _controller.text;
      final selection = _controller.selection;
      if (selection.start != selection.end) {
        final newText = text.replaceRange(selection.start, selection.end, '');
        _controller.text = newText;
        _controller.selection = TextSelection.collapsed(
          offset: selection.start,
        );
      } else if (selection.start > 0) {
        final newText = text.replaceRange(
          selection.start - 1,
          selection.start,
          '',
        );
        _controller.text = newText;
        _controller.selection = TextSelection.collapsed(
          offset: selection.start - 1,
        );
      }
      _focusNode.requestFocus();
      return;
    }

    final value = _controller.value;
    final text = value.text;
    final selection = value.selection;
    final start = selection.isValid
        ? selection.start.clamp(0, text.length)
        : text.length;
    final end = selection.isValid
        ? selection.end.clamp(start, text.length)
        : start;
    final newText = text.replaceRange(start, end, button.insertText);
    final cursorOffset = start + button.insertText.length;

    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursorOffset),
      composing: TextRange.empty,
    );
    _focusNode.requestFocus();
  }
}

class _ExpressionKeypad extends StatefulWidget {
  const _ExpressionKeypad({this.initialPanel = 0, required this.onPressed});
  final int initialPanel;
  final ValueChanged<CalcButtonConfig> onPressed;

  @override
  State<_ExpressionKeypad> createState() => _ExpressionKeypadState();
}

class _ExpressionKeypadState extends State<_ExpressionKeypad> {
  late int _currentPanel = widget.initialPanel;
  late final _pageController = PageController(initialPage: widget.initialPanel);

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => constraints.maxWidth >= 720
        ? buildWideCalcButtonsBoard()
        : buildCalcButtonsPageView(constraints.maxWidth),
  );

  static const _spaceKey = CalcButtonConfig(
    displayText: 'SPACE',
    insertText: ' ',
    tooltip: 'Insert space',
  );

  List<List<CalcButtonConfig>> _generalPanelForWidth(double width) {
    if (width >= 480) {
      return [
        const [
          CalcButtonConfig(
            displayText: 'AC',
            tooltip: 'Clear the entire expression',
          ),
          CalcButtonConfig(
            displayText: '(',
            tooltip: 'Insert opening parenthesis',
          ),
          CalcButtonConfig(
            displayText: ')',
            tooltip: 'Insert closing parenthesis',
          ),
          CalcButtonConfig(displayText: '←', tooltip: 'Move cursor left'),
          CalcButtonConfig(displayText: '→', tooltip: 'Move cursor right'),
          _spaceKey,
          CalcButtonConfig(
            displayText: 'DEL',
            tooltip: 'Delete the previous character',
          ),
        ],
        [
          const CalcButtonConfig(
            displayText: '0x',
            tooltip: 'Hexadecimal prefix',
          ),
          const CalcButtonConfig(displayText: '0b', tooltip: 'Binary prefix'),
          const CalcButtonConfig(displayText: '<<', tooltip: 'Shift left'),
          const CalcButtonConfig(displayText: '>>', tooltip: 'Shift right'),
          const CalcButtonConfig(displayText: '&', tooltip: 'Bitwise AND'),
          CalcButtonConfig(
            displayText: 'More ▾',
            tooltip: 'Numbers and operators',
            onPressed: (_) => _showOperatorPicker(),
          ),
        ],
        const [
          CalcButtonConfig(displayText: '7'),
          CalcButtonConfig(displayText: '8'),
          CalcButtonConfig(displayText: '9'),
          CalcButtonConfig(displayText: '/'),
          CalcButtonConfig(displayText: '|', tooltip: 'Bitwise OR'),
          CalcButtonConfig(displayText: '^', tooltip: 'Bitwise XOR'),
        ],
        const [
          CalcButtonConfig(displayText: '4'),
          CalcButtonConfig(displayText: '5'),
          CalcButtonConfig(displayText: '6'),
          CalcButtonConfig(displayText: '*'),
          CalcButtonConfig(displayText: '~', tooltip: 'Bitwise NOT'),
          CalcButtonConfig(displayText: '%', tooltip: 'Remainder'),
        ],
        const [
          CalcButtonConfig(displayText: '1'),
          CalcButtonConfig(displayText: '2'),
          CalcButtonConfig(displayText: '3'),
          CalcButtonConfig(displayText: '-'),
          CalcButtonConfig(displayText: '+'),
          CalcButtonConfig(displayText: '0o', tooltip: 'Octal prefix'),
        ],
      ];
    }

    return [
      const [
        CalcButtonConfig(
          displayText: 'AC',
          tooltip: 'Clear the entire expression',
        ),
        CalcButtonConfig(displayText: '←', tooltip: 'Move cursor left'),
        CalcButtonConfig(displayText: '→', tooltip: 'Move cursor right'),
        _spaceKey,
        CalcButtonConfig(
          displayText: 'DEL',
          tooltip: 'Delete the previous character',
        ),
      ],
      [
        const CalcButtonConfig(
          displayText: '(',
          tooltip: 'Insert opening parenthesis',
        ),
        const CalcButtonConfig(
          displayText: ')',
          tooltip: 'Insert closing parenthesis',
        ),
        CalcButtonConfig(
          displayText: 'More ▾',
          tooltip: 'Numbers and operators',
          onPressed: (_) => _showOperatorPicker(),
        ),
        const CalcButtonConfig(displayText: '/', tooltip: 'Divide'),
      ],
      const [
        CalcButtonConfig(displayText: '7'),
        CalcButtonConfig(displayText: '8'),
        CalcButtonConfig(displayText: '9'),
        CalcButtonConfig(displayText: '*'),
      ],
      const [
        CalcButtonConfig(displayText: '4'),
        CalcButtonConfig(displayText: '5'),
        CalcButtonConfig(displayText: '6'),
        CalcButtonConfig(displayText: '-'),
      ],
      const [
        CalcButtonConfig(displayText: '1'),
        CalcButtonConfig(displayText: '2'),
        CalcButtonConfig(displayText: '3'),
        CalcButtonConfig(displayText: '+'),
      ],
    ];
  }

  List<CalcButtonConfig> get _bitwiseOperators => const [
    CalcButtonConfig(displayText: '&', tooltip: 'Bitwise AND'),
    CalcButtonConfig(displayText: '|', tooltip: 'Bitwise OR'),
    CalcButtonConfig(displayText: '^', tooltip: 'Bitwise XOR'),
    CalcButtonConfig(displayText: '~', tooltip: 'Bitwise NOT'),
  ];

  List<CalcButtonConfig> get _logicalOperators => const [
    CalcButtonConfig(displayText: '&&', tooltip: 'Logical AND'),
    CalcButtonConfig(displayText: '||', tooltip: 'Logical OR'),
    CalcButtonConfig(displayText: '!', tooltip: 'Logical NOT'),
    CalcButtonConfig(displayText: '!=', tooltip: 'Not equal comparison'),
  ];

  List<CalcButtonConfig> get _hexDigitButtons => const [
    CalcButtonConfig(displayText: 'A', tooltip: 'Hexadecimal digit A'),
    CalcButtonConfig(displayText: 'B', tooltip: 'Hexadecimal digit B'),
    CalcButtonConfig(displayText: 'C', tooltip: 'Hexadecimal digit C'),
    CalcButtonConfig(displayText: 'D', tooltip: 'Hexadecimal digit D'),
    CalcButtonConfig(displayText: 'E', tooltip: 'Hexadecimal digit E'),
    CalcButtonConfig(displayText: 'F', tooltip: 'Hexadecimal digit F'),
  ];

  List<CalcButtonConfig> get _prefixButtons => const [
    CalcButtonConfig(displayText: '0x', tooltip: 'Hexadecimal prefix'),
    CalcButtonConfig(displayText: '0b', tooltip: 'Binary prefix'),
    CalcButtonConfig(displayText: '0o', tooltip: 'Octal prefix'),
  ];

  List<List<CalcButtonConfig>> _compactProgrammerPanel() {
    return [
      [..._hexDigitButtons.take(4)],
      [..._hexDigitButtons.skip(4), ..._prefixButtons.take(2)],
      [
        ..._prefixButtons.skip(2),
        const CalcButtonConfig(
          displayText: 'ANS',
          tooltip: 'Reuse the previous answer',
        ),
        ..._bitwiseOperators.take(2),
      ],
      [
        ..._bitwiseOperators.skip(2),
        const CalcButtonConfig(displayText: '!', tooltip: 'Logical NOT'),
        const CalcButtonConfig(displayText: ',', tooltip: 'Separate arguments'),
      ],
      [
        const CalcButtonConfig(displayText: '<<', tooltip: 'Shift left'),
        const CalcButtonConfig(displayText: '>>', tooltip: 'Shift right'),
        const CalcButtonConfig(displayText: 'MOD', tooltip: 'Modulo operation'),
        const CalcButtonConfig(
          displayText: '%',
          tooltip: 'Percentage operator',
        ),
      ],
      [
        const CalcButtonConfig(displayText: 'POW', tooltip: 'Power function'),
        const CalcButtonConfig(displayText: '&&', tooltip: 'Logical AND'),
        const CalcButtonConfig(displayText: '||', tooltip: 'Logical OR'),
        const CalcButtonConfig(
          displayText: '!=',
          tooltip: 'Not equal comparison',
        ),
      ],
    ];
  }

  List<List<CalcButtonConfig>> get _wideProgrammerRows => [
    _hexDigitButtons,
    [
      ..._prefixButtons,
      const CalcButtonConfig(
        displayText: 'ANS',
        tooltip: 'Reuse the previous answer',
      ),
    ],
    [
      ..._bitwiseOperators,
      const CalcButtonConfig(displayText: '<<', tooltip: 'Shift left'),
      const CalcButtonConfig(displayText: '>>', tooltip: 'Shift right'),
    ],
    _logicalOperators,
    const [
      CalcButtonConfig(displayText: 'MOD', tooltip: 'Modulo operation'),
      CalcButtonConfig(displayText: '%', tooltip: 'Percentage operator'),
      CalcButtonConfig(displayText: 'POW', tooltip: 'Power function'),
    ],
  ];

  Widget buildPageSelector() {
    final colors = Theme.of(context).colorScheme;
    final eink = usesEinkBehavior(context);
    const panels = ['General', 'Programmer'];
    return Row(
      children: [
        for (var index = 0; index < panels.length; index++)
          Expanded(
            child: Semantics(
              selected: _currentPanel == index,
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: _currentPanel == index
                      ? colors.primary
                      : colors.onSurfaceVariant,
                  padding: EdgeInsets.zero,
                  shape: const RoundedRectangleBorder(),
                ),
                onPressed: () {
                  if (eink) {
                    _pageController.jumpToPage(index);
                  } else {
                    _pageController.animateToPage(
                      index,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                    );
                  }
                },
                child: AnimatedContainer(
                  duration: eink
                      ? Duration.zero
                      : const Duration(milliseconds: 140),
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: _currentPanel == index
                            ? colors.primary
                            : colors.outlineVariant,
                        width: _currentPanel == index ? 3 : 1,
                      ),
                    ),
                  ),
                  child: Text(
                    panels[index],
                    style: TextStyle(
                      fontWeight: _currentPanel == index
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget buildCalcButtonsPageView(double width) {
    final general = _generalPanelForWidth(width);
    final buttonPanels = [
      general,
      [_generalPanelForWidth(376).first, ..._compactProgrammerPanel()],
    ];
    return Column(
      children: [
        buildPageSelector(),
        const SizedBox(height: 8),
        Expanded(
          child: _keypadWithFooter(
            programmer: _currentPanel == 1,
            compact: true,
            grid: PageView.builder(
              physics: usesEinkBehavior(context)
                  ? const NeverScrollableScrollPhysics()
                  : null,
              controller: _pageController,
              itemCount: buttonPanels.length,
              onPageChanged: (index) {
                setState(() {
                  _currentPanel = index;
                });
              },
              itemBuilder: (context, index) {
                return buildCalcButtonsPanel(
                  buttonPanels[index],
                  isCompactLayout: true,
                  includeHexDigits: index == 0,
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _keypadWithFooter({
    required Widget grid,
    bool programmer = false,
    bool compact = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep the last row stationary when switching to a longer panel.
        final height = CalculatorButtonGrid.rowHeight(
          constraints.maxHeight,
          6, // Five General rows plus the pinned footer.
          compact: compact,
        );
        return Column(
          children: [
            // The wide grid stops growing at five full rows. Keep the
            // footer next to the digits even when the window is taller.
            if (compact)
              Expanded(child: grid)
            else
              Flexible(
                child: SizedBox(
                  height: 5 * height + 4 * CalculatorButtonGrid.gap,
                  child: grid,
                ),
              ),
            const SizedBox(height: CalculatorButtonGrid.gap),
            _buildKeypadFooter(height, programmer: programmer),
          ],
        );
      },
    );
  }

  Widget _buildKeypadFooter(double height, {required bool programmer}) {
    final keys = [
      CalcButtonConfig(displayText: programmer ? '(' : '0'),
      CalcButtonConfig(displayText: programmer ? ')' : '.'),
      const CalcButtonConfig(displayText: '=', tooltip: 'Calculate'),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final unit = (constraints.maxWidth - 24) / 4;
        return Row(
          children: [
            for (var i = 0; i < keys.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              buildStandaloneCalcButton(
                keys[i],
                width: i == 2 ? unit * 2 + 8 : unit,
                height: height,
                fontSize: 22,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget buildWideCalcButtonsBoard() {
    final heading = Theme.of(context).textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w600,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 368,
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text('General', style: heading),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _keypadWithFooter(
                  grid: buildCalcButtonsPanel(
                    _generalPanelForWidth(376),
                    isCompactLayout: false,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Programmer', style: heading),
                const SizedBox(height: 8),
                for (final row in _wideProgrammerRows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final key in row)
                          buildStandaloneCalcButton(
                            key,
                            width: 48,
                            height: 48,
                            fontSize: 17,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showOperatorPicker() {
    showOperatorPalette(
      context: context,
      groups: <String, List<CalcButtonConfig>>{
        'Numbers': [
          ..._prefixButtons,
          ..._hexDigitButtons,
          const CalcButtonConfig(
            displayText: 'ANS',
            tooltip: 'Reuse the previous answer',
          ),
        ],
        'Bitwise': [
          ..._bitwiseOperators,
          const CalcButtonConfig(displayText: '<<', tooltip: 'Shift left'),
          const CalcButtonConfig(displayText: '>>', tooltip: 'Shift right'),
        ],
        'Logic': _logicalOperators,
        if (selectedBackendInfo().kind == BackendKind.clangConstexpr &&
            const [
              ClangExpressionLanguage.cpp,
              ClangExpressionLanguage.cpp17,
              ClangExpressionLanguage.cpp20,
              ClangExpressionLanguage.cpp23,
            ].contains(clangLanguage))
          'Endian': endianButtons,
        'Math': const [
          CalcButtonConfig(displayText: '%', tooltip: 'Remainder'),
          CalcButtonConfig(displayText: '(', tooltip: 'Opening parenthesis'),
          CalcButtonConfig(displayText: ')', tooltip: 'Closing parenthesis'),
          CalcButtonConfig(displayText: ',', tooltip: 'Separate arguments'),
        ],
      },
      onSelected: widget.onPressed,
    );
  }

  Widget buildStandaloneCalcButton(
    CalcButtonConfig button, {
    required double width,
    required double height,
    required double fontSize,
  }) {
    return CalculatorButton(
      config: button,
      onPressed: widget.onPressed,
      width: width,
      height: height,
      fontSize: fontSize,
      showTooltip: isDesktopPlatform,
    );
  }

  Widget buildCalcButtonsPanel(
    List<List<CalcButtonConfig>> rows, {
    required bool isCompactLayout,
    bool includeHexDigits = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Add a hex row only when all rows retain comfortable targets.
        final minimumRowHeight = 48 * MediaQuery.textScalerOf(context).scale(1);
        final showHexDigits =
            includeHexDigits &&
            constraints.maxWidth >= 480 &&
            constraints.maxHeight >=
                (rows.length + 1) * minimumRowHeight + rows.length * 8;
        var visibleRows = rows;
        if (showHexDigits) {
          visibleRows = [rows.first, _hexDigitButtons, ...rows.skip(1)];
        } else if (includeHexDigits &&
            constraints.maxWidth < 480 &&
            constraints.maxHeight < rows.length * 48 + (rows.length - 1) * 8) {
          // Give the three digit rows first access to the short viewport.
          visibleRows = [...rows.skip(2), ...rows.take(2)];
        }
        return CalculatorButtonGrid(
          rows: visibleRows,
          columns: rows[1].length,
          onPressed: widget.onPressed,
          compact: isCompactLayout,
          desktop: isDesktopPlatform,
        );
      },
    );
  }
}
