String formatHexResult(
  int intValue, {
  int bitWidth = 32,
  bool isSigned = true,
}) => formatIntegerBytes(
  BigInt.from(intValue),
  radix: 16,
  bitWidth: bitWidth,
  isSigned: isSigned,
);

String formatBinaryResult(
  int intValue, {
  int bitWidth = 32,
  bool isSigned = true,
}) => formatIntegerBytes(
  BigInt.from(intValue),
  radix: 2,
  bitWidth: bitWidth,
  isSigned: isSigned,
);

String formatIntegerBytes(
  BigInt value, {
  required int radix,
  required int bitWidth,
  required bool isSigned,
}) {
  assert(radix == 2 || radix == 16);
  // Preserve the full two's complement for signed negatives. Positive
  // values use the smallest conventional width that contains every bit.
  final maxWidth = bitWidth.clamp(8, 128);
  final compact = [
    8,
    16,
    32,
    64,
    128,
  ].firstWhere((width) => value.bitLength <= width, orElse: () => maxWidth);
  final width = value.isNegative && isSigned
      ? maxWidth
      : compact.clamp(8, maxWidth);
  final stride = radix == 16 ? 2 : 8;
  final digits = value
      .toUnsigned(width)
      .toRadixString(radix)
      .toUpperCase()
      .padLeft(((width + 7) ~/ 8) * stride, '0');
  return [
    for (var i = 0; i < digits.length; i += stride)
      digits.substring(i, i + stride),
  ].join(' ');
}

String formatFloatResult(double value, {int? decimalPlaces = 6}) {
  return decimalPlaces == null
      ? value.toString()
      : value.toStringAsFixed(decimalPlaces);
}

String formatHexDisplay(
  String hex, {
  int groupDigits = 2,
  bool showPrefix = false,
}) {
  final digits = hex.replaceAll(' ', '');
  if (digits.isEmpty) return '';
  final groups = <String>[];
  if (groupDigits > 0) {
    // Group from the least significant end, preserving the original bit width.
    for (var end = digits.length; end > 0; end -= groupDigits) {
      groups.insert(
        0,
        digits.substring((end - groupDigits).clamp(0, end), end),
      );
    }
  } else {
    groups.add(digits);
  }
  return '${showPrefix ? '0x' : ''}${groups.join(' ')}';
}
