# PowerShell
#!/usr/bin/env pwsh
# Hook Testing Helper
# Tests a hook with sample input and shows output

param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Args_
)

$ErrorActionPreference = "Stop"

function Show-Usage {
    Write-Host "Usage: test-hook.ps1 [options] <hook-script> <test-input.json>"
    Write-Host ""
    Write-Host "Options:"
    Write-Host "  -h, --help      Show this help message"
    Write-Host "  -v, --verbose   Show detailed execution information"
    Write-Host "  -t, --timeout N Set timeout in seconds (default: 60)"
    Write-Host ""
    Write-Host "Examples:"
    Write-Host "  test-hook.ps1 validate-bash.ps1 test-input.json"
    Write-Host "  test-hook.ps1 -v -t 30 validate-write.ps1 write-input.json"
    Write-Host ""
    Write-Host "Creates sample test input with:"
    Write-Host "  test-hook.ps1 --create-sample <event-type>"
    exit 0
}

function New-Sample {
    param([string]$EventType)

    $TestTemp = ($env:TEMP -replace '\\', '/')

    switch ($EventType) {
        "PreToolUse" {
            @"
{
  "session_id": "test-session",
  "transcript_path": "$TestTemp/transcript.txt",
  "cwd": "$TestTemp/test-project",
  "permission_mode": "ask",
  "hook_event_name": "PreToolUse",
  "tool_name": "Write",
  "tool_input": {
    "file_path": "$TestTemp/test.txt",
    "content": "Test content"
  }
}
"@
        }
        "PostToolUse" {
            @"
{
  "session_id": "test-session",
  "transcript_path": "$TestTemp/transcript.txt",
  "cwd": "$TestTemp/test-project",
  "permission_mode": "ask",
  "hook_event_name": "PostToolUse",
  "tool_name": "Bash",
  "tool_result": "Command executed successfully"
}
"@
        }
        { $_ -in "Stop", "SubagentStop" } {
            @"
{
  "session_id": "test-session",
  "transcript_path": "$TestTemp/transcript.txt",
  "cwd": "$TestTemp/test-project",
  "permission_mode": "ask",
  "hook_event_name": "Stop",
  "reason": "Task appears complete"
}
"@
        }
        "UserPromptSubmit" {
            @"
{
  "session_id": "test-session",
  "transcript_path": "$TestTemp/transcript.txt",
  "cwd": "$TestTemp/test-project",
  "permission_mode": "ask",
  "hook_event_name": "UserPromptSubmit",
  "user_prompt": "Test user prompt"
}
"@
        }
        { $_ -in "SessionStart", "SessionEnd" } {
            @"
{
  "session_id": "test-session",
  "transcript_path": "$TestTemp/transcript.txt",
  "cwd": "$TestTemp/test-project",
  "permission_mode": "ask",
  "hook_event_name": "SessionStart"
}
"@
        }
        default {
            Write-Host "Unknown event type: $EventType"
            Write-Host "Valid types: PreToolUse, PostToolUse, Stop, SubagentStop, UserPromptSubmit, SessionStart, SessionEnd"
            exit 1
        }
    }
}

# Parse arguments
$Verbose = $false
$Timeout = 60
$positional = @()

$i = 0
while ($i -lt $Args_.Count) {
    $arg = $Args_[$i]
    switch ($arg) {
        { $_ -in "-h", "--help" } { Show-Usage }
        { $_ -in "-v", "--verbose" } { $Verbose = $true; $i++ }
        { $_ -in "-t", "--timeout" } { $Timeout = [int]$Args_[$i + 1]; $i += 2 }
        "--create-sample" {
            $sample = New-Sample -EventType $Args_[$i + 1]
            Write-Output $sample
            exit 0
        }
        default {
            $positional = $Args_[$i..($Args_.Count - 1)]
            $i = $Args_.Count
        }
    }
}

if ($positional.Count -ne 2) {
    Write-Host "Error: Missing required arguments"
    Write-Host ""
    Show-Usage
}

$HookScript = $positional[0]
$TestInput = $positional[1]

# Validate inputs
if (-not (Test-Path $HookScript)) {
    Write-Host "❌ Error: Hook script not found: $HookScript"
    exit 1
}

if (-not (Test-Path $TestInput)) {
    Write-Host "❌ Error: Test input not found: $TestInput"
    exit 1
}

# Validate test input JSON
try {
    Get-Content $TestInput -Raw | ConvertFrom-Json | Out-Null
} catch {
    Write-Host "❌ Error: Test input is not valid JSON"
    exit 1
}

Write-Host "🧪 Testing hook: $HookScript"
Write-Host "📥 Input: $TestInput"
Write-Host ""

if ($Verbose) {
    Write-Host "Input JSON:"
    Get-Content $TestInput -Raw | ConvertFrom-Json | ConvertTo-Json -Depth 10
    Write-Host ""
}

# Set up environment
if (-not $env:CLAUDE_PROJECT_DIR) { $env:CLAUDE_PROJECT_DIR = "$env:TEMP\test-project" }
if (-not $env:CLAUDE_PLUGIN_ROOT) { $env:CLAUDE_PLUGIN_ROOT = (Get-Location).Path }
if (-not $env:CLAUDE_ENV_FILE) { $env:CLAUDE_ENV_FILE = Join-Path $env:TEMP "test-env-$PID" }

if ($Verbose) {
    Write-Host "Environment:"
    Write-Host "  CLAUDE_PROJECT_DIR=$env:CLAUDE_PROJECT_DIR"
    Write-Host "  CLAUDE_PLUGIN_ROOT=$env:CLAUDE_PLUGIN_ROOT"
    Write-Host "  CLAUDE_ENV_FILE=$env:CLAUDE_ENV_FILE"
    Write-Host ""
}

# Run the hook
Write-Host "▶️  Running hook (timeout: ${Timeout}s)..."
Write-Host ""

$startTime = Get-Date

# Write the test input to a temp file to feed as stdin, and capture combined output
$tempOut = Join-Path $env:TEMP "test-hook-out-$PID.txt"
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = "pwsh"
$psi.ArgumentList.Add("-NoProfile")
$psi.ArgumentList.Add("-File")
$psi.ArgumentList.Add($HookScript)
$psi.RedirectStandardInput = $true
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.UseShellExecute = $false

$proc = New-Object System.Diagnostics.Process
$proc.StartInfo = $psi
$proc.Start() | Out-Null
$proc.StandardInput.Write((Get-Content $TestInput -Raw))
$proc.StandardInput.Close()

$stdoutTask = $proc.StandardOutput.ReadToEndAsync()
$stderrTask = $proc.StandardError.ReadToEndAsync()

$exited = $proc.WaitForExit($Timeout * 1000)
if (-not $exited) {
    try { $proc.Kill() } catch {}
    $output = ""
    $exitCode = 124
} else {
    $output = ($stdoutTask.Result + $stderrTask.Result)
    $exitCode = $proc.ExitCode
}
if (Test-Path $tempOut) { Remove-Item $tempOut -Force }

$endTime = Get-Date
$duration = [int]($endTime - $startTime).TotalSeconds

# Analyze results
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
Write-Host "Results:"
Write-Host ""
Write-Host "Exit Code: $exitCode"
Write-Host "Duration: ${duration}s"
Write-Host ""

switch ($exitCode) {
    0 { Write-Host "✅ Hook approved/succeeded" }
    2 { Write-Host "🚫 Hook blocked/denied" }
    124 { Write-Host "⏱️  Hook timed out after ${Timeout}s" }
    default { Write-Host "⚠️  Hook returned unexpected exit code: $exitCode" }
}

Write-Host ""
Write-Host "Output:"
if (-not [string]::IsNullOrWhiteSpace($output)) {
    Write-Host $output
    Write-Host ""

    try {
        $parsed = $output | ConvertFrom-Json
        Write-Host "Parsed JSON output:"
        $parsed | ConvertTo-Json -Depth 10
    } catch {
        # not JSON output — fine
    }
} else {
    Write-Host "(no output)"
}

# Check for environment file
if (Test-Path $env:CLAUDE_ENV_FILE) {
    Write-Host ""
    Write-Host "Environment file created:"
    Get-Content $env:CLAUDE_ENV_FILE
    Remove-Item $env:CLAUDE_ENV_FILE -Force
}

Write-Host ""
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if ($exitCode -eq 0 -or $exitCode -eq 2) {
    Write-Host "✅ Test completed successfully"
    exit 0
} else {
    Write-Host "❌ Test failed"
    exit 1
}
