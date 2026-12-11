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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        animationDuration: Duration.zero,
        side: BorderSide(color: Colors.black, width: equals ? 2 : 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      );
    }
    final isDark = colors.brightness == Brightness.dark;
    final (background, foreground) = switch (role) {
      _CalcButtonRole.number => (const Color(0xFF454545), Colors.white),
      _CalcButtonRole.operator => (
        isDark ? const Color(0xFF5BE7CF) : const Color(0xFFC9F9ED),
        const Color(0xFF10241F),
      ),
      _CalcButtonRole.programmer => (
        isDark ? const Color(0xFF4B435B) : const Color(0xFFE6DCF7),
        isDark ? Colors.white : const Color(0xFF2A2038),
      ),
      _CalcButtonRole.utility => (const Color(0xFF4A4A4A), Colors.white),
      _CalcButtonRole.destructive => (
        isDark ? const Color(0xFFDC3030) : const Color(0xFFFFDED9),
        isDark ? Colors.white : const Color(0xFF8C1810),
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
      shadowColor: colors.shadow.withValues(alpha: 0.22),
      minimumSize: const Size(52, 48),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
      elevation: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) return 0;
        if (states.contains(WidgetState.hovered)) {
          return role == _CalcButtonRole.equals ? 3 : 2;
        }
        return role == _CalcButtonRole.equals ? 2 : 1;
      }),
      side: WidgetStateProperty.resolveWith((states) {
        final focused = states.contains(WidgetState.focused);
        return BorderSide(
          color: foreground.withValues(
            alpha: focused ? 0.72 : (isDark ? 0.34 : 0.28),
          ),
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
            style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700),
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

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final height =
            ((constraints.maxHeight - gap * (rows.length - 1)) / rows.length)
                .clamp(48.0, compact ? 76.0 : 62.0)
                .toDouble();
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
