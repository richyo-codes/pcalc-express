export 'src/clang_target.dart' show ClangTarget;
export 'src/backend.dart'
    show
        BackendCapabilities,
        BackendKind,
        ExpressionEvaluationResult,
        ExpressionBackend,
        ExpressionEngineInfo,
        ExpressionValueKind,
        ExpressionSession,
        createExpressionSession,
        backendDebugLoggingEnabled,
        clangLanguage,
        clangTarget,
        setClangTarget,
        getLastErrorMessage,
        initializeTinyExpr,
        selectedBackendInfo,
        resetExpressionSession,
        setBackendPreference,
        setClangLanguage,
        setBackendDebugLoggingEnabled;

export 'package:dart_clang_constexpr/dart_clang_constexpr.dart'
    show ClangExpressionLanguage, selectableClangExpressionLanguages;

export 'src/backend_probe.dart'
    show canUseClangConstexpr, canUseCling, canUseRoot;
export 'src/engine.dart' show evaluateExpression;
export 'src/result_snapshot.dart';
