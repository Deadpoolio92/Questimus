# security-gate.ps1 — PreToolUse hook, blocks destructive Bash / PowerShell / run_command commands
# Deploy to: .claude/hooks/security-gate/ (CC) / .dsh/hooks/security-gate/ (DSH) / .agents/hooks/security-gate/ (Antigravity)
# Hook event: PreToolUse -> bash | pwsh | run_command
# Exit 2 + permissionDecision: "deny" (Claude Code / DSH); Exit 0 + decision: "deny"/"allow" (Antigravity)
# Fail-closed on malformed non-empty JSON payload (exit 2 + stderr).

$ErrorActionPreference = 'Stop'

$InputJson = [Console]::In.ReadToEnd()

if ([string]::IsNullOrWhiteSpace($InputJson)) {
    exit 0
}

$cmd = ''
$hookEventName = 'PreToolUse'
$isAntigravity = $false
try {
    $data = $InputJson | ConvertFrom-Json
    if ($null -eq $data -or $data -isnot [System.Management.Automation.PSCustomObject]) {
        throw "Payload is not a JSON object."
    }
    if ($null -ne $data.hook_event_name -and [string]$data.hook_event_name) {
        $hookEventName = [string]$data.hook_event_name
    }
    if ($null -ne $data.tool_input -and $null -ne $data.tool_input.command) {
        $cmd = [string]$data.tool_input.command
    } elseif ($null -ne $data.toolCall -and $null -ne $data.toolCall.args -and $null -ne $data.toolCall.args.CommandLine) {
        $cmd = [string]$data.toolCall.args.CommandLine
        $isAntigravity = $true
    }
} catch {
    $errMsg = "BLOCKED by security-gate: malformed hook payload JSON (fail-closed)."
    [Console]::Error.WriteLine($errMsg)
    @{
        decision = "deny"
        reason = $errMsg
        permissionDecision = "deny"
        permissionDecisionReason = $errMsg
        hookSpecificOutput = @{
            hookEventName = $hookEventName
            permissionDecision = "deny"
            permissionDecisionReason = $errMsg
        }
    } | ConvertTo-Json -Compress -Depth 5
    exit 2
}

# Flatten multiline commands so .* patterns cannot be bypassed by embedded newlines
$cmdFlat = $cmd -replace '[\r\n]+', ' '

# Patterns that are hard-blocked regardless of context (case-insensitive, 1:1 parity with security-gate.sh)
$patterns = @(
    'rm -rf'
    'rm -fr'
    '\brm\b.*(\s-[a-zA-Z]*r[a-zA-Z]*f|\s-[a-zA-Z]*f[a-zA-Z]*r)\b'
    '\brm\b.*(\s-[a-zA-Z]*r[a-zA-Z]*\b.*\s-[a-zA-Z]*f[a-zA-Z]*\b|\s-[a-zA-Z]*f[a-zA-Z]*\b.*\s-[a-zA-Z]*r[a-zA-Z]*\b)'
    '\brm\b.*(--recursive.*--force|--force.*--recursive)'
    '\b(Remove-Item|ri|del|erase|rd|rmdir|rm)\b.*(\s-r[a-z]*\b.*\s-fo[a-z]*\b|\s-fo[a-z]*\b.*\s-r[a-z]*\b)'
    'git push\b.*\s--force(\s|$)'
    'git push\b.*\s-f(\s|$)'
    'git reset --hard'
    'git clean -fd'
    'git clean -f'
    'git branch -D'
    'git checkout \.'
    'git restore \.'
    'DROP TABLE'
    'DROP DATABASE'
    '\bTRUNCATE\s+TABLE\s+[a-zA-Z0-9_."`]+'
    '(^|[;"''\(\s])TRUNCATE\s+[a-zA-Z0-9_."`]+(\s+(CASCADE|RESTRICT|RESTART\s+IDENTITY|CONTINUE\s+IDENTITY))?\s*($|[;"''\)])'
    '(^|[;&|]\s*)truncate\b'
    'DELETE FROM .* WHERE 1=1'
    'mkfs'
    'dd if='
    'chmod -R 777'
    'sudo rm'
    ':\(\)\{:\|:&\};:'
)

foreach ($pat in $patterns) {
    if ($cmdFlat -match "(?i)$pat") {
        $msg = "BLOCKED by security-gate: destructive pattern detected ($pat)."
        [Console]::Error.WriteLine($msg)
        [Console]::Error.WriteLine("   Pattern: $pat")
        [Console]::Error.WriteLine("   Command: $cmdFlat")
        [Console]::Error.WriteLine("")
        [Console]::Error.WriteLine("   If this is intentional, run it manually in your terminal.")

        @{
            decision = "deny"
            reason = "$msg Command: $cmdFlat"
            permissionDecision = "deny"
            permissionDecisionReason = "$msg Command: $cmdFlat"
            hookSpecificOutput = @{
                hookEventName = $hookEventName
                permissionDecision = "deny"
                permissionDecisionReason = "$msg Command: $cmdFlat"
            }
        } | ConvertTo-Json -Compress -Depth 5

        if (-not $isAntigravity) {
            exit 2
        }
        exit 0
    }
}

if ($isAntigravity) {
    @{ decision = "allow" } | ConvertTo-Json -Compress
}
exit 0
