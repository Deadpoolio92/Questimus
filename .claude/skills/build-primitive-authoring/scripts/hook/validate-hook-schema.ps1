# PowerShell
#!/usr/bin/env pwsh
# Hook Schema Validator
# Validates hooks.json structure and checks for common issues

param(
    [Parameter(Position = 0)]
    [string]$HooksFile
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrEmpty($HooksFile)) {
    Write-Host "Usage: validate-hook-schema.ps1 <path/to/hooks.json>"
    Write-Host ""
    Write-Host "Validates hook configuration file for:"
    Write-Host "  - Valid JSON syntax"
    Write-Host "  - Required fields"
    Write-Host "  - Hook type validity"
    Write-Host "  - Matcher patterns"
    Write-Host "  - Timeout ranges"
    exit 1
}

if (-not (Test-Path $HooksFile)) {
    Write-Host "❌ Error: File not found: $HooksFile"
    exit 1
}

Write-Host "🔍 Validating hooks configuration: $HooksFile"
Write-Host ""

# Check 1: Valid JSON
Write-Host "Checking JSON syntax..."
try {
    $config = Get-Content $HooksFile -Raw | ConvertFrom-Json
} catch {
    Write-Host "❌ Invalid JSON syntax"
    exit 1
}
Write-Host "✅ Valid JSON"

# Check 2: Root structure
Write-Host ""
Write-Host "Checking root structure..."
$validEvents = @("PreToolUse", "PostToolUse", "UserPromptSubmit", "Stop", "SubagentStop", "SessionStart", "SessionEnd", "PreCompact", "Notification")

$topKeys = $config.PSObject.Properties.Name
foreach ($event in $topKeys) {
    if ($validEvents -notcontains $event) {
        Write-Host "⚠️  Unknown event type: $event"
    }
}
Write-Host "✅ Root structure valid"

# Check 3: Validate each hook
Write-Host ""
Write-Host "Validating individual hooks..."

$errorCount = 0
$warningCount = 0

foreach ($event in $topKeys) {
    $entries = $config.$event
    for ($i = 0; $i -lt $entries.Count; $i++) {
        $entry = $entries[$i]

        # Check matcher exists
        $matcher = $entry.matcher
        if ([string]::IsNullOrEmpty($matcher)) {
            Write-Host "❌ $event[$i]: Missing 'matcher' field"
            $errorCount++
            continue
        }

        # Check hooks array exists
        $hooks = $entry.hooks
        if ($null -eq $hooks) {
            Write-Host "❌ $event[$i]: Missing 'hooks' array"
            $errorCount++
            continue
        }

        for ($j = 0; $j -lt $hooks.Count; $j++) {
            $hook = $hooks[$j]
            $hookType = $hook.type

            if ([string]::IsNullOrEmpty($hookType)) {
                Write-Host "❌ $event[$i].hooks[$j]: Missing 'type' field"
                $errorCount++
                continue
            }

            if ($hookType -ne "command" -and $hookType -ne "prompt") {
                Write-Host "❌ $event[$i].hooks[$j]: Invalid type '$hookType' (must be 'command' or 'prompt')"
                $errorCount++
                continue
            }

            # Check type-specific fields
            if ($hookType -eq "command") {
                $command = $hook.command
                if ([string]::IsNullOrEmpty($command)) {
                    Write-Host "❌ $event[$i].hooks[$j]: Command hooks must have 'command' field"
                    $errorCount++
                } else {
                    # Check for hardcoded paths
                    $looksAbsolute = ($command -match '^/') -or ($command -match '^[A-Za-z]:\\')
                    if ($looksAbsolute -and ($command -notmatch '\$\{CLAUDE_PLUGIN_ROOT\}')) {
                        Write-Host "⚠️  $event[$i].hooks[$j]: Hardcoded absolute path detected. Consider using `${CLAUDE_PLUGIN_ROOT}"
                        $warningCount++
                    }
                }
            } elseif ($hookType -eq "prompt") {
                $prompt = $hook.prompt
                if ([string]::IsNullOrEmpty($prompt)) {
                    Write-Host "❌ $event[$i].hooks[$j]: Prompt hooks must have 'prompt' field"
                    $errorCount++
                }

                # Check if prompt-based hooks are used on supported events
                if ($event -notin @("Stop", "SubagentStop", "UserPromptSubmit", "PreToolUse")) {
                    Write-Host "⚠️  $event[$i].hooks[$j]: Prompt hooks may not be fully supported on $event (best on Stop, SubagentStop, UserPromptSubmit, PreToolUse)"
                    $warningCount++
                }
            }

            # Check timeout
            $timeout = $hook.timeout
            if ($null -ne $timeout) {
                if ($timeout -isnot [int] -and $timeout -isnot [long] -and $timeout -isnot [double]) {
                    Write-Host "❌ $event[$i].hooks[$j]: Timeout must be a number"
                    $errorCount++
                } elseif ($timeout -gt 600) {
                    Write-Host "⚠️  $event[$i].hooks[$j]: Timeout $timeout seconds is very high (max 600s)"
                    $warningCount++
                } elseif ($timeout -lt 5) {
                    Write-Host "⚠️  $event[$i].hooks[$j]: Timeout $timeout seconds is very low"
                    $warningCount++
                }
            }
        }
    }
}

Write-Host ""
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
if ($errorCount -eq 0 -and $warningCount -eq 0) {
    Write-Host "✅ All checks passed!"
    exit 0
} elseif ($errorCount -eq 0) {
    Write-Host "⚠️  Validation passed with $warningCount warning(s)"
    exit 0
} else {
    Write-Host "❌ Validation failed with $errorCount error(s) and $warningCount warning(s)"
    exit 1
}
