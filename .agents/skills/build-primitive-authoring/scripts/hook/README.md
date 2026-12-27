# Hook Development Utility Scripts

These scripts help validate, test, and lint hook implementations before deployment.

Workflow examples below show the claude-code case; per-harness registration comes from `references/harness/<harness>.md`.

## validate-hook-schema.ps1

Validates `hooks.json` configuration files for correct structure and common issues.

**Usage:**
```powershell
./validate-hook-schema.ps1 path/to/hooks.json
```

**Checks:**
- Valid JSON syntax
- Required fields present
- Valid hook event names
- Proper hook types (command/prompt)
- Timeout values in valid ranges
- Hardcoded path detection
- Prompt hook event compatibility

**Example:**
```powershell
cd my-plugin
./validate-hook-schema.ps1 hooks/hooks.json
```

## test-hook.ps1

Tests individual hook scripts with sample input before deploying to Claude Code.

**Usage:**
```powershell
./test-hook.ps1 [options] <hook-script> <test-input.json>
```

**Options:**
- `-v, --verbose` - Show detailed execution information
- `-t, --timeout N` - Set timeout in seconds (default: 60)
- `--create-sample <event-type>` - Generate sample test input

**Example:**
```powershell
# Create sample test input
./test-hook.ps1 --create-sample PreToolUse > test-input.json

# Test a hook script
./test-hook.ps1 my-hook.ps1 test-input.json

# Test with verbose output and custom timeout
./test-hook.ps1 -v -t 30 my-hook.ps1 test-input.json
```

**Features:**
- Sets up proper environment variables (CLAUDE_PROJECT_DIR, CLAUDE_PLUGIN_ROOT)
- Measures execution time
- Validates output JSON
- Shows exit codes and their meanings
- Captures environment file output

## hook-linter.ps1

Checks hook scripts for common issues and best practices violations.

**Usage:**
```powershell
./hook-linter.ps1 <hook-script.ps1> [hook-script2.ps1 ...]
```

**Checks:**
- Shebang presence
- Strict error handling (`$ErrorActionPreference = "Stop"`) usage
- Stdin input reading
- Proper error handling
- Variable quoting (injection prevention)
- Exit code usage
- Hardcoded paths
- Long-running code detection
- Error output to stderr
- Input validation

**Example:**
```powershell
# Lint single script
./hook-linter.ps1 ../examples/validate-write.ps1

# Lint multiple scripts
./hook-linter.ps1 ../examples/*.ps1
```

## Typical Workflow

1. **Write your hook script**
   ```powershell
   notepad my-plugin/scripts/my-hook.ps1
   ```

2. **Lint the script**
   ```powershell
   ./hook-linter.ps1 my-plugin/scripts/my-hook.ps1
   ```

3. **Create test input**
   ```powershell
   ./test-hook.ps1 --create-sample PreToolUse > test-input.json
   # Edit test-input.json as needed
   ```

4. **Test the hook**
   ```powershell
   ./test-hook.ps1 -v my-plugin/scripts/my-hook.ps1 test-input.json
   ```

5. **Add to hooks.json**
   ```powershell
   # Edit my-plugin/hooks/hooks.json
   ```

6. **Validate configuration**
   ```powershell
   ./validate-hook-schema.ps1 my-plugin/hooks/hooks.json
   ```

7. **Test in Claude Code**
   ```powershell
   claude --debug
   ```

## Tips

- Always test hooks before deploying to avoid breaking user workflows
- Use verbose mode (`-v`) to debug hook behavior
- Check the linter output for security and best practice issues
- Validate hooks.json after any changes
- Create different test inputs for various scenarios (safe operations, dangerous operations, edge cases)

## Common Issues

### Hook doesn't execute

Check:
- Script has shebang (`#!/usr/bin/env pwsh`)
- Path in hooks.json is correct (use `${CLAUDE_PLUGIN_ROOT}`) and points at the `.ps1` file
- Command invokes the interpreter explicitly (e.g. `"command": "pwsh ${CLAUDE_PLUGIN_ROOT}/scripts/my-hook.ps1"`)

### Hook times out

- Reduce timeout in hooks.json
- Optimize hook script performance
- Remove long-running operations

### Hook fails silently

- Check exit codes (should be 0 or 2)
- Ensure errors go to stderr (`[Console]::Error.WriteLine` / `Write-Error`)
- Validate JSON output structure

### Injection vulnerabilities

- Always quote/validate interpolated variables
- Use `$ErrorActionPreference = "Stop"` for strict error handling
- Validate all input fields
- Run the linter to catch issues
