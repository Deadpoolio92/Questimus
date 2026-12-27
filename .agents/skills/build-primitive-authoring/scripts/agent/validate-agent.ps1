# PowerShell
# Agent File Validator
# Validates agent markdown files against the current build-agent canon.
#
# Canonical agent files (library/agents/<name>/AGENT.md) are checked for:
#   - frontmatter basics: file shape, name (required, kebab-case, 3-50 chars),
#     description present, system prompt present
#   - claude-code: sub-section fields (model/color). Legacy top-level
#     model/color/effort/memory/background/skills are tolerated with a warning
#     (mirrors render-lib.ps1's ConvertTo-CcAgentMarkdown, which still honors
#     them as claude-code fields).
#   - model: presence-only check. NO value/enum validation — per canon the
#     tier choice is guidance, not a contract (the routing file documents the
#     per-harness values; this validator must not enforce them).
#   - color: if present, must be one of the EXACT 8 valid Claude Code colors:
#     red, blue, green, yellow, purple, orange, pink, cyan. In particular
#     `magenta` is NOT a valid Claude Code color.
#   - CHK-DESCRIPTION — description steering: the description must be specific enough to
#     steer a delegating context (concrete triggers AND/OR hand-over shaping).
#     This is guidance-level, not a template rule: <example> blocks and
#     "Use this agent when..." phrasing are optional, never required.
#   - CHK-OUTPUT — output format: does this agent report back to a calling context, or
#     does it just do work? Report-back agents (research/review/analysis —
#     the caller reads their findings) must define an output section. Pure
#     do-work (editor/builder) agents whose product is the file changes
#     themselves may use a brief status line or omit an output section
#     entirely (scoping per SKILL.md "Output Format").
#   - CHK-OBSTACLES — Obstacles Encountered: a dedicated section for workarounds /
#     environment quirks / special flags is required wherever a structured
#     output format is warranted (i.e. for report-back agents); optional for
#     do-work agents.
#   - CHK-TOOLS — minimal-viable tools: no wildcard grants, no write-capable tools on
#     a declared read-only role (unless the write grant is explicitly scoped),
#     no tool names outside the neutral vocabulary, no omitted tool list.
#     Warning-level for borderline entries; only clearly-too-broad grants are
#     hard failures.
#
# Usage:
#   pwsh scripts/validate-agent.ps1 <path/to/agent.md>   (validate one file)
#   pwsh scripts/validate-agent.ps1 -SelfTest            (negative fixture)
#
# -SelfTest runs against scripts/fixtures/negative-agent.md — a deliberately
# bad agent file that should trip EVERY check category (CHK-DESCRIPTION, color, CHK-TOOLS, CHK-OUTPUT,
# CHK-OBSTACLES). The self-test exits non-zero unless every category fires independently,
# proving the checks are non-vacuous.

param(
    [Parameter(Position = 0)]
    [string]$AgentFile,
    [switch]$SelfTest
)

$ErrorActionPreference = "Stop"

# ── Canon data ───────────────────────────────────────────────────────────────

# The EXACT set of valid Claude Code colors. There are only 8; everything
# else (including `magenta`) is invalid on the claude-code harness.
$script:ValidColors = @("red", "blue", "green", "yellow", "purple", "orange", "pink", "cyan")

# The neutral tool vocabulary (canonical-formats.md §1). Neutral items must be
# written with these names; unknown names are renderer errors for canonical
# items, so the validator flags them (warning — a deploy-side error).
$script:NeutralTools = @(
    "read", "edit", "write", "bash", "pwsh", "glob", "grep",
    "agent", "subagent", "web_search", "web_fetch",
    "ask_user_question", "todo_write", "plan", "exit_plan_mode"
)

# Per-check exemption allowlist — deliberately minimal, named agents only,
# never a blanket skip. Each entry waives exactly the listed checks and
# nothing else; anything not listed still runs.
# Intentionally EMPTY since T4 of ARSENAL-78 (2026-09-15): ponytail gained a
# status-line output section, so no agent needs an exemption. Add an entry
# here only with a documented reason (and mirror it in validate-agent.sh).
$script:ExemptionAllowlist = @(
)

# ── Frontmatter parsing (mirrors render-lib.ps1) ──────────────────────────────

# Split a frontmatter body into top-level blocks: @{ key; lines; line } in
# order, where `line` is the 1-based file line of the key line. Tracks
# double-quoted values that span physical lines (a continuation line inside a
# quoted scalar is not a new key, even at column 0).
function Split-FrontmatterBlocks {
    param([string[]]$Frontmatter, [int]$FirstLine)
    $blocks  = @()
    $current = $null
    $inQuoted = $false
    for ($i = 0; $i -lt $Frontmatter.Count; $i++) {
        $line = $Frontmatter[$i]
        if (-not $inQuoted -and $line -match '^([A-Za-z0-9_-]+):') {
            if ($current) { $blocks += $current }
            $current = @{ key = $Matches[1]; lines = @($line); line = $FirstLine + $i }
            $valuePart = $line.Substring($Matches[1].Length + 1).TrimStart()
            if ($valuePart -match '^"') { $inQuoted = -not ($valuePart -match '"(\\.|[^"\\])*"$') }
        } elseif ($current) {
            $current.lines += $line
            if ($inQuoted) { $inQuoted = -not ($line -match '"(\\.|[^"\\])*"$') }
        }
    }
    if ($current) { $blocks += $current }
    return $blocks
}

# Parse a block's indented sub-keys (e.g. the claude-code: section's
# model/effort/color/tools/...). Returns @{ key; lines; line } in order, where
# each sub-block's lines are the raw indented lines (first line = the key
# line) and `line` is the 1-based FILE line of that key line.
function Split-IndentedSubBlocks {
    param($Block)
    $subs     = @()
    $current  = $null
    for ($i = 0; $i -lt $Block.lines.Count; $i++) {
        $line = $Block.lines[$i]
        if ($line -match '^  ([A-Za-z0-9_-]+):') {
            if ($current) { $subs += $current }
            $current = @{ key = $Matches[1]; lines = @($line); line = $Block.line + $i }
        } elseif ($current -and $line.Trim()) {
            $current.lines += $line
        }
    }
    if ($current) { $subs += $current }
    return $subs
}

# Scalar value of a block's key line: "name: foo" -> "foo",
# "  model: opus" -> "opus". Accepts 0-2 leading spaces so legacy top-level
# fields parse the same as claude-code: sub-fields.
function Get-KeyScalar {
    param($Block)
    if (-not $Block) { return "" }
    $m = [regex]::Match($Block.lines[0], '^ {0,2}[A-Za-z0-9_-]+:\s*(.*?)\s*$')
    return $m.Groups[1].Value
}

# Reconstruct a field's VALUE from its block, handling the scalar shapes used
# by canonical agent files:
#   - plain one-liner:        description: Mines domain logic...
#   - plain multi-line (YAML folded scalar): first value line, then indented
#     continuation lines (no | or > marker) — joined with single spaces
#   - folded block:           description: |
#                               line one
#                               line two
#   - double-quoted (possibly spanning physical lines): "a\nb" / "..." with
#     \" \n \\ escapes (e.g. the ui-ux-reviewer-playwright description)
#   - single-quoted with '' escaping
# Everything else falls back to the key line's raw value.
function Get-FieldValue {
    param($Block)
    if (-not $Block) { return "" }
    $first = Get-KeyScalar $Block

    # Folded block scalar: join all continuation lines.
    if ($first -match '^\|') {
        $valueLines = @()
        for ($i = 1; $i -lt $Block.lines.Count; $i++) {
            $l = $Block.lines[$i]
            if ($l -match '^\s*(.*\S.*)\s*$') { $valueLines += $Matches[1] }
            else { $valueLines += "" }
        }
        return ($valueLines -join "`n").Trim()
    }

    # Double-quoted: possibly multi-line. Join the whole block, then unquote
    # and unescape (\n -> newline, \" -> ", \\ -> \) — the minimum escape set
    # needed by the library's files.
    if ($first -match '^"') {
        $joined = ($Block.lines -join "`n")
        $joined = $joined -replace '^[A-Za-z0-9_-]+:\s*', ''
        $joined = $joined.Trim()
        if ($joined.Length -ge 2 -and $joined[0] -eq '"' -and $joined[$joined.Length - 1] -eq '"') {
            $joined = $joined.Substring(1, $joined.Length - 2)
        }
        $joined = $joined.Replace('\n', "`n").Replace('\"', '"').Replace('\\', '\')
        return $joined
    }

    # Single-quoted one-liner with '' escaping.
    if ($first -match "^'") {
        $joined = ($Block.lines -join "`n")
        $joined = $joined -replace '^[A-Za-z0-9_-]+:\s*', ''
        $joined = $joined.Trim()
        if ($joined.Length -ge 2 -and $joined[0] -eq "'" -and $joined[$joined.Length - 1] -eq "'") {
            $joined = $joined.Substring(1, $joined.Length - 2)
        }
        return $joined.Replace("''", "'")
    }

    # Plain scalar (incl. comma-separated forms, handled by the list parser).
    # YAML plain scalars may span multiple continuation lines: join indented,
    # non-blank lines with a single space (folded semantics). The scalar ends
    # at the first blank line or a line starting at column 0 (a new key or
    # bare prose — not a continuation).
    $out = $first
    for ($i = 1; $i -lt $Block.lines.Count; $i++) {
        $l = $Block.lines[$i]
        if (-not $l.Trim() -or -not ($l -match '^\s')) { break }
        $cont = $l.Trim()
        if ($out) { $out = "$out $cont" } else { $out = $cont }
    }
    return $out
}

# List values of a block: "    - read" items, or legacy inline forms
# (flow arrays "[Read, Gl ob]" and comma-separated scalars). Returns the raw
# (unquoted) item strings.
function Get-FieldList {
    param($Block)
    if (-not $Block) { Write-Output -NoEnumerate @(); return }
    $items = @()
    $first = Get-KeyScalar $Block
    if ($first -match '^\[(.*)\]$') {
        $items = @($Matches[1] -split ',' | ForEach-Object { $_.Trim().Trim('"').Trim("'") } | Where-Object { $_ })
    } elseif ($first -match ',') {
        $items = @($first -split ',' | ForEach-Object { $_.Trim().Trim('"').Trim("'") } | Where-Object { $_ })
    } else {
        foreach ($line in $Block.lines) {
            if ($line -match '^ {2,4}- (.+?)\s*$') { $items += $Matches[1].Trim('"').Trim("'") }
        }
    }
    Write-Output -NoEnumerate $items
}

# ── Check machinery ──────────────────────────────────────────────────────────

$script:ErrorCount   = 0
$script:WarningCount = 0
# Category -> how many errors fired in it (self-test uses this).
$script:Fired        = @{}

function Register-Error {
    param([string]$Category, [string]$Message)
    if (-not $script:Fired.ContainsKey($Category)) { $script:Fired[$Category] = 0 }
    $script:Fired[$Category]++
    $script:ErrorCount++
    Write-Host "❌ $Message"
}

function Register-Warning {
    param([string]$Message)
    $script:WarningCount++
    Write-Host "⚠️  $Message"
}

function Register-Note {
    param([string]$Message)
    Write-Host "💡 $Message"
}

function Get-Exemptions {
    param([string]$AgentName)
    $entry = $script:ExemptionAllowlist | Where-Object { $_.name -eq $AgentName } | Select-Object -First 1
    if ($entry) { return $entry.exemptions }
    return @()
}

# Agent role classification: does this agent report back to a calling context
# (its product is findings/output), or does it just do work (its product is
# file changes)? Conservative default = report-back.
function Get-AgentRole {
    param([string]$Description, [string]$Body, [string[]]$NeutralToolList)
    $rbToken = '(?i)\b(review|reviews|reviewing|reviewed|audit\w*|analyz\w*|analysis|analyses|assess\w*|judg\w*|evaluat\w*|validat\w*|explain\w*|research\w*|inspect\w*|examin\w*|critic\w*|findings?|catalog\w*)\b'
    if ($Description -match $rbToken) { return "report-back" }
    $writes = @($NeutralToolList | Where-Object { $_ -in @("edit", "write") })
    if ($writes.Count -gt 0) { return "do-work" }
    return "report-back"
}

# Output-format markers recognized in the agent body (line-based, case-i).
# A marker means "the agent defines its output deliverable here".
function Test-OutputFormatMarker {
    param([string]$Body)
    $markers = @(
        '(?im)^\s*#{1,6}\s*output',                                 # ## Output / ## Output format / ## Output discipline
        '(?im)^\s*\*\*output\s+format[^\r\n]*\*\*',                    # **Output Format:** (colon inside bold) / **output format:**
        '(?im)^\s*\*\*output format\*\*',                              # **Output Format:** / **Output format:**
        '(?im)^\s*output\s*:',                                      # Output: ✅ Compliant / ...
        '(?im)^\s*#{1,6}[^\r\n]*\bformat\b',                        # ## Delta Card format / ## index.md format
        '(?i)\bfollowing format\b'                                   # "Deliver your findings in the following format:"
    )
    foreach ($m in $markers) {
        if ($Body -match $m) { return $true }
    }
    return $false
}

# Obstacles-Encountered markers: a line that starts (after decorations) with
# "obstacles" — heading, bold inline, or bullet form.
function Test-ObstaclesMarker {
    param([string]$Body)
    return ($Body -match '(?im)^\s*[#*\-]*\s*obstacles\b')
}

# ── Main validation ─────────────────────────────────────────────────────────

function Test-AgentFile {
    param([string]$Path)

    Write-Host ""
    Write-Host "Checking $Path ..."
    Write-Host ""

    if (-not (Test-Path $Path)) {
        Register-Error "frontmatter" "$Path — file not found"
        return
    }
    Write-Host "✅ $Path exists"

    $lines = @(Get-Content -Path $Path)

    if ($lines.Count -eq 0 -or $lines[0] -ne "---") {
        Register-Error "frontmatter" "$Path (line 1) — file must start with YAML frontmatter (---)"
        return
    }
    Write-Host "✅ Frontmatter starts at line 1"

    $markerIndexes = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -eq "---") { $markerIndexes += $i }
    }
    if ($markerIndexes.Count -lt 2) {
        Register-Error "frontmatter" "$Path — frontmatter not closed (missing second ---)"
        return
    }
    Write-Host "✅ Frontmatter properly closed"

    $fmStart = $markerIndexes[0] + 1
    $fmEnd   = $markerIndexes[1] - 1
    $frontmatter = @()
    if ($fmEnd -ge $fmStart) { $frontmatter = $lines[$fmStart..$fmEnd] }

    $bodyLines = @()
    if ($markerIndexes[1] + 1 -le $lines.Count - 1) { $bodyLines = $lines[($markerIndexes[1] + 1)..($lines.Count - 1)] }
    $systemPrompt = ($bodyLines -join "`n").Trim()

    # ── Parse blocks ──────────────────────────────────────────────────────
    $blocks = @(Split-FrontmatterBlocks -Frontmatter $frontmatter -FirstLine ($markerIndexes[0] + 2))

    function Get-Block {
        param([string]$Key)
        return $blocks | Where-Object { $_.key -ieq $Key } | Select-Object -First 1
    }

    $nameBlock      = Get-Block "name"
    $descBlock      = Get-Block "description"
    $toolsBlock     = Get-Block "tools"
    $ccBlock        = Get-Block "claude-code"

    $ccSubs  = @()
    if ($ccBlock) { $ccSubs = @(Split-IndentedSubBlocks $ccBlock) }
    function Get-CcSub {
        param([string]$Key)
        return $ccSubs | Where-Object { $_.key -ieq $Key } | Select-Object -First 1
    }

    # ── Legacy-location warnings (mirror render-lib.ps1 tolerance) ────────
    foreach ($legacyKey in @("model", "color", "effort", "memory", "background", "skills")) {
        $legacyBlock = Get-Block $legacyKey
        if ($legacyBlock) {
            Register-Warning "$Path (line $($legacyBlock.line)) — legacy top-level '$legacyKey' field: canon nests claude-code-only fields under 'claude-code:'. Tolerated (renderer still honors it), but new files should use the claude-code: sub-section."
        }
    }

    # ── name ──────────────────────────────────────────────────────────────
    $Name = Get-FieldValue $nameBlock
    Write-Host ""
    Write-Host "Checking name ..."
    if ([string]::IsNullOrEmpty($Name)) {
        Register-Error "name" "$Path (line $($nameBlock.line)) — missing required field 'name'"
    } else {
        Write-Host "✅ name: $Name"
        if ($Name -notmatch '^[a-z0-9]+(-[a-z0-9]+)*$') {
            Register-Error "name" "$Path (line $($nameBlock.line)) — name '$Name' must be kebab-case (lowercase letters, digits, hyphens)"
        }
        if ($Name.Length -lt 3) {
            Register-Error "name" "$Path (line $($nameBlock.line)) — name too short (minimum 3 characters)"
        } elseif ($Name.Length -gt 50) {
            Register-Error "name" "$Path (line $($nameBlock.line)) — name too long (maximum 50 characters)"
        }
        if ($Name -match '^(helper|assistant|agent|tool)$') {
            Register-Warning "$Path (line $($nameBlock.line)) — name is too generic: $Name"
        }
    }

    # ── description / CHK-DESCRIPTION steering ──────────────────────────────────────────
    Write-Host ""
    Write-Host "Checking CHK-DESCRIPTION — description steering ..."
    $Description = Get-FieldValue $descBlock

    if ([string]::IsNullOrEmpty($Description)) {
        Register-Error "description/CHK-DESCRIPTION" "$Path (line $($descBlock.line)) — missing required field 'description'"
        $Description = ""
    } else {
        $descLen = $Description.Length
        Write-Host "✅ description: $descLen characters"

        if ($descLen -lt 40) {
            Register-Error "description/CHK-DESCRIPTION" "$Path (line $($descBlock.line)) — description is too short ($descLen chars) to steer a delegating context; name concrete trigger scenarios and what to hand over"
        }

        # Steering signals:
        #  - delegation-shaping: language that tells the calling agent what to
        #    hand over (files, inputs, expected return shape)
        #  - concrete trigger: a quoted trigger phrase, a [placeholder], or a
        #    path-like token — specific nouns instead of a topic area
        $delegationText = ""
        $delegationMatch = $Description -match '(?i)\b(tell it|tell the|hand it|hand the|say which|provide the|invoke with|invoked by|when delegating|precisely which|precisely what|say what|give it)\b'
        if ($delegationMatch) { $delegationText = $Matches[0] }
        $concreteText = ""
        $concreteMatch   = $Description -match '(?i)("|\[[^\]]+\]|[a-z0-9_.-]+/)'
        if ($concreteMatch) { $concreteText = $Matches[0] }
        if ($delegationMatch) {
            Write-Host "✅ CHK-DESCRIPTION delegation-shaping signal found: '$delegationText'"
        }
        if ($concreteMatch) {
            Write-Host "✅ CHK-DESCRIPTION concrete-trigger signal found: '$concreteText'"
        }
        if (-not $delegationMatch -and -not $concreteMatch) {
            Register-Error "description/CHK-DESCRIPTION" "$Path (line $($descBlock.line)) — description does not steer: no delegation-shaping phrase ('tell it', 'say which', 'invoke with', 'hand it', ...) and no concrete trigger (quoted phrase, [placeholder], path-like token). A vague description produces a vague hand-off — name the trigger scenarios and exactly what the caller should hand over."
        }
    }

    # ── model (presence-only) ──────────────────────────────────────────────
    Write-Host ""
    Write-Host "Checking model ..."
    $modelBlock = Get-CcSub "model"
    if (-not $modelBlock) { $modelBlock = Get-Block "model" }   # legacy location
    if ($modelBlock) {
        $Model = Get-KeyScalar $modelBlock
        Write-Host "✅ model: $Model — presence confirmed (value not enum-validated; per canon the tier is guidance, not a contract)"
    } else {
        Register-Note "$Path — no 'model' field: harness/session default applies. Add one under claude-code: only to pin a tier."
    }

    # ── color (exact 8-value set) ──────────────────────────────────────────
    Write-Host ""
    Write-Host "Checking color ..."
    $colorBlock = Get-CcSub "color"
    if (-not $colorBlock) { $colorBlock = Get-Block "color" }    # legacy location
    if ($colorBlock) {
        $Color = (Get-KeyScalar $colorBlock).ToLowerInvariant()
        if ($Color -in $script:ValidColors) {
            Write-Host "✅ color: $Color (one of the 8 valid Claude Code colors)"
        } else {
            Register-Error "color" "$Path (line $($colorBlock.line)) — color '$Color' is not a valid Claude Code color. Valid: $($script:ValidColors -join ', '). Use the category taxonomy (AGENTS.md 'Agent categories → colors'), never picked ad hoc."
        }
    } else {
        Register-Warning "$Path — no 'color' field under claude-code:. Assign from the category taxonomy (claude-code only; on harnesses without a color surface, skip-and-note instead of silently omitting)."
    }

    # ── CHK-TOOLS — minimal-viable tools ─────────────────────────────────────────
    Write-Host ""
    Write-Host "Checking CHK-TOOLS — tools (minimum-viable tier) ..."
    $neutralTools = @(Get-FieldList $toolsBlock | ForEach-Object { $_.ToLowerInvariant() })
    if ($toolsBlock) {
        Write-Host "✅ tools: $($neutralTools -join ', ')"
    } else {
        Register-Warning "$Path — no 'tools:' list: an omitted list grants access to all tools, which is a broad grant. List the minimum-viable tier for the job (per SKILL.md Tool Selection)."
    }

    $ccTools = @()
    $ccToolsBlock = Get-CcSub "tools"
    if ($ccToolsBlock) { $ccTools = @(Get-FieldList $ccToolsBlock | ForEach-Object { $_.ToLowerInvariant() }) }

    # Wildcard = clearly-too-broad grant: hard failure.
    $wildcards = @($neutralTools + $ccTools | Where-Object { $_ -eq "*" -or $_ -eq "**" })
    if ($wildcards.Count -gt 0) {
        Register-Error "tools/CHK-TOOLS" "$Path — wildcard tool grant '$($wildcards[0])' in 'tools:': list the minimum-viable tier instead (never '*')."
    }

    # Unknown neutral names (warning — renderer error for canonical items).
    foreach ($t in ($neutralTools | Select-Object -Unique)) {
        if ($t -notin $script:NeutralTools) {
            Register-Warning "$Path — tool '$t' is not in the neutral vocabulary ($($script:NeutralTools -join ', ')); canonical items must use neutral names (renderer maps them per harness)."
        }
    }

    # Write-capable tools on a declared read-only role: hard failure unless
    # the write grant is explicitly scoped (e.g. "never write outside
    # `design/reviews/`", "the only place you may write is ...").
    $readOnlyDecl = ($Description + "`n" + $systemPrompt) -match '(?i)(\bread-?only\b|no\s+file\s+modifications|never\s+writ(?:e|es|ing)\s+files?\b|never\s+create\s+or\s+modify\s+files?\b)'
    $readOnlyDeclPhrase = ""
    if ($readOnlyDecl) { $readOnlyDeclPhrase = $Matches[0] }
    $writableNeutral = @($neutralTools | Where-Object { $_ -in @("edit", "write") })
    if ($readOnlyDecl -and $writableNeutral.Count -gt 0) {
        $scoped = ($Description + "`n" + $systemPrompt) -match '(?i)(only\s+(under|in|to|within)|only\s+place|never\s+write\s+outside|outside\s+`[^`]+`|solely|restricted\s+to|limited\s+to|may\s+(only\s+)?write)'
        if ($scoped) {
            Write-Host "✅ CHK-TOOLS read-only declared but write grant is explicitly scoped ('$($Matches[0])') — acceptable, verified"
        } else {
            Register-Error "tools/CHK-TOOLS" "$Path — write-capable tool(s) '$($writableNeutral -join ', ')' granted while the agent declares itself read-only ('$readOnlyDeclPhrase'). Either remove edit/write or scope the grant explicitly (e.g. 'never write outside <path>')."
        }
    }

    # ── CHK-OUTPUT — output format (report-back vs do-work) ──────────────────────
    Write-Host ""
    Write-Host "Checking CHK-OUTPUT — output format ..."
    $Role = Get-AgentRole -Description $Description -Body $systemPrompt -NeutralToolList $neutralTools
    Write-Host "💡 Role classification: $Role (scoping question: does this agent report back to a calling context, or does it just do work?)"

    $hasOutputFormat = Test-OutputFormatMarker -Body $systemPrompt

    if ($Role -eq "report-back") {
        if ($hasOutputFormat) {
            Write-Host "✅ CHK-OUTPUT report-back agent defines an output section (marker found)"
        } else {
            $exemptions = Get-Exemptions -AgentName $Name
            if ($exemptions -contains "CHK-OUTPUT") {
                Register-Warning "$Path — CHK-OUTPUT exempted by allowlist for '$Name' ($(($script:ExemptionAllowlist | Where-Object { $_.name -eq $Name }).exemptions -join ', ') waived) — named exemption, see the allowlist at the top of this script."
            } else {
                Register-Error "CHK-OUTPUT" "$Path — report-back agent with NO output section. Add a sectioned output format (e.g. Summary / Critical / Major / Minor / Recommendations, or severity tiers) so the agent has a natural stopping point — or classify it as a pure do-work agent and use the brief status-line variant instead."
            }
        }
    } else {
        if ($hasOutputFormat) {
            Write-Host "✅ CHK-OUTPUT do-work agent — brief status-line variant or structured section both sanctioned; found one"
        } else {
            Write-Host "✅ CHK-OUTPUT do-work agent — output section optional (brief status line or nothing); skipping"
        }
    }

    # ── CHK-OBSTACLES — obstacles encountered ────────────────────────────────────────
    Write-Host ""
    Write-Host "Checking CHK-OBSTACLES — Obstacles Encountered ..."
    $hasObstacles = Test-ObstaclesMarker -Body $systemPrompt

    if ($Role -eq "report-back") {
        if ($hasObstacles) {
            Write-Host "✅ CHK-OBSTACLES Obstacles Encountered section present (workarounds / env quirks / special flags)"
        } else {
            $exemptions2 = Get-Exemptions -AgentName $Name
            if ($exemptions2 -contains "CHK-OBSTACLES") {
                Register-Warning "$Path — CHK-OBSTACLES exempted by allowlist for '$Name' (named exemption, see the allowlist at the top of this script)."
            } else {
                Register-Error "CHK-OBSTACLES" "$Path — report-back agent with a structured output format but no Obstacles Encountered section. Add one (setup issues, workarounds discovered, environment quirks, commands that needed a special flag, dependency problems) — without it the calling session has to rediscover the same issues next time."
            }
        }
    } else {
        Write-Host "✅ CHK-OBSTACLES do-work agent — Obstacles Encountered optional (recommended if the agent reports status back); skipping"
    }

    # ── System prompt ─────────────────────────────────────────────────────
    Write-Host ""
    Write-Host "Checking system prompt ..."
    if ([string]::IsNullOrEmpty($systemPrompt)) {
        Register-Error "system-prompt" "$Path — system prompt is empty"
    } else {
        $promptLength = $systemPrompt.Length
        Write-Host "✅ System prompt: $promptLength characters"
        if ($promptLength -lt 20) {
            Register-Error "system-prompt" "$Path — system prompt too short (minimum 20 characters)"
        }
        if ($systemPrompt -notmatch "(?i)\bYou (are|will|own|manage|run|work|act|operate|serve|review)\b|Your ") {
            Register-Warning "$Path — system prompt uses imperative voice without an opening role statement ('You are...'); consider one (per SKILL.md Opening Role Statement)."
        }
    }
}

# ── Entry point ──────────────────────────────────────────────────────────────

if ($SelfTest) {
    $fixture = Join-Path (Join-Path $PSScriptRoot "fixtures") "negative-agent.md"
    Write-Host "🧪 Self-test: validating negative fixture $fixture"
    Write-Host "   (a deliberately bad agent file that must trip EVERY check category)"
    Test-AgentFile -Path $fixture

    Write-Host ""
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    Write-Host "Self-test — category coverage (non-vacuity proof):"
    $required = @("description/CHK-DESCRIPTION", "color", "tools/CHK-TOOLS", "CHK-OUTPUT", "CHK-OBSTACLES")
    $allFired = $true
    foreach ($cat in $required) {
        $count = 0
        if ($script:Fired.ContainsKey($cat)) { $count = $script:Fired[$cat] }
        if ($count -gt 0) {
            Write-Host "  ✅ $cat — FIRED ($count error(s))"
        } else {
            Write-Host "  ❌ $cat — did NOT fire (check is vacuous or fixture misses it)"
            $allFired = $false
        }
    }
    Write-Host ""
    if ($script:ErrorCount -eq 0) {
        Write-Host "❌ Self-test FAILED: fixture passed — no check category fired"
        exit 1
    } elseif (-not $allFired) {
        Write-Host "❌ Self-test FAILED: $($script:ErrorCount) error(s), but not every required category fired"
        exit 1
    } else {
        Write-Host "✅ Self-test PASSED: every required category fired ($($script:ErrorCount) errors on the fixture)"
        exit 0
    }
}

if ([string]::IsNullOrEmpty($AgentFile)) {
    Write-Host "Usage: validate-agent.ps1 <path/to/agent.md>"
    Write-Host "       validate-agent.ps1 -SelfTest"
    Write-Host ""
    Write-Host "Validates an agent file against the build-agent canon:"
    Write-Host "  - frontmatter structure and closing ---"
    Write-Host "  - name: required, kebab-case, 3-50 characters"
    Write-Host "  - description: required; CHK-DESCRIPTION steering check (concrete triggers + hand-over shaping)"
    Write-Host "  - model: claude-code: sub-section, presence-only (no value validation)"
    Write-Host "  - color: claude-code: sub-section, one of the 8 valid Claude Code colors (red, blue, green, yellow, purple, orange, pink, cyan)"
    Write-Host "  - CHK-OUTPUT output format: report-back agents need an output section; do-work agents may omit (brief status line)"
    Write-Host "  - CHK-OBSTACLES Obstacles Encountered: required for report-back agents, optional for do-work"
    Write-Host "  - CHK-TOOLS tools: minimum-viable tier — no '*', no write on declared read-only roles, neutral vocabulary only"
    Write-Host "  - system prompt presence and basic structure"
    Write-Host "  - -SelfTest: prove every check category fires against scripts/fixtures/negative-agent.md"
    exit 1
}

Write-Host "🔍 Validating agent file: $AgentFile"
Test-AgentFile -Path $AgentFile

Write-Host ""
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if ($script:ErrorCount -eq 0 -and $script:WarningCount -eq 0) {
    Write-Host "✅ All checks passed!"
    exit 0
} elseif ($script:ErrorCount -eq 0) {
    Write-Host "⚠️  Validation passed with $script:WarningCount warning(s)"
    exit 0
} else {
    Write-Host "❌ Validation failed with $script:ErrorCount error(s) and $script:WarningCount warning(s)"
    exit 1
}
