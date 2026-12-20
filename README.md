# PCalc Express

A programmer's calculator for C/C++ expressions. Cast values, shift bits, work
with hex and binary, and see the result in four number formats at once.

**[Open the calculator](https://richyo-codes.github.io/pcalc-express/)** — runs in
your browser with WebAssembly. **[Try E-ink mode](https://richyo-codes.github.io/pcalc-express/?theme=eink)** for a high-contrast layout with reduced motion.

## Notebook mode

Choose **Notebook** in the application menu to compare several calculations.
The first cell starts with your current expression. Run one cell with its play
button or use **Run all**. Tap **Dec** beside an integer result to switch that
cell to hex or binary.

On touch devices, tap a cell and use the **General** or **Programmer** keypad.
Press **=** to run just that cell. The toolbar button hides the keypad when
you want to see more results. Notebook follows **Settings → Use system keyboard**.

<p>
  <img src="test/screenshots/calculator_notebook_touch.png" alt="Notebook with two calculations and the General keypad open under the selected cell" height="540">
  <img src="test/screenshots/calculator_notebook.png" alt="Four notebook results showing a bit mask, a byte swap, a 64-bit shift and floating-point division" height="540">
</p>

- **Shift+Enter** runs the cell and advances to the next one.
- **Ctrl+Enter** or **⌘+Enter** runs the cell in place.
- **Open in calculator** sends one expression back to the keypad.

Cells run independently. Switching views keeps your work for the current
session. Closing the app or refreshing the browser clears the notebook.

## On Android e-book readers

Keep a calculator alongside your technical books. Enter hex values, masks, and
bit shifts on the built-in keypad without opening the Android keyboard. The
E-ink theme uses black text on white, outlined keys, and a solid **=** key.
Tap **General** or **Programmer** to switch panels without a sliding animation.

On compatible Android readers, pcalc checks for BOOX, Likebook, and Meebook
device names and starts in E-ink mode if you haven’t saved a theme. You can
also select **Settings → Theme → E-ink** on any device. To keep the keypad
in view, turn off **Settings → Use system keyboard**.

<img src="test/screenshots/calculator_ereader_eink.png" alt="E-ink mode in a portrait reader layout showing 0xAA00 | 0x55 as AA 55, with outlined keys and a wide black equals key" width="400">

## On desktop and phone

<img src="test/screenshots/calculator_desktop_recursive_lambda.png" alt="PCalc Express evaluating a multiline recursive C++ factorial lambda, showing 3628800 with a compact 32-bit display" width="960">

The [recursive factorial example](test/fixtures/recursive_factorial.cpp)
evaluates `10!` entirely at compile time.

<img src="test/screenshots/calculator_phone_embedded_bits.png" alt="PCalc Express evaluating an embedded-style bit pattern expression, showing 43605, hexadecimal AA 55, and binary 10101010 01010101" width="393">

Combine two bytes with `0xAA00 | 0x55` to get `0xAA55`.

## Built for expressions

Powered by [Clang constexpr](https://github.com/richyo-codes/clang-constexpr.dart),
PCalc Express uses C/C++ constant-expression rules, including casts, bitwise
operations, character literals, and constexpr-capable C++ lambdas. Choose your language
standard in **Settings → Advanced**.

| Try this | Result |
| --- | --- |
| `(0xFF << 8) \| 0xA5` | `65445` (`0xFFA5`) |
| `(unsigned char)255` | `255`, with an 8-bit result type |
| `static_cast<int>(3.75)` | `3` in C++ mode |
| `0b1010 ^ 0b0011` | `9` |
| `'A' + 1` | `66` |
| `7 / 2` / `7.0 / 2` | `3` / `3.5` |

Decimal, hexadecimal, binary, and floating-point results each have a copy button.
Integer width and signedness follow the result type supplied by the evaluator.
Use the control beside Hex to choose byte/word spacing or a `0x` prefix.
The Float precision menu offers Auto or 0, 2, 4, 6, 8, or 12 decimal places.
Formatting choices are saved, update the current result without recalculating,
and apply when copying the display.
`^` means XOR; shifts require integers. Standard-library headers and functions
are not generally available.
Invoked lambdas can contain local variables, loops, and recursion when permitted
by the selected C++ standard. Top-level declarations and preprocessor directives
are not accepted; results must be numeric constant expressions.

## Made for editing

- **Enter** or **=** calculates; **Ctrl+E** focuses the expression.
- Expand the expression editor for multiple lines. **Enter** inserts a newline
  while expanded; **Ctrl+Enter** (or **⌘+Enter**) calculates. A newline button
  is available when using the calculator keypad. Drag the grip below the expanded
  editor to resize it. Collapse keeps your text and chosen height.
- The keypad inserts at the cursor. **←/→**, **DEL**, and **AC** handle editing.
- General includes **SPACE** beside the parentheses. **More ▾** opens a centered
  operator palette with Numbers, Bitwise, Logic, and Math categories.
- Syntax coloring and bracket matching help you read nested expressions.
- Expand or collapse result units and
  switch between light and dark themes from the application menu.
- **Settings → Use system keyboard** lets you choose the phone keyboard or the
  calculator keypad. Your choice is saved; physical keyboards remain usable.
- Screen readers receive named expression, result, keypad, application, and
  window controls. See the [accessibility guide](docs/accessibility.md) for
  widget tests and real GTK4/AT-SPI validation.

Clang is the preferred evaluator where available. Optional backends have their
own syntax and platform requirements.
See the [standard-library support tracker](docs/STANDARD_LIBRARY_SUPPORT.md)
for current calculator helpers, missing libc/libc++ APIs, and verification status.

## Development

For portable environments and isolated agent branches, start with the
[task workspace guide](docs/TASK_WORKSPACES.md): one devcontainer configuration
for local Docker, a remote server, or Codespaces.

See the [development guide](docs/DEVELOPMENT.md) for local builds, tests,
screenshots, and GitHub Pages deployment, or [Flatpak packaging](docs/FLATPAK.md)
for Linux installation and packaging details.
Keypad changes should follow the [calculator keypad design guide](docs/KEYPAD_DESIGN.md).

## Credits and license

Inspired by [AnalogX PCalc](https://www.analogx.com/contents/download/programming/pcalc/freeware.htm).
Built with Flutter and [LLVM/Clang](https://llvm.org/), with
[TinyExpr++](https://github.com/Blake-Madden/tinyexpr-plusplus) retained as an
alternative evaluator.

Licensed under [GNU AGPLv3](LICENSE), version 3 only. Dependencies retain their
respective licenses.
