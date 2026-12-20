part of 'calculator.dart';

// Owned by the calculator so switching views preserves the worksheet.
class _Notebook {
  final cells = <_Cell>[];
  int runs = 0;
  bool? showKeypad;
  _Cell? selected;

  _Cell add(String text, {int? at}) {
    final cell = _Cell(text);
    cells.insert(at ?? cells.length, cell);
    return cell;
  }

  void dispose() {
    for (final cell in cells) {
      cell.dispose();
    }
  }
}

class _Cell {
  _Cell(String text) : editor = _BracketHighlightingController(text: text);

  final _BracketHighlightingController editor;
  final focus = FocusNode();
  final anchor = GlobalKey();
  int? run;
  ExpressionEvaluationResult? output;
  String? error;
  int radix = 10;

  String get displayedValue {
    final result = output!;
    final exact = result.exactInteger;
    if (exact == null || radix == 10) return result.displayText;
    final digits = formatIntegerBytes(
      exact,
      radix: radix,
      bitWidth: result.bitWidth ?? 32,
      isSigned: result.isSigned ?? true,
    );
    return radix == 2
        ? digits
        : formatHexDisplay(
            digits,
            groupDigits: hexGroupDigitsNotifier.value,
            showPrefix: hexPrefixNotifier.value,
          );
  }

  void reset() {
    run = null;
    output = null;
    error = null;
  }

  void evaluate(int number) {
    reset();
    run = number;
    try {
      final result = evaluateExpression(editor.text);
      if (result.isError) {
        error = result.errorMessage ?? result.displayText;
      } else {
        output = result;
      }
    } catch (exception) {
      error = exception.toString();
    }
  }

  void dispose() {
    editor.dispose();
    focus.dispose();
  }
}

class _NotebookScreen extends StatefulWidget {
  const _NotebookScreen({required this.notebook});
  final _Notebook notebook;

  @override
  State<_NotebookScreen> createState() => _NotebookScreenState();
}

class _NotebookScreenState extends State<_NotebookScreen> {
  _Notebook get book => widget.notebook;
  _Cell get active => book.selected ?? book.cells.first;

  void _select(_Cell cell) {
    if (mounted && active != cell && book.cells.contains(cell)) {
      setState(() => book.selected = cell);
    }
  }

  void _reveal(_Cell cell) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final anchor = cell.anchor.currentContext;
      if (mounted && anchor != null)
        Scrollable.ensureVisible(anchor, alignment: 0.45);
    });
  }

  void _press(CalcButtonConfig button) {
    final cell = active;
    final text = cell.editor.text;
    _KeypadInput(cell.editor, cell.focus).press(button, () => _run(cell));
    if (text != cell.editor.text) {
      setState(cell.reset);
      _reveal(cell);
    }
  }

  void _focus(_Cell cell) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !book.cells.contains(cell)) return;
      cell.focus.requestFocus();
      final context = cell.focus.context;
      if (context != null) Scrollable.ensureVisible(context, alignment: 0.4);
    });
  }

  void _add({int? at, String text = ''}) {
    setState(() => _focus(book.add(text, at: at)));
  }

  void _run(_Cell cell, {bool advance = false}) {
    if (cell.editor.text.trim().isEmpty) {
      cell.focus.requestFocus();
      return;
    }
    setState(() {
      book.selected = cell;
      cell.evaluate(++book.runs);
    });
    if (!advance || cell.error != null) _reveal(cell);
    if (advance && cell.error == null) {
      final next = book.cells.indexOf(cell) + 1;
      if (next == book.cells.length) {
        _add();
      } else {
        _focus(book.cells[next]);
      }
    }
  }

  void _remove(_Cell cell) {
    final index = book.cells.indexOf(cell);
    _Cell? placeholder;
    setState(() {
      book.cells.removeAt(index);
      if (book.cells.isEmpty) placeholder = book.add('');
      if (book.selected == cell)
        book.selected = book.cells[math.min(index, book.cells.length - 1)];
    });
    final text = cell.editor.text;
    cell.dispose();
    if (text.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Cell deleted'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              setState(() {
                final empty = placeholder;
                if (empty != null &&
                    book.cells.contains(empty) &&
                    empty.editor.text.isEmpty) {
                  book.cells.remove(empty);
                  if (book.selected == empty) book.selected = null;
                  empty.dispose();
                }
                final restored =
                    book.add(text, at: math.min(index, book.cells.length))
                      ..run = cell.run
                      ..radix = cell.radix
                      ..output = cell.output
                      ..error = cell.error;
                _focus(restored);
              });
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final media = MediaQuery.of(context);
    final touch = isAndroid || isIOS || kIsWeb || usesEinkBehavior(context);
    final canFit = media.size.height - media.padding.vertical >= 440;
    final showKeys =
        canFit &&
        (book.showKeypad ?? (touch && !useSystemKeyboardNotifier.value));
    return FramelessWindowResizeFrame(
      child: Scaffold(
        appBar: WindowChromeHeader(
          leading: WindowChromeActionButton(
            icon: Icons.arrow_back,
            tooltip: 'Back to calculator',
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            if (canFit)
              WindowChromeActionButton(
                tooltip: showKeys
                    ? 'Hide calculator buttons'
                    : 'Show calculator buttons',
                icon: showKeys
                    ? Icons.keyboard_hide_outlined
                    : Icons.dialpad_outlined,
                onPressed: () {
                  active.focus.unfocus();
                  setState(() => book.showKeypad = !showKeys);
                  _focus(active);
                },
              ),
          ],
          title: const AppTitleLabel(section: 'Notebook'),
          backgroundColor: colors.surface,
          foregroundColor: colors.onSurface,
        ),
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () => _add(),
                          icon: const Icon(Icons.add),
                          label: const Text('Add cell'),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => setState(() {
                            for (final cell in book.cells) {
                              if (cell.editor.text.trim().isNotEmpty) {
                                cell.evaluate(++book.runs);
                              }
                            }
                          }),
                          icon: const Icon(Icons.playlist_play),
                          label: const Text('Run all'),
                        ),
                      ],
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            for (final (index, cell) in book.cells.indexed)
                              _buildCell(cell, index, showKeys),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 20),
                              child: Text(
                                'Cells are independent and kept for this session.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: colors.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (showKeys)
                      SizedBox(
                        height: math.min(
                          480.0,
                          (media.size.height -
                                  media.padding.vertical -
                                  media.viewInsets.bottom) *
                              .55,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TextFieldTapRegion(
                            child: _ExpressionKeypad(onPressed: _press),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCell(_Cell cell, int index, bool showKeys) {
    final colors = Theme.of(context).colorScheme;
    final ink = isEinkTheme(context);
    final number = index + 1;
    final output = cell.output;
    final mono = TextStyle(
      fontFamily: 'monospace',
      color: colors.onSurface,
      fontSize: 16,
      height: 1.5,
    );
    return ListenableBuilder(
      key: cell.anchor,
      listenable: cell.focus,
      builder: (context, child) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: ink ? Colors.white : colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(ink ? 4 : 12),
          border: Border.all(
            color: (showKeys ? active == cell : cell.focus.hasFocus)
                ? colors.primary
                : ink
                ? Colors.black
                : colors.outlineVariant,
          ),
        ),
        child: child,
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.play_arrow_rounded),
                color: colors.primary,
                tooltip: 'Run cell $number',
                onPressed: () => _run(cell),
              ),
              Text(
                '[${cell.run ?? ' '}]',
                style: mono.copyWith(
                  fontSize: 13,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              if (MediaQuery.sizeOf(context).width >= 600)
                Text(
                  'Shift + Enter',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
              PopupMenuButton<String>(
                tooltip: 'Cell $number options',
                popUpAnimationStyle: usesEinkBehavior(context)
                    ? AnimationStyle.noAnimation
                    : null,
                onSelected: (action) {
                  switch (action) {
                    case 'insert':
                      _add(at: index + 1);
                    case 'duplicate':
                      _add(at: index + 1, text: cell.editor.text);
                    case 'calculator':
                      Navigator.pop(context, cell.editor.text);
                    case 'delete':
                      _remove(cell);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'insert', child: Text('Insert below')),
                  PopupMenuItem(
                    value: 'duplicate',
                    child: Text('Duplicate cell'),
                  ),
                  PopupMenuItem(
                    value: 'calculator',
                    child: Text('Open in calculator'),
                  ),
                  PopupMenuItem(value: 'delete', child: Text('Delete cell')),
                ],
              ),
            ],
          ),
          Focus(
            canRequestFocus: false,
            onFocusChange: (focused) {
              if (focused) _select(cell);
            },
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(
                  LogicalKeyboardKey.enter,
                  shift: true,
                ): () =>
                    _run(cell, advance: true),
                const SingleActivator(
                  LogicalKeyboardKey.enter,
                  control: true,
                ): () =>
                    _run(cell),
                const SingleActivator(
                  LogicalKeyboardKey.enter,
                  meta: true,
                ): () =>
                    _run(cell),
              },
              child: TextField(
                controller: cell.editor,
                focusNode: cell.focus,
                style: mono,
                autocorrect: false,
                enableSuggestions: false,
                smartQuotesType: SmartQuotesType.disabled,
                smartDashesType: SmartDashesType.disabled,
                minLines: 1,
                maxLines: null,
                keyboardType: showKeys
                    ? TextInputType.none
                    : TextInputType.multiline,
                decoration: InputDecoration(
                  hintText: 'Enter expression',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                ),
                onChanged: (_) {
                  if (cell.run != null) setState(cell.reset);
                },
              ),
            ),
          ),
          if (cell.run != null) ...[
            const Divider(height: 1),
            Semantics(
              liveRegion: true,
              child: ColoredBox(
                color: colors.surface,
                child: Padding(
                  padding: const EdgeInsets.only(left: 16, top: 4, bottom: 4),
                  child: Row(
                    children: [
                      Icon(
                        cell.error != null
                            ? Icons.error_outline
                            : Icons.subdirectory_arrow_right,
                        size: 18,
                        color: cell.error != null
                            ? colors.error
                            : colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: SelectableText(
                            cell.error ?? cell.displayedValue,
                            style: cell.error != null
                                ? TextStyle(color: colors.error)
                                : mono.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      if (output?.exactInteger != null)
                        PopupMenuButton<int>(
                          tooltip: 'Cell $number number base',
                          initialValue: cell.radix,
                          popUpAnimationStyle: usesEinkBehavior(context)
                              ? AnimationStyle.noAnimation
                              : null,
                          onSelected: (value) =>
                              setState(() => cell.radix = value),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 10, child: Text('Decimal')),
                            PopupMenuItem(
                              value: 16,
                              child: Text('Hexadecimal'),
                            ),
                            PopupMenuItem(value: 2, child: Text('Binary')),
                          ],
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: Center(
                              child: Text(
                                switch (cell.radix) {
                                  16 => 'Hex',
                                  2 => 'Bin',
                                  _ => 'Dec',
                                },
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(color: colors.primary),
                              ),
                            ),
                          ),
                        ),
                      if (output?.container case final snapshot?)
                        IconButton(
                          tooltip: 'Explore contents',
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () =>
                              showContainerExplorer(context, snapshot),
                        )
                      else if (output != null)
                        IconButton(
                          tooltip: 'Copy cell $number result',
                          icon: const Icon(Icons.copy_outlined, size: 18),
                          onPressed: () => Clipboard.setData(
                            ClipboardData(text: cell.displayedValue),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
