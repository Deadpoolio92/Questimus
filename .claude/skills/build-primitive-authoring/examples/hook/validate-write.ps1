# PowerShell
#!/usr/bin/env pwsh
# Example PreToolUse hook for validating Write/Edit operations
# This script demonstrates file write validation patterns

$ErrorActionPreference = "Stop"

# Read input from stdin
$input_raw = [Console]::In.ReadToEnd()
$inputJson = $input_raw | ConvertFrom-Json

# Extract file path and content
$filePath = $inputJson.tool_input.file_path
if ($null -eq $filePath) { $filePath = "" }

# Validate path exists
if ([string]::IsNullOrEmpty($filePath)) {
    Write-Output '{"continue": true}'  # No path to validate
    exit 0
}

# Check for path traversal
if ($filePath -like "*..*") {
    [Console]::Error.WriteLine("{`"hookSpecificOutput`": {`"permissionDecision`": `"deny`"}, `"systemMessage`": `"Path traversal detected in: $filePath`"}")
    exit 2
}

# Check for system directories
if ($filePath -like "/etc/*" -or $filePath -like "/sys/*" -or $filePath -like "/usr/*") {
    [Console]::Error.WriteLine("{`"hookSpecificOutput`": {`"permissionDecision`": `"deny`"}, `"systemMessage`": `"Cannot write to system directory: $filePath`"}")
    exit 2
}

# Check for sensitive files
if ($filePath -like "*.env" -or $filePath -like "*secret*" -or $filePath -like "*credentials*") {
    [Console]::Error.WriteLine("{`"hookSpecificOutput`": {`"permissionDecision`": `"ask`"}, `"systemMessage`": `"Writing to potentially sensitive file: $filePath`"}")
    exit 2
}

# Approve the operation
exit 0
