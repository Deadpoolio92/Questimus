#!/usr/bin/env bash
# post-write-lint.sh — PostToolUse hook, runs project linter after every file write
# Deploy to: .claude/hooks/post-write-lint.sh
# Hook event: PostToolUse → Write
# Exit 1 = advisory warning (does not block); exit 0 = clean

set -euo pipefail

INPUT=$(cat)

# Extract the file path that was written
FILE=$(echo "$INPUT" | python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
    print(d.get('tool_input', {}).get('file_path', ''))
except Exception:
    print('')
" 2>/dev/null || true)

if [ -z "$FILE" ]; then
  exit 0
fi

# Detect linter based on project type
run_linter() {
  local file="$1"
  local ext="${file##*.}"

  # TypeScript / JavaScript
  if [[ "$ext" =~ ^(ts|tsx|js|jsx|mjs|cjs)$ ]]; then
    if [ -f "package.json" ]; then
      if command -v npx >/dev/null 2>&1; then
        if grep -q '"eslint"' package.json 2>/dev/null; then
          npx --no --offline -- eslint "$file" --max-warnings=0 2>&1 && return 0 || return 1
        fi
        if grep -q '"biome"' package.json 2>/dev/null; then
          npx --no --offline -- biome check "$file" 2>&1 && return 0 || return 1
        fi
      fi
    fi
    return 0
  fi

  # Python
  if [[ "$ext" =~ ^(py)$ ]]; then
    if command -v ruff >/dev/null 2>&1; then
      ruff check "$file" 2>&1 && return 0 || return 1
    elif command -v flake8 >/dev/null 2>&1; then
      flake8 "$file" 2>&1 && return 0 || return 1
    fi
    return 0
  fi

  # Ruby
  if [[ "$ext" =~ ^(rb)$ ]]; then
    if command -v rubocop >/dev/null 2>&1; then
      rubocop "$file" --no-color 2>&1 && return 0 || return 1
    fi
    return 0
  fi

  # Go
  if [[ "$ext" =~ ^(go)$ ]]; then
    if command -v golangci-lint >/dev/null 2>&1; then
      golangci-lint run "$file" 2>&1 && return 0 || return 1
    fi
    return 0
  fi

  # Rust
  if [[ "$ext" =~ ^(rs)$ ]]; then
    if command -v cargo >/dev/null 2>&1; then
      cargo clippy --quiet 2>&1 && return 0 || return 1
    fi
    return 0
  fi

  # Shell scripts
  if [[ "$ext" =~ ^(sh|bash)$ ]]; then
    if command -v shellcheck >/dev/null 2>&1; then
      shellcheck "$file" 2>&1 && return 0 || return 1
    fi
    return 0
  fi

  # No linter found for this type
  return 0
}

if ! run_linter "$FILE"; then
  echo "⚠️  Lint issues found in $FILE (advisory — does not block)" >&2
  exit 1
fi

exit 0
