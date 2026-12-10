# Lint settings for CI (Invoke-ScriptAnalyzer -Settings ./PSScriptAnalyzerSettings.psd1).
@{
    Severity     = @('Error', 'Warning')
    ExcludeRules = @(
        # An interactive installer and shell profile: coloured host output is the point.
        'PSAvoidUsingWriteHost',
        # Profile helpers (go, bookmarks) share state across the session on purpose.
        'PSAvoidGlobalVars',
        # Short interactive shell commands (go, ports, killport) are not cmdlets.
        'PSUseShouldProcessForStateChangingFunctions',
        'PSUseSingularNouns',
        # Argument completers must accept the full parameter set even when unused.
        'PSReviewUnusedParameter',
        # Best-effort probes (versions, registry, console features) fall back silently.
        'PSAvoidUsingEmptyCatchBlock'
    )
}
