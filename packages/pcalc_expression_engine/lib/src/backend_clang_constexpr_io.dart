import 'package:dart_clang_constexpr/dart_clang_constexpr.dart' as clang;

import 'backend.dart';
import 'clang_target.dart';
import 'backend_probe.dart';
import 'clang_diagnostic.dart';
import 'endian_helpers.dart';
import 'bit_helpers.dart';

final class ClangConstexprBackend implements ExpressionBackend {
  ClangConstexprBackend({
    required this.capabilities,
    required this.language,
    required this.target,
  });

  final ClangTarget target;
  final BackendCapabilities capabilities;
  final clang.ClangExpressionLanguage language;
  String _lastError = '';

  @override
  Future<void> initialize() async {
    if (!canUseClangConstexpr) {
      throw UnsupportedError(
        'Clang constexpr is unavailable on this platform.',
      );
    }
    await clang.initializeClangConstexpr();
    // Web initialization already instantiates the evaluator. Native FFI
    // resolves the library on its first call.
    if (!capabilities.isWeb) {
      evaluate('1 + 1');
    }
  }

  @override
  ExpressionEvaluationResult evaluate(String input) {
    try {
      final endian = usesEndianHelpers(input);
      final bits = usesBitHelpers(input);
      if (endian || bits) {
        if (!language.isCxx ||
            language == clang.ClangExpressionLanguage.cpp11 ||
            language == clang.ClangExpressionLanguage.cpp14) {
          throw const clang.ClangEvaluationException(
            'Calculator bit/endian helpers require Clang C++17 or newer.',
          );
        }
        final prelude =
            '${endian ? endianHelperPrelude : ''}\n'
            '${bits ? bitHelperPrelude : ''}';
        input = '[] {\n$prelude\nreturn (\n$input\n);\n}()';
      }
      final result = clang.evaluateClangExpression(
        input,
        language: language,
        lp64: target.lp64,
        bigEndian: target.bigEndian,
      );
      _lastError = '';
      final exact = result.kind == clang.ClangValueKind.floating
          ? null
          : BigInt.tryParse(result.displayText);
      final numeric = result.floatingValue ?? exact?.toDouble();
      if (numeric == null) {
        throw const clang.ClangEvaluationException(
          'Could not read the integer result.',
        );
      }
      return ExpressionEvaluationResult(
        backendKind: BackendKind.clangConstexpr,
        kind: switch (result.kind) {
          clang.ClangValueKind.floating => ExpressionValueKind.floating,
          clang.ClangValueKind.boolean => ExpressionValueKind.boolean,
          clang.ClangValueKind.integer ||
          clang.ClangValueKind.character => ExpressionValueKind.integer,
          clang.ClangValueKind.error => ExpressionValueKind.error,
        },
        displayText: result.displayText,
        numericValue: numeric,
        exactInteger: exact,
        integerValue: exact != null && exact.isValidInt ? exact.toInt() : null,
        bitWidth: result.bitWidth,
        isSigned: result.isSigned,
      );
    } on clang.ClangEvaluationException catch (error) {
      _lastError = clangDiagnostic(input, error.message);
      return ExpressionEvaluationResult(
        backendKind: BackendKind.clangConstexpr,
        kind: ExpressionValueKind.error,
        displayText: _lastError,
        errorMessage: _lastError,
      );
    }
  }

  @override
  String getLastErrorMessage() => _lastError;

  @override
  ExpressionEngineInfo get info => ExpressionEngineInfo(
    kind: BackendKind.clangConstexpr,
    name: 'Clang constexpr',
    description: capabilities.isWeb
        ? 'Typed ${language.displayName} constant expressions through Clang WebAssembly.'
        : 'Typed ${language.displayName} constant expressions through embedded Clang.',
    capabilities: capabilities,
  );
}
