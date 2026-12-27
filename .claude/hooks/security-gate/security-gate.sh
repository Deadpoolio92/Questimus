#!/usr/bin/env bash
# security-gate.sh — PreToolUse hook, blocks destructive Bash / PowerShell / run_command commands
# Deploy to: .claude/hooks/security-gate/ (CC) / .dsh/hooks/security-gate/ (DSH) / .agents/hooks/security-gate/ (Antigravity)
# Hook event: PreToolUse -> bash | pwsh | run_command
# Exit 2 + permissionDecision: "deny" (Claude Code / DSH); Exit 0 + decision: "deny"/"allow" (Antigravity)
# Fail-closed when Python is missing or non-empty payload JSON is malformed (exit 2 + stderr).

set -euo pipefail

INPUT=$(cat)

# Empty stdin -> nothing to gate
if [ -z "${INPUT//[[:space:]]/}" ]; then
  exit 0
fi

# Resolve python interpreter (python3 on Linux/macOS; python on some Windows setups)
PYTHON_BIN=""
if command -v python3 >/dev/null 2>&1 && python3 -c "import sys" >/dev/null 2>&1; then
  PYTHON_BIN="python3"
elif command -v python >/dev/null 2>&1 && python -c "import sys" >/dev/null 2>&1; then
  PYTHON_BIN="python"
fi

if [ -z "$PYTHON_BIN" ]; then
  ERR_MSG="BLOCKED by security-gate: python3/python not found; cannot parse hook payload safely (fail-closed)."
  echo "$ERR_MSG" >&2
  printf '{"decision":"deny","reason":"%s","permissionDecision":"deny","permissionDecisionReason":"%s","hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' \
    "$ERR_MSG" "$ERR_MSG" "$ERR_MSG"
  exit 2
fi

# Parse JSON, flatten multiline commands, and run portable Python regex matching (1:1 parity with security-gate.ps1)
printf '%s' "$INPUT" | "$PYTHON_BIN" -c '
import json
import re
import sys

raw = sys.stdin.read()
if not raw.strip():
    sys.exit(0)

def emit_deny(reason, ev="PreToolUse"):
    out = {
        "decision": "deny",
        "reason": reason,
        "permissionDecision": "deny",
        "permissionDecisionReason": reason,
        "hookSpecificOutput": {
            "hookEventName": ev,
            "permissionDecision": "deny",
            "permissionDecisionReason": reason,
        },
    }
    print(json.dumps(out, separators=(",", ":")))

try:
    d = json.loads(raw)
except Exception:
    d = None

if not isinstance(d, dict):
    err = "BLOCKED by security-gate: malformed hook payload JSON (fail-closed)."
    print(err, file=sys.stderr)
    emit_deny(err)
    sys.exit(2)

ev = str(d.get("hook_event_name") or "PreToolUse")
ti = d.get("tool_input")
tc = d.get("toolCall")
tc_args = tc.get("args") if isinstance(tc, dict) else None

is_antigravity = False
cmd = ""
if isinstance(ti, dict) and ti.get("command") is not None:
    cmd = str(ti.get("command"))
elif isinstance(tc_args, dict) and tc_args.get("CommandLine") is not None:
    cmd = str(tc_args.get("CommandLine"))
    is_antigravity = True

# Flatten multiline commands so .* patterns cannot be bypassed by embedded newlines
cmd_flat = re.sub(r"[\r\n]+", " ", cmd)

PATTERNS = [
    r"rm -rf",
    r"rm -fr",
    r"\brm\b.*(\s-[a-zA-Z]*r[a-zA-Z]*f|\s-[a-zA-Z]*f[a-zA-Z]*r)\b",
    r"\brm\b.*(\s-[a-zA-Z]*r[a-zA-Z]*\b.*\s-[a-zA-Z]*f[a-zA-Z]*\b|\s-[a-zA-Z]*f[a-zA-Z]*\b.*\s-[a-zA-Z]*r[a-zA-Z]*\b)",
    r"\brm\b.*(--recursive.*--force|--force.*--recursive)",
    r"\b(Remove-Item|ri|del|erase|rd|rmdir|rm)\b.*(\s-r[a-z]*\b.*\s-fo[a-z]*\b|\s-fo[a-z]*\b.*\s-r[a-z]*\b)",
    r"git push\b.*\s--force(\s|$)",
    r"git push\b.*\s-f(\s|$)",
    r"git reset --hard",
    r"git clean -fd",
    r"git clean -f",
    r"git branch -D",
    r"git checkout \.",
    r"git restore \.",
    r"DROP TABLE",
    r"DROP DATABASE",
    r"\bTRUNCATE\s+TABLE\s+[a-zA-Z0-9_.\"`]+",
    r"(^|[;\"\x27\(\s])TRUNCATE\s+[a-zA-Z0-9_.\"`]+(\s+(CASCADE|RESTRICT|RESTART\s+IDENTITY|CONTINUE\s+IDENTITY))?\s*($|[;\"\x27\)])",
    r"(^|[;&|]\s*)truncate\b",
    r"DELETE FROM .* WHERE 1=1",
    r"mkfs",
    r"dd if=",
    r"chmod -R 777",
    r"sudo rm",
    r":\(\)\{:\|:&\};:",
]

for pat in PATTERNS:
    if re.search(pat, cmd_flat, re.IGNORECASE):
        msg = f"BLOCKED by security-gate: destructive pattern detected ({pat})."
        print(msg, file=sys.stderr)
        print(f"   Pattern: {pat}", file=sys.stderr)
        print(f"   Command: {cmd_flat}", file=sys.stderr)
        print("", file=sys.stderr)
        print("   If this is intentional, run it manually in your terminal.", file=sys.stderr)
        emit_deny(f"{msg} Command: {cmd_flat}", ev)
        sys.exit(0 if is_antigravity else 2)

if is_antigravity:
    print(json.dumps({"decision": "allow"}, separators=(",", ":")))
sys.exit(0)
'
