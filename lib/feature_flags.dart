/// Enables the unfinished custom-variable UI for development only.
const bool enableCustomVariables = bool.fromEnvironment(
  'PCALC_ENABLE_VARIABLES',
);

/// Enables session history while its interface is being redesigned.
const bool enableHistory = bool.fromEnvironment('PCALC_ENABLE_HISTORY');
