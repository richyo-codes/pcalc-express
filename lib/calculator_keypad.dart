import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pcalc_express/theme_preferences.dart';

class CalcButtonConfig {
  final String displayText;
  final String insertText;
  final String? tooltip;
  final void Function(BuildContext context)? onPressed;

  const CalcButtonConfig({
    required this.displayText,
    String? insertText,
    this.tooltip,
    this.onPressed,
  }) : insertText = insertText ?? displayText;
}

enum _CalcButtonRole {
  number,
  operator,
  programmer,
  utility,
  destructive,
  equals,
}

class CalculatorButton extends StatelessWidget {
  const CalculatorButton({
    super.key,
    required this.config,
    required this.onPressed,
    required this.width,
    required this.height,
    required this.fontSize,
    this.showTooltip = false,
  });

  final CalcButtonConfig config;
  final ValueChanged<CalcButtonConfig> onPressed;
  final double width;
  final double height;
  final double fontSize;
  final bool showTooltip;

  _CalcButtonRole get _role {
    final label = config.displayText;
    if (label == '=') return _CalcButtonRole.equals;
    if (label == 'AC') return _CalcButtonRole.destructive;
    if (const {'DEL', '←', '→', 'SPACE'}.contains(label)) {
      return _CalcButtonRole.utility;
    }
    if (RegExp(r'^\d$').hasMatch(label) || label == '.') {
      return _CalcButtonRole.number;
    }
    if (const {'+', '-', '*', '/', '(', ')'}.contains(label)) {
      return _CalcButtonRole.operator;
    }
    return _CalcButtonRole.programmer;
  }

  String get _semanticsLabel {
    if (config.tooltip?.isNotEmpty ?? false) return config.tooltip!;
    return switch (config.displayText) {
      'AC' => 'Clear all',
      'DEL' => 'Delete previous character',
      '←' => 'Move cursor left',
      '→' => 'Move cursor right',
      'SPACE' => 'Insert space',
      '=' => 'Calculate',
      '/' => 'Divide',
      '*' => 'Multiply',
      '-' => 'Subtract',
      '+' => 'Add',
      '.' => 'Decimal point',
      '(' => 'Left parenthesis',
      ')' => 'Right parenthesis',
      _ => config.displayText,
    };
  }

  ButtonStyle _style(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final role = _role;
    if (isEinkTheme(context)) {
      final equals = role == _CalcButtonRole.equals;
      return FilledButton.styleFrom(
        backgroundColor: equals ? Colors.black : Colors.white,
        foregroundColor: equals ? Colors.white : Colors.black,
        elevation: 0,
        shadowColor: Colors.transparent,
        overlayColor: Colors.transparent,
        minimumSize: const Size(52, 48),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        animationDuration: Duration.zero,
        side: BorderSide(color: Colors.black, width: equals ? 2 : 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      );
    }
    final isDark = colors.brightness == Brightness.dark;
    final (background, foreground) = switch (role) {
      _CalcButtonRole.number => (
        isDark ? colors.surfaceContainerHighest : colors.surfaceContainerLowest,
        colors.onSurface,
      ),
      _CalcButtonRole.operator => (
        isDark ? const Color(0xFF193F40) : const Color(0xFFD3EDE9),
        isDark ? const Color(0xFF96E9DC) : const Color(0xFF105C56),
      ),
      _CalcButtonRole.programmer => (colors.surfaceContainer, colors.onSurface),
      _CalcButtonRole.utility => (
        colors.surfaceContainer,
        colors.onSurfaceVariant,
      ),
      _CalcButtonRole.destructive => (
        Color.alphaBlend(
          colors.error.withValues(alpha: 0.12),
          colors.surfaceContainer,
        ),
        colors.error,
      ),
      _CalcButtonRole.equals => (colors.primary, colors.onPrimary),
    };
    final hover = Color.alphaBlend(
      foreground.withValues(alpha: 0.08),
      background,
    );
    final pressed = Color.alphaBlend(
      foreground.withValues(alpha: 0.16),
      background,
    );
    return FilledButton.styleFrom(
      foregroundColor: foreground,
      elevation: 0,
      minimumSize: const Size(52, 48),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      textStyle: const TextStyle(
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
      animationDuration: usesEinkBehavior(context)
          ? Duration.zero
          : const Duration(milliseconds: 100),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ).copyWith(
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) return pressed;
        if (states.contains(WidgetState.hovered)) return hover;
        return background;
      }),
      side: WidgetStateProperty.resolveWith((states) {
        final focused = states.contains(WidgetState.focused);
        return BorderSide(
          color: focused ? foreground : foreground.withValues(alpha: 0.09),
          width: focused ? 2 : 1,
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget button = FilledButton(
      style: _style(context),
      onPressed: () {
        if (config.onPressed case final callback?) {
          callback(context);
        } else {
          onPressed(config);
        }
      },
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Semantics(
          label: _semanticsLabel,
          excludeSemantics: true,
          child: Text(
            config.displayText,
            style: TextStyle(
              fontSize: switch (_role) {
                _CalcButtonRole.equals => 28,
                _CalcButtonRole.number ||
                _CalcButtonRole.operator => math.max(21, fontSize),
                _CalcButtonRole.utility || _CalcButtonRole.destructive =>
                  config.displayText.length > 1 ? 14 : 21,
                _CalcButtonRole.programmer => math.min(17, fontSize),
              },
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
    if (showTooltip && (config.tooltip?.isNotEmpty ?? false)) {
      button = Tooltip(message: config.tooltip!, child: button);
    }
    return SizedBox(
      width: width,
      height: height,
      child: Focus(
        canRequestFocus: false,
        descendantsAreFocusable: false,
        child: button,
      ),
    );
  }
}

class CalculatorButtonGrid extends StatelessWidget {
  const CalculatorButtonGrid({
    super.key,
    required this.rows,
    required this.columns,
    required this.onPressed,
    required this.compact,
    required this.desktop,
  });

  final List<List<CalcButtonConfig>> rows;
  final int columns;
  final ValueChanged<CalcButtonConfig> onPressed;
  final bool compact;
  final bool desktop;

  static const gap = 8.0;

  static double rowHeight(
    double available,
    int count, {
    required bool compact,
  }) {
    return ((available - gap * (count - 1)) / count).clamp(
      48.0,
      compact ? 88.0 : 62.0,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = rowHeight(
          constraints.maxHeight,
          rows.length,
          compact: compact,
        );
        return ListView.separated(
          padding: EdgeInsets.zero,
          itemCount: rows.length,
          separatorBuilder: (_, _) => const SizedBox(height: gap),
          itemBuilder: (_, index) {
            final row = rows[index];
            final count = math.max(columns, row.length);
            final width = (constraints.maxWidth - gap * (count - 1)) / count;
            return Row(
              children: [
                for (var i = 0; i < row.length; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  CalculatorButton(
                    config: row[i],
                    onPressed: onPressed,
                    width: width,
                    height: height,
                    fontSize: math.min(22, height * .35),
                    showTooltip: desktop,
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}
