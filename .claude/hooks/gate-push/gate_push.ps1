param()
$payload = $input | Out-String | ConvertFrom-Json
$cmd = ''
if ($payload.tool_input -and $payload.tool_input.command) {
    $cmd = [string]$payload.tool_input.command
} elseif ($payload.toolCall -and $payload.toolCall.args -and $payload.toolCall.args.CommandLine) {
    $cmd = [string]$payload.toolCall.args.CommandLine
}

if ($cmd -match "git push.*(origin )?(main|master)") {
    $reason = "Push to main/master requires your approval. Review what is being pushed, then approve or deny."
    @{
        decision = "ask"
        reason = $reason
        permissionDecision = "defer"
        permissionDecisionReason = $reason
        hookSpecificOutput = @{
            hookEventName = "PreToolUse"
            permissionDecision = "defer"
            permissionDecisionReason = $reason
        }
    } | ConvertTo-Json -Compress
} else {
    @{
        decision = "allow"
        permissionDecision = "allow"
    } | ConvertTo-Json -Compress
}
exit 0
