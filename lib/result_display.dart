import 'package:flutter/material.dart';
import 'package:pcalc_express/result_format_controls.dart';
import 'package:pcalc_express/theme_preferences.dart';

enum ResultDisplayMode { adaptive, expanded, compact }

class ResultsPanel extends StatelessWidget {
  const ResultsPanel({
    super.key,
    required this.compact,
    required this.decimal,
    required this.hexadecimal,
    required this.binary,
    required this.floatingPoint,
    required this.hasCalculationError,
    required this.selectedLabel,
    required this.onSelectedLabelChanged,
    required this.onDisplayModeChanged,
    required this.onCopy,
    this.copiedLabel,
    this.phoneLayout = false,
  });

  final bool compact;
  final String decimal;
  final String hexadecimal;
  final String binary;
  final String floatingPoint;
  final bool hasCalculationError;
  final String selectedLabel;
  final ValueChanged<String> onSelectedLabelChanged;
  final ValueChanged<ResultDisplayMode> onDisplayModeChanged;
  final void Function(String label, String value) onCopy;
  final String? copiedLabel;
  final bool phoneLayout;

  @override
  Widget build(BuildContext context) {
    if (!compact) {
      return Column(
        children: [
          ResultField(
            label: 'Decimal',
            phoneLayout: phoneLayout,
            shortLabel: 'Dec',
            value: decimal,
            isError: hasCalculationError,
            copied: copiedLabel == 'Decimal',
            onCopy: onCopy,
            labelAction: IconButton(
              tooltip: 'Show one result unit',
              icon: const Icon(Icons.expand_less),
              onPressed: () => onDisplayModeChanged(ResultDisplayMode.compact),
            ),
          ),
          ResultField(
            label: 'Hexadecimal',
            phoneLayout: phoneLayout,
            shortLabel: 'Hex',
            value: hexadecimal,
            copied: copiedLabel == 'Hexadecimal',
            onCopy: onCopy,
          ),
          ResultField(
            label: 'Binary',
            phoneLayout: phoneLayout,
            shortLabel: 'Bin',
            value: binary,
            copied: copiedLabel == 'Binary',
            onCopy: onCopy,
          ),
          ResultField(
            label: 'Floating Point',
            phoneLayout: phoneLayout,
            shortLabel: 'Float',
            value: floatingPoint,
            copied: copiedLabel == 'Floating Point',
            onCopy: onCopy,
          ),
        ],
      );
    }

    final results = <String, String>{
      'Dec': decimal,
      'Hex': hexadecimal,
      'Bin': binary,
      'Float': floatingPoint,
    };
    final selectedValue = results[selectedLabel] ?? '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final label in results.keys)
              ChoiceChip(
                label: Text(label),
                labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                selected: selectedLabel == label,
                onSelected: (_) => onSelectedLabelChanged(label),
              ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.unfold_more),
              tooltip: 'Show all result units',
              onPressed: () => onDisplayModeChanged(ResultDisplayMode.expanded),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ResultField(
          label: selectedLabel,
          value: selectedValue,
          compact: true,
          phoneLayout: phoneLayout,
          isError: hasCalculationError && selectedLabel == 'Dec',
          showLabel: false,
          copied: copiedLabel == selectedLabel,
          onCopy: onCopy,
        ),
      ],
    );
  }
}

class ResultField extends StatelessWidget {
  const ResultField({
    super.key,
    required this.label,
    required this.value,
    required this.onCopy,
    this.compact = false,
    this.isError = false,
    this.showLabel = true,
    this.copied = false,
    this.labelAction,
    this.phoneLayout = false,
    this.shortLabel,
  });

  final String label;
  final String value;
  final bool compact;
  final bool isError;
  final bool showLabel;
  final bool copied;
  final Widget? labelAction;
  final bool phoneLayout;
  final String? shortLabel;
  final void Function(String label, String value) onCopy;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final borderColor = isEinkTheme(context)
        ? Colors.black
        : isError
        ? colorScheme.error
        : const Color(0xFF8A858D);
    final border = OutlineInputBorder(
      borderSide: BorderSide(color: borderColor),
    );
    final enabled = value.isNotEmpty && value != 'Error';
    final valueText = SelectableText(
      value,
      maxLines: 1,
      style: TextStyle(
        fontSize: compact ? 14 : 16,
        fontFeatures: phoneLayout ? const [FontFeature.tabularFigures()] : null,
        color: isError ? colorScheme.error : null,
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(vertical: phoneLayout ? 0 : 4),
      child: Row(
        children: [
          if (showLabel)
            SizedBox(
              width: phoneLayout ? 60 : (compact ? 90 : 110),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      phoneLayout ? shortLabel ?? label : label,
                      semanticsLabel: phoneLayout ? label : null,
                      style: TextStyle(
                        fontSize: compact || phoneLayout ? 14 : 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: MergeSemantics(
              child: Semantics(
                label: '$label result',
                child: phoneLayout
                    ? valueText
                    : InputDecorator(
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            vertical: compact ? 6 : 8,
                            horizontal: compact ? 6 : 8,
                          ),
                          border: border,
                          enabledBorder: border,
                        ),
                        child: valueText,
                      ),
              ),
            ),
          ),
          if (!compact || label == 'Hex' || label == 'Float')
            SizedBox(
              width: 48,
              child: switch (label) {
                'Hex' || 'Hexadecimal' => const HexFormatMenu(),
                'Float' || 'Floating Point' => const FloatPrecisionMenu(),
                _ => labelAction,
              },
            ),
          MergeSemantics(
            child: Semantics(
              label: 'Copy $label result',
              button: true,
              enabled: enabled,
              child: Tooltip(
                message: copied ? '$label result copied' : 'Copy $label result',
                excludeFromSemantics: true,
                child: IconButton(
                  icon: Icon(copied ? Icons.check : Icons.copy, size: 20),
                  onPressed: enabled ? () => onCopy(label, value) : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
