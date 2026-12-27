# PowerShell
#!/usr/bin/env pwsh
# Example hook that reads plugin settings from .claude/my-plugin.local.md
# Demonstrates the complete pattern for settings-driven hook behavior

$ErrorActionPreference = "Stop"

# Define settings file path
$SettingsFile = ".claude/my-plugin.local.md"

# Quick exit if settings file doesn't exist
if (-not (Test-Path $SettingsFile)) {
    # Plugin not configured - use defaults or skip
    exit 0
}

# Parse YAML frontmatter (everything between --- markers)
$lines = Get-Content -Path $SettingsFile
$markerIndexes = @()
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -eq "---") { $markerIndexes += $i }
}
$frontmatter = @()
if ($markerIndexes.Count -ge 2) {
    $start = $markerIndexes[0] + 1
    $end = $markerIndexes[1] - 1
    if ($end -ge $start) { $frontmatter = $lines[$start..$end] }
}

function Get-FMField {
    param([string]$Name)
    foreach ($line in $frontmatter) {
        if ($line -match "^${Name}:\s*(.*)$") {
            $v = $matches[1]
            if ($v -match '^"(.*)"$') { return $matches[1] }
            return $v
        }
    }
    return ""
}

# Extract configuration fields
$Enabled = Get-FMField -Name "enabled"
$StrictMode = Get-FMField -Name "strict_mode"
$MaxSize = Get-FMField -Name "max_file_size"

# Quick exit if disabled
if ($Enabled -ne "true") {
    exit 0
}

# Read hook input
$inputRaw = [Console]::In.ReadToEnd()
$inputJson = $inputRaw | ConvertFrom-Json
$filePath = $inputJson.tool_input.file_path
if ($null -eq $filePath) { $filePath = "" }

# Apply configured validation
if ($StrictMode -eq "true") {
    # Strict mode: apply all checks
    if ($filePath -like "*..*") {
        [Console]::Error.WriteLine('{"hookSpecificOutput": {"permissionDecision": "deny"}, "systemMessage": "Path traversal blocked (strict mode)"}')
        exit 2
    }

    if ($filePath -like "*.env*" -or $filePath -like "*secret*") {
        [Console]::Error.WriteLine('{"hookSpecificOutput": {"permissionDecision": "deny"}, "systemMessage": "Sensitive file blocked (strict mode)"}')
        exit 2
    }
} else {
    # Standard mode: basic checks only
    if ($filePath -like "/etc/*" -or $filePath -like "/sys/*") {
        [Console]::Error.WriteLine('{"hookSpecificOutput": {"permissionDecision": "deny"}, "systemMessage": "System path blocked"}')
        exit 2
    }
}

# Check file size if configured
if (-not [string]::IsNullOrEmpty($MaxSize) -and $MaxSize -match '^[0-9]+$') {
    $content = $inputJson.tool_input.content
    if ($null -eq $content) { $content = "" }
    $contentSize = $content.Length

    if ($contentSize -gt [int]$MaxSize) {
        [Console]::Error.WriteLine("{`"hookSpecificOutput`": {`"permissionDecision`": `"deny`"}, `"systemMessage`": `"File exceeds configured max size: $MaxSize bytes`"}")
        exit 2
    }
}

# All checks passed
exit 0
