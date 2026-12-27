# PowerShell
#!/usr/bin/env pwsh
# Settings File Validator
# Validates .claude/plugin-name.local.md structure

param(
    [Parameter(Position = 0)]
    [string]$SettingsFile
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrEmpty($SettingsFile)) {
    Write-Host "Usage: validate-settings.ps1 <path/to/settings.local.md>"
    Write-Host ""
    Write-Host "Validates plugin settings file for:"
    Write-Host "  - File existence and readability"
    Write-Host "  - YAML frontmatter structure"
    Write-Host "  - Required --- markers"
    Write-Host "  - Field format"
    Write-Host ""
    Write-Host "Example: validate-settings.ps1 .claude/my-plugin.local.md"
    exit 1
}

Write-Host "🔍 Validating settings file: $SettingsFile"
Write-Host ""

# Check 1: File exists
if (-not (Test-Path $SettingsFile)) {
    Write-Host "❌ File not found: $SettingsFile"
    exit 1
}
Write-Host "✅ File exists"

# Check 2: File is readable
try {
    $null = Get-Content -Path $SettingsFile -TotalCount 1 -ErrorAction Stop
} catch {
    Write-Host "❌ File is not readable"
    exit 1
}
Write-Host "✅ File is readable"

$lines = Get-Content -Path $SettingsFile

# Check 3: Has frontmatter markers
$markerIndexes = @()
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -eq "---") { $markerIndexes += $i }
}
$markerCount = $markerIndexes.Count

if ($markerCount -lt 2) {
    Write-Host "❌ Invalid frontmatter: found $markerCount '---' markers (need at least 2)"
    Write-Host "   Expected format:"
    Write-Host "   ---"
    Write-Host "   field: value"
    Write-Host "   ---"
    Write-Host "   Content..."
    exit 1
}
Write-Host "✅ Frontmatter markers present"

# Check 4: Extract and validate frontmatter
$start = $markerIndexes[0] + 1
$end = $markerIndexes[1] - 1
$frontmatter = @()
if ($end -ge $start) { $frontmatter = $lines[$start..$end] }
$frontmatterText = ($frontmatter -join "`n")

if ([string]::IsNullOrEmpty($frontmatterText.Trim())) {
    Write-Host "❌ Empty frontmatter (nothing between --- markers)"
    exit 1
}
Write-Host "✅ Frontmatter not empty"

# Check 5: Frontmatter has valid YAML-like structure
if (($frontmatter | Where-Object { $_ -match ':' }).Count -eq 0) {
    Write-Host "⚠️  Warning: Frontmatter has no key:value pairs"
}

# Check 6: Look for common fields
Write-Host ""
Write-Host "Detected fields:"
foreach ($line in $frontmatter) {
    if ($line -match '^([a-z_][a-z0-9_]*):(.*)$') {
        $key = $matches[1]
        $value = $matches[2].TrimStart()
        $truncated = if ($value.Length -gt 50) { $value.Substring(0, 50) } else { $value }
        Write-Host "  - ${key}: $truncated"
    }
}

# Check 7: Validate common boolean fields
foreach ($field in @("enabled", "strict_mode")) {
    $value = ""
    foreach ($line in $frontmatter) {
        if ($line -match "^${field}:\s*(.*)$") { $value = $matches[1]; break }
    }
    if (-not [string]::IsNullOrEmpty($value)) {
        if ($value -ne "true" -and $value -ne "false") {
            Write-Host "⚠️  Field '$field' should be boolean (true/false), got: $value"
        }
    }
}

# Check 8: Check body exists
$markerSeen = 0
$bodyLines = @()
foreach ($line in $lines) {
    if ($line -eq "---") { $markerSeen++; continue }
    if ($markerSeen -ge 2) { $bodyLines += $line }
}
$body = ($bodyLines -join "`n")

Write-Host ""
if (-not [string]::IsNullOrEmpty($body.Trim())) {
    Write-Host "✅ Markdown body present ($($bodyLines.Count) lines)"
} else {
    Write-Host "⚠️  No markdown body (frontmatter only)"
}

Write-Host ""
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
Write-Host "✅ Settings file structure is valid"
Write-Host ""
Write-Host "Reminder: Changes to this file require restarting Claude Code"
exit 0
