# PowerShell
#!/usr/bin/env pwsh
# Hook Linter
# Checks hook scripts for common issues and best practices

param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Scripts
)

$ErrorActionPreference = "Stop"

if (-not $Scripts -or $Scripts.Count -eq 0) {
    Write-Host "Usage: hook-linter.ps1 <hook-script.ps1> [hook-script2.ps1 ...]"
    Write-Host ""
    Write-Host "Checks hook scripts for:"
    Write-Host "  - Shebang presence"
    Write-Host "  - Strict error handling (`$ErrorActionPreference = 'Stop' / set -euo pipefail)"
    Write-Host "  - Input reading from stdin"
    Write-Host "  - Proper error handling"
    Write-Host "  - Variable quoting"
    Write-Host "  - Exit code usage"
    Write-Host "  - Hardcoded paths"
    Write-Host "  - Timeout considerations"
    exit 1
}

function Test-Script {
    param([string]$Script)

    $warnings = 0
    $errors = 0

    Write-Host "🔍 Linting: $Script"
    Write-Host ""

    if (-not (Test-Path $Script)) {
        Write-Host "❌ Error: File not found"
        return $false
    }

    $content = Get-Content -Path $Script -Raw
    $lines = Get-Content -Path $Script

    # Check 1: Executable — not a meaningful concept for .ps1 on Windows; skip.

    # Check 2: Shebang
    $firstLine = $lines[0]
    if ($firstLine -notmatch '^#!') {
        Write-Host "❌ Missing shebang (#!/usr/bin/env pwsh)"
        $errors++
    }

    # Check 3: strict error handling
    if ($content -notmatch 'set -euo pipefail' -and $content -notmatch '\$ErrorActionPreference\s*=\s*[''"]Stop[''"]') {
        Write-Host "⚠️  Missing strict error handling (`$ErrorActionPreference = 'Stop' recommended for safety)"
        $warnings++
    }

    # Check 4: Reads from stdin
    if ($content -notmatch 'cat|read|\[Console\]::In') {
        Write-Host "⚠️  Doesn't appear to read input from stdin"
        $warnings++
    }

    # Check 5: Uses JSON parsing for hook input
    if ($content -match 'tool_input|tool_name') {
        if ($content -notmatch 'jq|ConvertFrom-Json') {
            Write-Host "⚠️  Parses hook input but doesn't use jq/ConvertFrom-Json"
            $warnings++
        }
    }

    # Check 6: Unquoted variables (bash-style check; best-effort for ps1)
    if ($content -match '\$[A-Za-z_][A-Za-z0-9_]*[^"''\s]') {
        Write-Host "⚠️  Potentially unquoted variables detected (injection risk)"
        Write-Host "   Always quote interpolated variables"
        $warnings++
    }

    # Check 7: Hardcoded paths
    if ($content -match '(?m)^[^#]*(/home/|/usr/|/opt/|C:\\Users\\|C:\\)') {
        Write-Host "⚠️  Hardcoded absolute paths detected"
        Write-Host "   Use `$env:CLAUDE_PROJECT_DIR or `$env:CLAUDE_PLUGIN_ROOT"
        $warnings++
    }

    # Check 8: Uses CLAUDE_PLUGIN_ROOT / CLAUDE_PROJECT_DIR
    if ($content -notmatch 'CLAUDE_PLUGIN_ROOT|CLAUDE_PROJECT_DIR') {
        Write-Host "💡 Tip: Use `$env:CLAUDE_PLUGIN_ROOT for plugin-relative paths"
    }

    # Check 9: Exit codes
    if ($content -notmatch 'exit 0|exit 2') {
        Write-Host "⚠️  No explicit exit codes (should exit 0 or 2)"
        $warnings++
    }

    # Check 10: JSON output for decision hooks
    if ($content -match 'PreToolUse|Stop') {
        if ($content -notmatch 'permissionDecision|decision') {
            Write-Host "💡 Tip: PreToolUse/Stop hooks should output decision JSON"
        }
    }

    # Check 11: Long-running commands
    if ($content -match 'Start-Sleep\s+(-Seconds\s+)?[0-9]{3,}|while\s*\(\s*\$true\s*\)') {
        Write-Host "⚠️  Potentially long-running code detected"
        Write-Host "   Hooks should complete quickly (< 60s)"
        $warnings++
    }

    # Check 12: Error messages to stderr
    if ($content -match '(?i)(error|denied)') {
        if ($content -notmatch '\[Console\]::Error|Write-Error|2>&1|>&2') {
            Write-Host "⚠️  Error messages should be written to stderr ([Console]::Error / Write-Error)"
            $warnings++
        }
    }

    # Check 13: Input validation
    if ($content -notmatch '(?i)(IsNullOrEmpty|-eq \$null|empty|null)') {
        Write-Host "💡 Tip: Consider validating input fields aren't empty"
    }

    Write-Host ""
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    if ($errors -eq 0 -and $warnings -eq 0) {
        Write-Host "✅ No issues found"
        return $true
    } elseif ($errors -eq 0) {
        Write-Host "⚠️  Found $warnings warning(s)"
        return $true
    } else {
        Write-Host "❌ Found $errors error(s) and $warnings warning(s)"
        return $false
    }
}

Write-Host "🔎 Hook Script Linter"
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
Write-Host ""

$totalErrors = 0

foreach ($script in $Scripts) {
    if (-not (Test-Script -Script $script)) {
        $totalErrors++
    }
    Write-Host ""
}

if ($totalErrors -eq 0) {
    Write-Host "✅ All scripts passed linting"
    exit 0
} else {
    Write-Host "❌ $totalErrors script(s) had errors"
    exit 1
}
