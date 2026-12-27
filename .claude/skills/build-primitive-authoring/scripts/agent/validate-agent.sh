#!/usr/bin/env bash
# Agent File Validator (bash twin of validate-agent.ps1)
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
#   validate-agent.sh <path/to/agent.md>   (validate one file)
#   validate-agent.sh --selftest          (negative fixture)
#   validate-agent.sh -SelfTest            (same)
#
# --selftest runs against scripts/fixtures/negative-agent.md — a deliberately
# bad agent file that should trip EVERY check category (CHK-DESCRIPTION, color, CHK-TOOLS, CHK-OUTPUT,
# CHK-OBSTACLES). The self-test exits non-zero unless every category fires independently,
# proving the checks are non-vacuous.
#
# Requires bash 4+ (associative arrays, printf -v).
#
# NOTE: this twin was ported from validate-agent.ps1 by hand and reviewed
# statically; it is not executable on Windows (no bash) and is therefore
# verified by parity review only.

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── Canon data ───────────────────────────────────────────────────────────────

# The EXACT set of valid Claude Code colors. There are only 8; everything
# else (including `magenta`) is invalid on the claude-code harness.
VALID_COLORS="red blue green yellow purple orange pink cyan"

# The neutral tool vocabulary (canonical-formats.md §1). Neutral items must be
# written with these names; unknown names are renderer errors for canonical
# items, so the validator flags them (warning — a deploy-side error).
NEUTRAL_TOOLS="read edit write bash pwsh glob grep agent subagent web_search web_fetch ask_user_question todo_write plan exit_plan_mode"

# Per-check exemption allowlist — deliberately minimal, named agents only,
# never a blanket skip. Each entry waives exactly the listed checks and
# nothing else; anything not listed still runs.
# Syntax: EXEMPTIONS[<agent-name>]="CHK-OUTPUT CHK-OBSTACLES"  (space-separated check names)
# Intentionally EMPTY since T4 of ARSENAL-78 (2026-09-15): ponytail gained a
# status-line output section, so no agent needs an exemption. Add an entry
# here only with a documented reason (and mirror it in validate-agent.ps1).
declare -A EXEMPTIONS=(
)

# ── State ────────────────────────────────────────────────────────────────────

ERROR_COUNT=0
WARNING_COUNT=0
FIRED_CATS=""   # space-separated categories that raised >=1 error (self-test)

err() { # err <category> <message>
  ERROR_COUNT=$((ERROR_COUNT + 1))
  case " $FIRED_CATS " in
    *" $1 "*) ;;
    *) FIRED_CATS="$FIRED_CATS $1" ;;
  esac
  printf '%s\n' "❌ $2"
}
warn() { WARNING_COUNT=$((WARNING_COUNT + 1)); printf '%s\n' "⚠️  $1"; }
note() { printf '%s\n' "💡 $1"; }
pass() { printf '%s\n' "✅ $1"; }

# ── Frontmatter parsing (mirrors render-lib.ps1 + validate-agent.ps1) ────────

# Parse top-level blocks of the frontmatter. Writes:
#   FM_KEYS     (space-separated keys in order)
#   FM_LINE_<k> (1-based file line of the key line)
#   FM_RAW_<k>  (all block lines joined by literal newlines)
# The `claude-code:` block is stored under the safe name `cc` (its hyphen
# cannot appear in a variable name).
# Handles double-quoted values that span physical lines (a continuation line
# inside a quoted scalar is not a new key, even at column 0).
parse_frontmatter() { # parse_frontmatter <file> <first-line> <last-line>
  local file="$1" first_line="$2" last_line="$3"
  local key="" line="" raw="" val="" is_quoted=0 i
  FM_KEYS=""
  for ((i = first_line; i <= last_line; i++)); do
    line="$(sed -n "${i}p" "$file")"
    if [[ $is_quoted -eq 0 && "$line" =~ ^[A-Za-z0-9_-]+: ]]; then
      if [[ -n "$key" ]]; then
        printf -v "FM_RAW_$key" '%s' "$raw"
      fi
      key="${line%%:*}"
      if [[ "$key" == "claude-code" ]]; then
        key="cc"
      fi
      val="${line#*:}"; val="${val#"${val%%[![:space:]]*}"}"
      FM_KEYS="$FM_KEYS $key"
      printf -v "FM_LINE_$key" '%d' "$i"
      raw="$line"
      if [[ "$val" == \"* ]]; then
        if [[ "$val" =~ \"(\\.|[^\"\\])*\"$ ]]; then is_quoted=0; else is_quoted=1; fi
      fi
    elif [[ -n "$key" ]]; then
      raw="$raw"$'\n'"$line"
      if [[ $is_quoted -eq 1 ]]; then
        if [[ "$line" =~ \"(\\.|[^\"\\])*\"$ ]]; then is_quoted=0; fi
      fi
    fi
  done
  if [[ -n "$key" ]]; then
    printf -v "FM_RAW_$key" '%s' "$raw"
  fi
}

# 1-based file line of a top-level key, or "n/a" if absent.
fm_line() { # fm_line <key>
  local k="$1"
  if [[ " $FM_KEYS " == *" $k "* ]]; then
    eval "printf '%s' \"\$FM_LINE_$k\""
  else
    printf 'n/a'
  fi
}

# Scalar value of a key line: "name: foo" -> "foo", "  model: opus" -> "opus".
# Accepts 0-2 leading spaces so legacy top-level fields parse the same as
# claude-code: sub-fields.
key_scalar() { # key_scalar <line>
  local line="$1"
  line="$(printf '%s\n' "$line" | sed -E 's/^ ? ?[A-Za-z0-9_-]+:[[:space:]]*(.*)$/\1/' | sed -E 's/[[:space:]]+$//')"
  printf '%s' "$line"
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
field_value() { # field_value <key>
  local key="$1" raw="" first="" joined="" out="" line="" cont=""
  eval "raw=\"\${FM_RAW_$key:-}\""
  first="$(key_scalar "$(printf '%s\n' "$raw" | head -n 1)")"
  if [[ "$first" == \|* ]]; then
    out="$(printf '%s\n' "$raw" | tail -n +2 | sed -E 's/^[[:space:]]*(.*[^[:space:]])[[:space:]]*$/\1/')"
    printf '%s' "$out"
    return 0
  fi
  if [[ "$first" == \"* ]]; then
    joined="$(printf '%s' "$raw" | sed -E 's/^[A-Za-z0-9_-]+:[[:space:]]*//')"
    joined="$(printf '%s' "$joined" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
    if [[ "${joined:0:1}" == '"' && "${joined: -1}" == '"' && ${#joined} -ge 2 ]]; then
      joined="${joined:1:${#joined}-2}"
    fi
    joined="${joined//\\n/$'\n'}"
    joined="${joined//\\\"/\"}"
    joined="${joined//\\\\/\\}"
    printf '%s' "$joined"
    return 0
  fi
  if [[ "$first" == \'* ]]; then
    joined="$(printf '%s' "$raw" | sed -E 's/^[A-Za-z0-9_-]+:[[:space:]]*//')"
    joined="$(printf '%s' "$joined" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
    if [[ "${joined:0:1}" == "'" && "${joined: -1}" == "'" && ${#joined} -ge 2 ]]; then
      joined="${joined:1:${#joined}-2}"
    fi
    joined="${joined//''/\'}"
    printf '%s' "$joined"
    return 0
  fi
  # Plain scalar: YAML plain scalars may span multiple continuation lines.
  # Join indented, non-blank lines with a single space (folded semantics).
  # The scalar ends at the first blank line or a line starting at column 0
  # (a new key or bare prose — not a continuation).
  out="$first"
  while IFS= read -r line; do
    if [[ -z "$line" || ! "$line" =~ ^[[:space:]] ]]; then
      break
    fi
    cont="$(printf '%s\n' "$line" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
    if [[ -z "$cont" ]]; then
      break
    fi
    if [[ -z "$out" ]]; then
      out="$cont"
    else
      out="$out $cont"
    fi
  done < <(printf '%s\n' "$raw" | tail -n +2)
  printf '%s' "$out"
}

# Split the claude-code: block's indented sub-keys. Writes:
#   SUB_KEYS       (space-separated sub-keys in order)
#   SUB_LINE_<sub> (1-based FILE line of the sub-key line)
#   SUB_RAW_<sub>  (raw sub-block lines joined by newlines)
# Sub-key names in real files are plain identifiers (model, color, effort,
# memory, background, skills, tools), so no hyphens appear in var names here.
parse_cc_sub_blocks() { # parse_cc_sub_blocks <claude-code-raw> <claude-code-line>
  local raw="$1" parent_line="$2" key="" line="" sub="" current=""
  local -a lines=() i
  SUB_KEYS=""
  IFS=$'\n' read -r -d '' -a lines <<<"$raw" || true
  for ((i = 0; i < ${#lines[@]}; i++)); do
    line="${lines[$i]}"
    if [[ "$line" =~ ^\ \ [A-Za-z0-9_-]+: ]]; then
      if [[ -n "$current" ]]; then
        printf -v "SUB_RAW_$current" '%s' "$sub"
      fi
      current="${line%%:*}"
      SUB_KEYS="$SUB_KEYS $current"
      printf -v "SUB_LINE_$current" '%d' $((parent_line + i))
      sub="$line"
    elif [[ -n "$current" && -n "$(printf '%s' "$line" | tr -d '[:space:]')" ]]; then
      sub="$sub"$'\n'"$line"
    fi
  done
  if [[ -n "$current" ]]; then
    printf -v "SUB_RAW_$current" '%s' "$sub"
  fi
}

# Scalar of a claude-code sub-key line.
cc_sub_value() { # cc_sub_value <subkey>
  local subkey="$1" line=""
  eval "line=\"\$(printf '%s' \"\${SUB_RAW_$subkey:-}\" | head -n 1)\""
  printf '%s' "$(key_scalar "$line")"
}

# List values of a block: "    - read" items, or legacy inline forms
# (flow arrays "[Read, Glob]" and comma-separated scalars). Returns the raw
# (unquoted) item strings, one per line.
field_list() { # field_list <raw-block>
  local raw="$1" first="" item
  first="$(key_scalar "$(printf '%s\n' "$raw" | head -n 1)")"
  if [[ "$first" =~ ^\[(.*)\]$ ]]; then
    local -a items=()
    IFS=',' read -r -a items <<<"${BASH_REMATCH[1]}"
    for item in "${items[@]:-}"; do
      item="$(printf '%s' "$item" | sed -E 's/^[[:space:]]*//; s/[[:space:]]*$//; s/^"(.*)"$/\1/; s/^'\''(.*)'\''$/\1/')"
      [[ -n "$item" ]] && printf '%s\n' "$item"
    done
    return 0
  fi
  if [[ "$first" == *,* ]]; then
    local -a items=()
    IFS=',' read -r -a items <<<"$first"
    for item in "${items[@]:-}"; do
      item="$(printf '%s' "$item" | sed -E 's/^[[:space:]]*//; s/[[:space:]]*$//; s/^"(.*)"$/\1/; s/^'\''(.*)'\''$/\1/')"
      [[ -n "$item" ]] && printf '%s\n' "$item"
    done
    return 0
  fi
  printf '%s\n' "$raw" | sed -n -E 's/^ {2,4}- (.*)$/\1/p' | sed -E 's/[[:space:]]+$//; s/^"(.*)"$/\1/; s/^'\''(.*)'\''$/\1/'
}

# ── Check helpers ───────────────────────────────────────────────────────────

in_list() { # in_list <item> <space-separated-list>
  local item="$1" list="$2" e
  for e in $list; do
    [[ "$e" == "$item" ]] && return 0
  done
  return 1
}

# Agent role classification: does this agent report back to a calling context
# (its product is findings/output), or does it just do work (its product is
# file changes)? Conservative default = report-back. Classification keys on
# the DESCRIPTION first (body-only tokens are unreliable — e.g. code-builder's
# body mentions "reviews the working tree"); then on write-capable tools.
agent_role() { # agent_role <description> <tools>
  local desc="$1" tools="$2" t
  if printf '%s\n' "$desc" | grep -Eiq '[[:<:]](review|reviews|reviewing|reviewed|audit[a-z]*|analyz[a-z]*|analysis|analyses|assess[a-z]*|judg[a-z]*|evaluat[a-z]*|validat[a-z]*|explain[a-z]*|research[a-z]*|inspect[a-z]*|examin[a-z]*|critic[a-z]*|findings?|catalog[a-z]*)[[:>:]]'; then
    printf 'report-back'
    return 0
  fi
  for t in $tools; do
    if [[ "$t" == "edit" || "$t" == "write" ]]; then
      printf 'do-work'
      return 0
    fi
  done
  printf 'report-back'
}

# Output-format markers recognized in the agent body (line-based, case-i).
has_output_format_marker() { # <body>
  local body="$1"
  printf '%s\n' "$body" | grep -Eiq '^[[:space:]]*#{1,6}[[:space:]]*output' && return 0        # ## Output / ## Output discipline
  printf '%s\n' "$body" | grep -Eiq '^[[:space:]]*\*\*output[[:space:]]+format[^*]*\*\*' && return 0  # **Output Format:**
  printf '%s\n' "$body" | grep -Eiq '^[[:space:]]*\*\*output[[:space:]]+format\*\*' && return 0  # **Output Format:**
  printf '%s\n' "$body" | grep -Eiq '^[[:space:]]*output[[:space:]]*:' && return 0              # Output: ✅ Compliant / ...
  printf '%s\n' "$body" | grep -Eiq '^[[:space:]]*#{1,6}.*[[:<:]]format[[:>:]]' && return 0     # ## Delta Card format / ## index.md format
  printf '%s\n' "$body" | grep -Eiq '[[:<:]]following[[:space:]]+format[[:>:]]' && return 0   # "Deliver ... in the following format:"
  return 1
}

# Obstacles-Encountered markers: a line that starts (after decorations) with
# "obstacles" — heading, bold inline, or bullet form.
has_obstacles_marker() { # <body>
  printf '%s\n' "$1" | grep -Eiq '^[[:space:]]*[#* -]*obstacles[[:>:]]' && return 0
  return 1
}

# ── Main validation ──────────────────────────────────────────────────────────

validate_agent() { # validate_agent <path>
  local path="$1"
  local fm_end=0 lines_total=0 block_line=""
  local key="" name="" desc="" body="" system_prompt="" first=""
  local model="" color="" color_lc="" tools="" cc_tools="" t="" role="" exemptions=""
  local has_ofm=0 has_obst=0

  printf '\nChecking %s ...\n\n' "$path"

  if [[ ! -f "$path" ]]; then
    err frontmatter "$path — file not found"
    return 1
  fi
  pass "$path exists"

  lines_total="$(wc -l < "$path")"
  if [[ "$(sed -n '1p' "$path")" != "---" ]]; then
    err frontmatter "$path (line 1) — file must start with YAML frontmatter (---)"
    return 1
  fi
  pass 'Frontmatter starts at line 1'

  fm_end="$(grep -n '^---$' "$path" | head -n 2 | tail -n 1 | cut -d: -f1)"
  if [[ -z "$fm_end" ]]; then
    err frontmatter "$path — frontmatter not closed (missing second ---)"
    return 1
  fi
  pass 'Frontmatter properly closed'

  parse_frontmatter "$path" 2 "$((fm_end - 1))"
  body="$(sed -n "$((fm_end + 1)),\$p" "$path")"
  system_prompt="$(printf '%s' "$body" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"

  # ── Legacy-location warnings (mirror render-lib.ps1 tolerance) ──────────
  for key in model color effort memory background skills; do
    if [[ " $FM_KEYS " == *" $key "* ]]; then
      warn "$path (line $(fm_line $key)) — legacy top-level '$key' field: canon nests claude-code-only fields under 'claude-code:'. Tolerated (renderer still honors it), but new files should use the claude-code: sub-section."
    fi
  done

  if [[ " $FM_KEYS " == *" cc "* ]]; then
    parse_cc_sub_blocks "$(eval "printf '%s' \"\$FM_RAW_cc\"")" "$(fm_line cc)"
  else
    SUB_KEYS=""
  fi

  # ── name ────────────────────────────────────────────────────────────────
  printf '\nChecking name ...\n'
  name="$(field_value name)"
  if [[ -z "$name" ]]; then
    err name "$path (line $(fm_line name)) — missing required field 'name'"
  else
    pass "name: $name"
    if ! printf '%s' "$name" | grep -Eq '^[a-z0-9]+(-[a-z0-9]+)*$'; then
      err name "$path (line $(fm_line name)) — name '$name' must be kebab-case (lowercase letters, digits, hyphens)"
    fi
    if [[ ${#name} -lt 3 ]]; then
      err name "$path (line $(fm_line name)) — name too short (minimum 3 characters)"
    elif [[ ${#name} -gt 50 ]]; then
      err name "$path (line $(fm_line name)) — name too long (maximum 50 characters)"
    fi
    if printf '%s' "$name" | grep -Eq '^(helper|assistant|agent|tool)$'; then
      warn "$path (line $(fm_line name)) — name is too generic: $name"
    fi
  fi

  # ── description / CHK-DESCRIPTION steering ─────────────────────────────────────────────
  printf '\nChecking CHK-DESCRIPTION — description steering ...\n'
  desc="$(field_value description)"
  if [[ -z "$desc" ]]; then
    err description/CHK-DESCRIPTION "$path (line $(fm_line description)) — missing required field 'description'"
  else
    pass "description: ${#desc} characters"
    if [[ ${#desc} -lt 40 ]]; then
      err description/CHK-DESCRIPTION "$path (line $(fm_line description)) — description is too short (${#desc} chars) to steer a delegating context; name concrete trigger scenarios and what to hand over"
    fi

    # Steering signals:
    #  - delegation-shaping: language that tells the calling agent what to
    #    hand over (files, inputs, expected return shape)
    #  - concrete trigger: a quoted trigger phrase, a [placeholder], or a
    #    path-like token — specific nouns instead of a topic area
    if printf '%s' "$desc" | grep -Eiq '[[:<:]](tell it|tell the|hand it|hand the|say which|provide the|invoke with|invoked by|when delegating|precisely which|precisely what|say what|give it)[[:>:]]'; then
      pass 'CHK-DESCRIPTION delegation-shaping signal found'
    fi
    if printf '%s' "$desc" | grep -Eiq '("|\[[^]]+\]|[a-z0-9_.-]+/)'; then
      pass 'CHK-DESCRIPTION concrete-trigger signal found'
    fi
    if ! printf '%s' "$desc" | grep -Eiq '[[:<:]](tell it|tell the|hand it|hand the|say which|provide the|invoke with|invoked by|when delegating|precisely which|precisely what|say what|give it)[[:>:]]' \
       && ! printf '%s' "$desc" | grep -Eiq '("|\[[^]]+\]|[a-z0-9_.-]+/)'; then
      err description/CHK-DESCRIPTION "$path (line $(fm_line description)) — description does not steer: no delegation-shaping phrase ('tell it', 'say which', 'invoke with', 'hand it', ...) and no concrete trigger (quoted phrase, [placeholder], path-like token). A vague description produces a vague hand-off — name the trigger scenarios and exactly what the caller should hand over."
    fi
  fi

  # ── model (presence-only) ────────────────────────────────────────────────
  printf '\nChecking model ...\n'
  model="$(cc_sub_value model 2>/dev/null)"
  if [[ -z "$model" && " $FM_KEYS " == *" model "* ]]; then
    model="$(key_scalar "$(eval "printf '%s' \"\$FM_RAW_model\"" | head -n 1)")"
  fi
  if [[ -n "$model" ]]; then
    pass "model: $model — presence confirmed (value not enum-validated; per canon the tier is guidance, not a contract)"
  else
    note "$path — no 'model' field: harness/session default applies. Add one under claude-code: only to pin a tier."
  fi

  # ── color (exact 8-value set) ─────────────────────────────────────────────
  printf '\nChecking color ...\n'
  color="$(cc_sub_value color 2>/dev/null)"
  if [[ -z "$color" && " $FM_KEYS " == *" color "* ]]; then
    color="$(key_scalar "$(eval "printf '%s' \"\$FM_RAW_color\"" | head -n 1)")"
  fi
  if [[ -n "$color" ]]; then
    color_lc="$(printf '%s' "$color" | tr 'A-Z' 'a-z')"
    if in_list "$color_lc" "$VALID_COLORS"; then
      pass "color: $color_lc (one of the 8 valid Claude Code colors)"
    else
      err color "$path (line $(fm_line color)) — color '$color_lc' is not a valid Claude Code color. Valid: $VALID_COLORS. Use the category taxonomy (AGENTS.md 'Agent categories → colors'), never picked ad hoc."
    fi
  else
    warn "$path (line $(fm_line cc)) — no 'color' field under claude-code:. Assign from the category taxonomy (claude-code only; on harnesses without a color surface, skip-and-note instead of silently omitting)."
  fi

  # ── CHK-TOOLS — minimal-viable tools ───────────────────────────────────────────
  printf '\nChecking CHK-TOOLS — tools (minimum-viable tier) ...\n'
  tools=""
  if [[ " $FM_KEYS " == *" tools "* ]]; then
    tools="$(field_list "$(eval "printf '%s' \"\$FM_RAW_tools\"")" | tr 'A-Z' 'a-z' | tr '\n' ' ')"
    tools="$(printf '%s' "$tools" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
    pass "tools: $tools"
  else
    warn "$path — no 'tools:' list: an omitted list grants access to all tools, which is a broad grant. List the minimum-viable tier for the job (per SKILL.md Tool Selection)."
  fi

  cc_tools=""
  if [[ " $SUB_KEYS " == *" tools "* ]]; then
    cc_tools="$(field_list "$(eval "printf '%s' \"\$SUB_RAW_tools\"")" | tr 'A-Z' 'a-z' | tr '\n' ' ')"
    cc_tools="$(printf '%s' "$cc_tools" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
  fi

  # Wildcard = clearly-too-broad grant: hard failure.
  for t in $tools $cc_tools; do
    if [[ "$t" == "*" || "$t" == "**" ]]; then
      err tools/CHK-TOOLS "$path — wildcard tool grant '$t' in 'tools:': list the minimum-viable tier instead (never '*')."
      break
    fi
  done

  # Unknown neutral names (warning — renderer error for canonical items).
  for t in $(printf '%s\n' $tools | sort -u); do
    if ! in_list "$t" "$NEUTRAL_TOOLS"; then
      warn "$path — tool '$t' is not in the neutral vocabulary ($NEUTRAL_TOOLS); canonical items must use neutral names (renderer maps them per harness)."
    fi
  done

  # Write-capable tools on a declared read-only role: hard failure unless
  # the write grant is explicitly scoped (e.g. "never write outside
  # `design/reviews/`", "the only place you may write is ...").
  if printf '%s\n%s' "$desc" "$system_prompt" | grep -Eiq '([[:<:]]read-?only[[:>:]]|no[[:space:]]+file[[:space:]]+modifications|never[[:space:]]+writ(e|es|ing)[[:space:]]+files?[[:>:]]|never[[:space:]]+create[[:space:]]+or[[:space:]]+modify[[:space:]]+files?[[:>:]])'; then
    if in_list "edit" "$tools" || in_list "write" "$tools"; then
      if printf '%s\n%s' "$desc" "$system_prompt" | grep -Eiq '(only[[:space:]]+(under|in|to|within)|only[[:space:]]+place|never[[:space:]]+write[[:space:]]+outside|outside[[:space:]]+`[^`]+`|solely|restricted[[:space:]]+to|limited[[:space:]]+to|may[[:space:]]+(only[[:space:]])?write)'; then
        pass 'CHK-TOOLS read-only declared but write grant is explicitly scoped — acceptable, verified'
      else
        err tools/CHK-TOOLS "$path — write-capable tool(s) granted ('edit'/'write') while the agent declares itself read-only. Either remove edit/write or scope the grant explicitly (e.g. 'never write outside <path>')."
      fi
    fi
  fi

  # ── CHK-OUTPUT — output format (report-back vs do-work) ─────────────────────────
  printf '\nChecking CHK-OUTPUT — output format ...\n'
  role="$(agent_role "$desc" "$tools")"
  note "Role classification: $role (scoping question: does this agent report back to a calling context, or does it just do work?)"

  if has_output_format_marker "$system_prompt"; then
    has_ofm=1
  else
    has_ofm=0
  fi

  exemptions="${EXEMPTIONS[$name]:-}"
  if [[ "$role" == "report-back" ]]; then
    if [[ $has_ofm -eq 1 ]]; then
      pass 'CHK-OUTPUT report-back agent defines an output section (marker found)'
    elif [[ " $exemptions " == *" CHK-OUTPUT "* ]]; then
      warn "$path — CHK-OUTPUT exempted by allowlist for '$name' (exemptions: $exemptions) — named exemption, see the allowlist at the top of this script."
    else
      err CHK-OUTPUT "$path — report-back agent with NO output section. Add a sectioned output format (e.g. Summary / Critical / Major / Minor / Recommendations, or severity tiers) so the agent has a natural stopping point — or classify it as a pure do-work agent and use the brief status-line variant instead."
    fi
  else
    if [[ $has_ofm -eq 1 ]]; then
      pass 'CHK-OUTPUT do-work agent — brief status-line variant or structured section both sanctioned; found one'
    else
      pass 'CHK-OUTPUT do-work agent — output section optional (brief status line or nothing); skipping'
    fi
  fi

  # ── CHK-OBSTACLES — obstacles encountered ───────────────────────────────────────────
  printf '\nChecking CHK-OBSTACLES — Obstacles Encountered ...\n'
  if has_obstacles_marker "$system_prompt"; then
    has_obst=1
  else
    has_obst=0
  fi

  if [[ "$role" == "report-back" ]]; then
    if [[ $has_obst -eq 1 ]]; then
      pass 'CHK-OBSTACLES Obstacles Encountered section present (workarounds / env quirks / special flags)'
    elif [[ " $exemptions " == *" CHK-OBSTACLES "* ]]; then
      warn "$path — CHK-OBSTACLES exempted by allowlist for '$name' (exemptions: $exemptions) — named exemption, see the allowlist at the top of this script."
    else
      err CHK-OBSTACLES "$path — report-back agent with a structured output format but no Obstacles Encountered section. Add one (setup issues, workarounds discovered, environment quirks, commands that needed a special flag, dependency problems) — without it the calling session has to rediscover the same issues next time."
    fi
  else
    pass 'CHK-OBSTACLES do-work agent — Obstacles Encountered optional (recommended if the agent reports status back); skipping'
  fi

  # ── System prompt ───────────────────────────────────────────────────────
  printf '\nChecking system prompt ...\n'
  if [[ -z "$system_prompt" ]]; then
    err system-prompt "$path — system prompt is empty"
  else
    pass "System prompt: ${#system_prompt} characters"
    if [[ ${#system_prompt} -lt 20 ]]; then
      err system-prompt "$path — system prompt too short (minimum 20 characters)"
    fi
    if ! printf '%s\n' "$system_prompt" | grep -Eiq '([[:<:]]You[[:>:]][[:space:]]+(are|will|own|manage|run|work|act|operate|serve|review)|Your[[:space:]])'; then
      warn "$path — system prompt uses imperative voice without an opening role statement ('You are...'); consider one (per SKILL.md Opening Role Statement)."
    fi
  fi
}

# ── Entry point ──────────────────────────────────────────────────────────────

SELF_TEST=0
ARG=""
for arg in "$@"; do
  case "$arg" in
    --selftest|-SelfTest) SELF_TEST=1 ;;
    *) ARG="$arg" ;;
  esac
done

if [[ $SELF_TEST -eq 1 ]]; then
  printf '%s\n' "🧪 Self-test: validating negative fixture $SCRIPT_DIR/fixtures/negative-agent.md"
  printf '%s\n' '   (a deliberately bad agent file that must trip EVERY check category)'
  validate_agent "$SCRIPT_DIR/fixtures/negative-agent.md"

  printf '\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n'
  printf 'Self-test — category coverage (non-vacuity proof):\n'
  ALL_FIRED=1
  for cat in description/CHK-DESCRIPTION color tools/CHK-TOOLS CHK-OUTPUT CHK-OBSTACLES; do
    if [[ " $FIRED_CATS " == *" $cat "* ]]; then
      printf '  %s\n' "✅ $cat — FIRED"
    else
      printf '  %s\n' "❌ $cat — did NOT fire (check is vacuous or fixture misses it)"
      ALL_FIRED=0
    fi
  done
  printf '\n'
  if [[ $ERROR_COUNT -eq 0 ]]; then
    printf '%s\n' '❌ Self-test FAILED: fixture passed — no check category fired'
    exit 1
  elif [[ $ALL_FIRED -eq 0 ]]; then
    printf '❌ Self-test FAILED: %d error(s), but not every required category fired\n' "$ERROR_COUNT"
    exit 1
  else
    printf '✅ Self-test PASSED: every required category fired (%d errors on the fixture)\n' "$ERROR_COUNT"
    exit 0
  fi
fi

if [[ -z "$ARG" ]]; then
  cat <<'EOF'
Usage: validate-agent.sh <path/to/agent.md>
       validate-agent.sh --selftest

Validates an agent file against the build-agent canon:
  - frontmatter structure and closing ---
  - name: required, kebab-case, 3-50 characters
  - description: required; CHK-DESCRIPTION steering check (concrete triggers + hand-over shaping)
  - model: claude-code: sub-section, presence-only (no value validation)
  - color: claude-code: sub-section, one of the 8 valid Claude Code colors (red, blue, green, yellow, purple, orange, pink, cyan)
  - CHK-OUTPUT output format: report-back agents need an output section; do-work agents may omit (brief status line)
  - CHK-OBSTACLES Obstacles Encountered: required for report-back agents, optional for do-work
  - CHK-TOOLS tools: minimum-viable tier — no '*', no write on declared read-only roles, neutral vocabulary only
  - system prompt presence and basic structure
  - --selftest: prove every check category fires against scripts/fixtures/negative-agent.md
EOF
  exit 1
fi

printf '%s\n' "🔍 Validating agent file: $ARG"
validate_agent "$ARG"

printf '\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n'

if [[ $ERROR_COUNT -eq 0 && $WARNING_COUNT -eq 0 ]]; then
  printf '%s\n' '✅ All checks passed!'
  exit 0
elif [[ $ERROR_COUNT -eq 0 ]]; then
  printf '⚠️  Validation passed with %d warning(s)\n' "$WARNING_COUNT"
  exit 0
else
  printf '❌ Validation failed with %d error(s) and %d warning(s)\n' "$ERROR_COUNT" "$WARNING_COUNT"
  exit 1
fi
