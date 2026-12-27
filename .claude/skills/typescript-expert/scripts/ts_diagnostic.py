#!/usr/bin/env python3
"""
TypeScript Project Diagnostic Script
Analyzes TypeScript projects for configuration, performance, and common issues.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

# Fix Windows console encoding
try:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
except Exception:
    pass

# On Windows, CreateProcessW natively executes only these extensions with
# shell=False (never .ps1, .js, .vbs, or extensionless POSIX shell shims).
_WIN_DIRECT_EXTS = {".com", ".exe", ".bat", ".cmd"}


def _sanitized_path_entries(project_path: Path) -> list[str]:
    """Return absolute PATH directories excluding empty segments, relative paths,
    `project_path`, and `os.getcwd()`.

    Reused both when resolving executables and when constructing child `env["PATH"]`
    so neither this runner nor any child process (e.g. `npm.cmd` invoking `node`,
    or POSIX empty-PATH CWD lookup) can execute binaries planted in an untrusted repo.
    """
    raw_path = os.environ.get("PATH", "")
    if not raw_path:
        return []

    forbidden_dirs = {
        os.path.normcase(os.path.realpath(str(project_path))),
        os.path.normcase(os.path.realpath(os.getcwd())),
    }

    safe_entries: list[str] = []
    for entry in raw_path.split(os.pathsep):
        stripped = entry.strip().strip('"')
        if not stripped:
            continue
        dir_path = Path(stripped)
        if not dir_path.is_absolute():
            continue
        try:
            resolved_dir = os.path.normcase(os.path.realpath(stripped))
        except OSError:
            continue
        if resolved_dir in forbidden_dirs:
            continue
        safe_entries.append(stripped)

    return safe_entries


def _resolve_executable(executable: str, project_path: Path) -> str | None:
    """Resolve `executable` strictly from sanitized absolute PATH directories —
    never from `project_path`, `os.getcwd()`, relative entries, or empty PATH segments.

    On Windows, `shutil.which()` prepends `os.curdir` unless
    `NoDefaultCurrentDirectoryInExePath` is set, and `CreateProcess`/`cmd.exe`
    search `cwd` before `PATH`. Resolving manually against sanitized `PATH` and
    executing the returned absolute path with `shell=False` blocks attacker-planted
    binaries inside untrusted repositories.
    """
    safe_dirs = _sanitized_path_entries(project_path)
    if not safe_dirs:
        return None

    if os.name == "nt":
        raw_pathext = os.environ.get("PATHEXT", ".COM;.EXE;.BAT;.CMD")
        exts: list[str] = []
        for raw_ext in raw_pathext.split(os.pathsep):
            ext = raw_ext.strip()
            if not ext:
                continue
            if not ext.startswith("."):
                ext = f".{ext}"
            if ext.lower() in _WIN_DIRECT_EXTS:
                exts.append(ext)
        if not exts:
            exts = [".exe", ".com", ".cmd", ".bat"]
        has_win_ext = Path(executable).suffix.lower() in _WIN_DIRECT_EXTS
        candidates = [executable] if has_win_ext else [f"{executable}{ext}" for ext in exts]
    else:
        candidates = [executable]

    for entry in safe_dirs:
        dir_path = Path(entry)
        if not dir_path.is_dir():
            continue
        for name in candidates:
            candidate = dir_path / name
            if not candidate.is_file():
                continue
            if os.name == "nt" or os.access(candidate, os.X_OK):
                return os.path.abspath(str(candidate))

    return None


def run_cmd(args: list[str], cwd: Path | None = None) -> str:
    """Run command safely (shell=False, sanitized PATH, NoDefaultCurrentDirectoryInExePath=1) and return output."""
    project_path = (cwd or Path.cwd()).resolve()
    if not args:
        return ""

    resolved = _resolve_executable(args[0], project_path)
    if not resolved:
        return ""

    cmd = [resolved, *args[1:]]
    env = os.environ.copy()
    env["PATH"] = os.pathsep.join(_sanitized_path_entries(project_path))
    if os.name == "nt":
        env["NoDefaultCurrentDirectoryInExePath"] = "1"

    try:
        result = subprocess.run(
            cmd,
            cwd=str(project_path),
            env=env,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=120,
            shell=False,
        )
        return (result.stdout or "") + (result.stderr or "")
    except Exception:
        return ""


def _iter_ts_files(project_path: Path) -> list[Path]:
    """Yield .ts and .tsx files under project_path/src if present."""
    src_dir = project_path / "src"
    if not src_dir.is_dir():
        return []
    files: list[Path] = []
    for ext in ("*.ts", "*.tsx"):
        files.extend(src_dir.rglob(ext))
    return sorted(set(files))


def check_versions(project_path: Path) -> None:
    """Check TypeScript and Node versions."""
    print("\n📦 Versions:")
    print("-" * 40)

    ts_out = run_cmd(["npx", "--no", "--offline", "--", "tsc", "--version"], cwd=project_path).strip()
    ts_lines = [line.strip() for line in ts_out.splitlines() if line.strip() and ("Version" in line or line.strip().startswith(("5.", "4.")))]
    ts_version = ts_lines[0] if ts_lines else ""
    node_version = run_cmd(["node", "-v"], cwd=project_path).strip()

    print(f"  TypeScript: {ts_version or 'Not found'}")
    print(f"  Node.js: {node_version or 'Not found'}")


def check_tsconfig(project_path: Path) -> None:
    """Analyze tsconfig.json settings."""
    print("\n⚙️ TSConfig Analysis:")
    print("-" * 40)

    tsconfig_path = project_path / "tsconfig.json"
    if not tsconfig_path.exists():
        print("⚠️ tsconfig.json not found")
        return

    try:
        with open(tsconfig_path, encoding="utf-8-sig") as f:
            config = json.load(f)

        if not isinstance(config, dict):
            print("❌ tsconfig.json root is not a JSON object")
            return

        raw_opts = config.get("compilerOptions")
        compiler_opts = raw_opts if isinstance(raw_opts, dict) else {}

        # Check strict mode
        if compiler_opts.get("strict"):
            print("✅ Strict mode enabled")
        else:
            print("⚠️ Strict mode NOT enabled")

        # Check important flags
        flags = {
            "noUncheckedIndexedAccess": "Unchecked index access protection",
            "noImplicitOverride": "Implicit override protection",
            "skipLibCheck": "Skip lib check (performance)",
            "incremental": "Incremental compilation",
        }

        for flag, desc in flags.items():
            status = "✅" if compiler_opts.get(flag) else "⚪"
            print(f"  {status} {desc}: {compiler_opts.get(flag, 'not set')}")

        # Check module settings
        print(f"\n  Module: {compiler_opts.get('module', 'not set')}")
        print(f"  Module Resolution: {compiler_opts.get('moduleResolution', 'not set')}")
        print(f"  Target: {compiler_opts.get('target', 'not set')}")

    except (OSError, UnicodeDecodeError, json.JSONDecodeError):
        print("❌ Invalid JSON in tsconfig.json")


def check_tooling(project_path: Path) -> None:
    """Detect TypeScript tooling ecosystem."""
    print("\n🛠️ Tooling Detection:")
    print("-" * 40)

    pkg_path = project_path / "package.json"
    if not pkg_path.exists():
        print("⚠️ package.json not found")
        return

    try:
        with open(pkg_path, encoding="utf-8-sig") as f:
            pkg = json.load(f)

        if not isinstance(pkg, dict):
            print("❌ package.json root is not a JSON object")
            return

        raw_deps = pkg.get("dependencies") if isinstance(pkg.get("dependencies"), dict) else {}
        raw_dev_deps = pkg.get("devDependencies") if isinstance(pkg.get("devDependencies"), dict) else {}
        all_deps = {**raw_deps, **raw_dev_deps}

        tools = {
            "biome": "Biome (linter/formatter)",
            "eslint": "ESLint",
            "prettier": "Prettier",
            "vitest": "Vitest (testing)",
            "jest": "Jest (testing)",
            "turborepo": "Turborepo (monorepo)",
            "turbo": "Turbo (monorepo)",
            "nx": "Nx (monorepo)",
            "lerna": "Lerna (monorepo)",
        }

        for tool, desc in tools.items():
            for dep in all_deps:
                if tool in dep.lower():
                    print(f"  ✅ {desc}")
                    break

    except (OSError, UnicodeDecodeError, json.JSONDecodeError):
        print("❌ Invalid JSON in package.json")


def check_monorepo(project_path: Path) -> None:
    """Check for monorepo configuration."""
    print("\n📦 Monorepo Check:")
    print("-" * 40)

    indicators = [
        ("pnpm-workspace.yaml", "PNPM Workspace"),
        ("lerna.json", "Lerna"),
        ("nx.json", "Nx"),
        ("turbo.json", "Turborepo"),
    ]

    found = False
    for file, name in indicators:
        if (project_path / file).exists():
            print(f"  ✅ {name} detected")
            found = True

    if not found:
        print("  ⚪ No monorepo configuration detected")


def check_type_errors(project_path: Path) -> None:
    """Run quick type check."""
    print("\n🔍 Type Check:")
    print("-" * 40)

    raw_result = run_cmd(["npx", "--no", "--offline", "--", "tsc", "--noEmit"], cwd=project_path)
    lines = raw_result.splitlines()[:20]
    result = "\n".join(lines)
    if "error TS" in raw_result:
        errors = raw_result.count("error TS")
        print(f"  ❌ {errors}+ type errors found")
        print(result[:500])
    else:
        print("  ✅ No type errors")


def check_any_usage(project_path: Path) -> None:
    """Check for any type usage."""
    print("\n⚠️ 'any' Type Usage:")
    print("-" * 40)

    matches: list[str] = []
    for ts_file in _iter_ts_files(project_path):
        try:
            rel_path = ts_file.relative_to(project_path)
            for lineno, line in enumerate(ts_file.read_text(encoding="utf-8", errors="replace").splitlines(), start=1):
                if ": any" in line:
                    matches.append(f"{rel_path}:{lineno}:{line}")
        except OSError:
            continue

    if matches:
        print(f"  ⚠️ Found {len(matches)} occurrences of ': any'")
        for sample in matches[:5]:
            print(f"  {sample}")
    else:
        print("  ✅ No explicit 'any' types found")


def check_type_assertions(project_path: Path) -> None:
    """Check for type assertions."""
    print("\n⚠️ Type Assertions (as):")
    print("-" * 40)

    count = 0
    for ts_file in _iter_ts_files(project_path):
        try:
            for line in ts_file.read_text(encoding="utf-8", errors="replace").splitlines():
                if " as " in line and "import" not in line:
                    count += 1
        except OSError:
            continue

    if count > 0:
        print(f"  ⚠️ Found {count} type assertions")
    else:
        print("  ✅ No type assertions found")


def check_performance(project_path: Path) -> None:
    """Check type checking performance."""
    print("\n⏱️ Type Check Performance:")
    print("-" * 40)

    raw_result = run_cmd(
        ["npx", "--no", "--offline", "--", "tsc", "--extendedDiagnostics", "--noEmit"],
        cwd=project_path,
    )
    pattern = re.compile(r"Check time|Files:|Lines:|Nodes:")
    matched_lines = [line for line in raw_result.splitlines() if pattern.search(line)]
    if matched_lines:
        for line in matched_lines:
            print(f"  {line}")
    else:
        print("  ⚠️ Could not measure performance")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Analyze a TypeScript project for configuration, performance, and common issues."
    )
    parser.add_argument(
        "project_path",
        nargs="?",
        default=".",
        help="Path to the TypeScript project directory (default: current directory)",
    )
    args = parser.parse_args()
    project_path = Path(args.project_path).resolve()

    print("=" * 50)
    print("🔍 TypeScript Project Diagnostic Report")
    print("=" * 50)

    check_versions(project_path)
    check_tsconfig(project_path)
    check_tooling(project_path)
    check_monorepo(project_path)
    check_any_usage(project_path)
    check_type_assertions(project_path)
    check_type_errors(project_path)
    check_performance(project_path)

    print("\n" + "=" * 50)
    print("✅ Diagnostic Complete")
    print("=" * 50)


if __name__ == "__main__":
    main()
