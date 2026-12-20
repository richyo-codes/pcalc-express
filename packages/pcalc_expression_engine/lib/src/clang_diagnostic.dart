// Older native and browser builds only return the generated declaration error.
// Keep the hint conditional: a larger expression may fail outside the shift.
String clangDiagnostic(String input, String message) {
  final shift = RegExp(
    r"^shift count (\d+) >= width of type '.+' \((\d+) bits\)",
  ).firstMatch(message);
  if (shift != null) {
    final width = int.parse(shift[2]!);
    return 'Shift count ${shift[1]} is too large for a $width-bit value. '
        'Use 0 to ${width - 1}.';
  }
  if (message.startsWith('negative shift count')) {
    return 'Shift count cannot be negative.';
  }
  if (message.contains('__dart_clang_constexpr_result') ||
      message.contains('__pcalc_result')) {
    if (input.contains('<<') || input.contains('>>')) {
      return 'Cannot evaluate this expression. Check the shift count '
          '(0–31 for 32-bit values, 0–63 for 64-bit values).';
    }
    return 'This expression cannot be evaluated as a constant.';
  }
  return message;
}
