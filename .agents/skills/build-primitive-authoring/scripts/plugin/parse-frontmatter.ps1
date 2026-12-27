# PowerShell
#!/usr/bin/env pwsh
# Frontmatter Parser Utility
# Extracts YAML frontmatter from .local.md files

param(
    [Parameter(Position = 0)]
    [string]$File,

    [Parameter(Position = 1)]
    [string]$Field
)

$ErrorActionPreference = "Stop"

function Show-Usage {
    Write-Host "Usage: parse-frontmatter.ps1 <settings-file.md> [field-name]"
    Write-Host ""
    Write-Host "Examples:"
    Write-Host "  # Show all frontmatter"
    Write-Host "  parse-frontmatter.ps1 .claude/my-plugin.local.md"
    Write-Host ""
    Write-Host "  # Extract specific field"
    Write-Host "  parse-frontmatter.ps1 .claude/my-plugin.local.md enabled"
    Write-Host ""
    Write-Host "  # Extract and use in script"
    Write-Host "  `$ENABLED = ./parse-frontmatter.ps1 .claude/my-plugin.local.md enabled"
    exit 0
}

if ([string]::IsNullOrEmpty($File) -or $File -eq "-h" -or $File -eq "--help") {
    Show-Usage
}

# Validate file
if (-not (Test-Path $File)) {
    [Console]::Error.WriteLine("Error: File not found: $File")
    exit 1
}

# Extract frontmatter (everything between the first two '---' lines)
$lines = Get-Content -Path $File
$markerIndexes = @()
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -eq "---") { $markerIndexes += $i }
}

$frontmatter = @()
if ($markerIndexes.Count -ge 2) {
    $start = $markerIndexes[0] + 1
    $end = $markerIndexes[1] - 1
    if ($end -ge $start) {
        $frontmatter = $lines[$start..$end]
    }
}
$frontmatterText = ($frontmatter -join "`n")

if ([string]::IsNullOrEmpty($frontmatterText.Trim())) {
    [Console]::Error.WriteLine("Error: No frontmatter found in $File")
    exit 1
}

# If no field specified, output all frontmatter
if ([string]::IsNullOrEmpty($Field)) {
    Write-Output $frontmatterText
    exit 0
}

# Extract specific field
$value = ""
foreach ($line in $frontmatter) {
    if ($line -match "^${Field}:\s*(.*)$") {
        $value = $matches[1]
        # Strip surrounding double or single quotes
        if ($value -match '^"(.*)"$') { $value = $matches[1] }
        elseif ($value -match "^'(.*)'$") { $value = $matches[1] }
        break
    }
}

if ([string]::IsNullOrEmpty($value)) {
    [Console]::Error.WriteLine("Error: Field '$Field' not found in frontmatter")
    exit 1
}

Write-Output $value
exit 0
