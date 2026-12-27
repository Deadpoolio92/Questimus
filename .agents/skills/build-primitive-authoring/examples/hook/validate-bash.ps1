# PowerShell
#!/usr/bin/env pwsh
# Example PreToolUse hook for validating Bash commands
# This script demonstrates bash command validation patterns

$ErrorActionPreference = "Stop"

# Read input from stdin
$input_raw = [Console]::In.ReadToEnd()
$inputJson = $input_raw | ConvertFrom-Json

# Extract command
$command = $inputJson.tool_input.command
if ($null -eq $command) { $command = "" }

# Validate command exists
if ([string]::IsNullOrEmpty($command)) {
    Write-Output '{"continue": true}'  # No command to validate
    exit 0
}

# Check for obviously safe commands (quick approval)
if ($command -match '^(ls|pwd|echo|date|whoami)(\s|$)') {
    exit 0
}

# Check for destructive operations
if ($command -like "*rm -rf*" -or $command -like "*rm -fr*") {
    [Console]::Error.WriteLine('{"hookSpecificOutput": {"permissionDecision": "deny"}, "systemMessage": "Dangerous command detected: rm -rf"}')
    exit 2
}

# Check for other dangerous commands
if ($command -like "*dd if=*" -or $command -like "*mkfs*" -or $command -like "*> /dev/*") {
    [Console]::Error.WriteLine('{"hookSpecificOutput": {"permissionDecision": "deny"}, "systemMessage": "Dangerous system operation detected"}')
    exit 2
}

# Check for privilege escalation
if ($command -match '^sudo' -or $command -match '^su') {
    [Console]::Error.WriteLine('{"hookSpecificOutput": {"permissionDecision": "ask"}, "systemMessage": "Command requires elevated privileges"}')
    exit 2
}

# Approve the operation
exit 0
