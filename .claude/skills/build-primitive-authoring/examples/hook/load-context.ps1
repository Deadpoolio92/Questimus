# PowerShell
#!/usr/bin/env pwsh
# Example SessionStart hook for loading project context
# This script detects project type and sets environment variables

$ErrorActionPreference = "Stop"

# Navigate to project directory
try {
    Set-Location $env:CLAUDE_PROJECT_DIR
} catch {
    exit 1
}

Write-Host "Loading project context..."

# Detect project type and set environment
if (Test-Path "package.json") {
    Write-Host "📦 Node.js project detected"
    Add-Content -Path $env:CLAUDE_ENV_FILE -Value "export PROJECT_TYPE=nodejs"

    # Check if TypeScript
    if (Test-Path "tsconfig.json") {
        Add-Content -Path $env:CLAUDE_ENV_FILE -Value "export USES_TYPESCRIPT=true"
    }
} elseif (Test-Path "Cargo.toml") {
    Write-Host "🦀 Rust project detected"
    Add-Content -Path $env:CLAUDE_ENV_FILE -Value "export PROJECT_TYPE=rust"
} elseif (Test-Path "go.mod") {
    Write-Host "🐹 Go project detected"
    Add-Content -Path $env:CLAUDE_ENV_FILE -Value "export PROJECT_TYPE=go"
} elseif ((Test-Path "pyproject.toml") -or (Test-Path "setup.py")) {
    Write-Host "🐍 Python project detected"
    Add-Content -Path $env:CLAUDE_ENV_FILE -Value "export PROJECT_TYPE=python"
} elseif (Test-Path "pom.xml") {
    Write-Host "☕ Java (Maven) project detected"
    Add-Content -Path $env:CLAUDE_ENV_FILE -Value "export PROJECT_TYPE=java"
    Add-Content -Path $env:CLAUDE_ENV_FILE -Value "export BUILD_SYSTEM=maven"
} elseif ((Test-Path "build.gradle") -or (Test-Path "build.gradle.kts")) {
    Write-Host "☕ Java/Kotlin (Gradle) project detected"
    Add-Content -Path $env:CLAUDE_ENV_FILE -Value "export PROJECT_TYPE=java"
    Add-Content -Path $env:CLAUDE_ENV_FILE -Value "export BUILD_SYSTEM=gradle"
} else {
    Write-Host "❓ Unknown project type"
    Add-Content -Path $env:CLAUDE_ENV_FILE -Value "export PROJECT_TYPE=unknown"
}

# Check for CI configuration
if ((Test-Path ".github/workflows") -or (Test-Path ".gitlab-ci.yml") -or (Test-Path ".circleci/config.yml")) {
    Add-Content -Path $env:CLAUDE_ENV_FILE -Value "export HAS_CI=true"
}

Write-Host "Project context loaded successfully"
exit 0
