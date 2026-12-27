# post-write-lint.ps1 — PostToolUse hook, runs project linter after every file write
# Deploy to: .claude/hooks/post-write-lint.ps1
# Hook event: PostToolUse -> Write
# Exit 1 = advisory warning (does not block); exit 0 = clean

$ErrorActionPreference = 'Stop'

$InputJson = [Console]::In.ReadToEnd()

$file = ''
$isAntigravity = $false
try {
    $data = $InputJson | ConvertFrom-Json
    if ($null -ne $data.tool_input -and $null -ne $data.tool_input.file_path) {
        $file = [string]$data.tool_input.file_path
    } elseif ($null -ne $data.toolCall -and $null -ne $data.toolCall.args) {
        $isAntigravity = $true
        $file = if ($data.toolCall.args.TargetFile) { [string]$data.toolCall.args.TargetFile }
                elseif ($data.toolCall.args.AbsolutePath) { [string]$data.toolCall.args.AbsolutePath }
                elseif ($data.toolCall.args.file_path) { [string]$data.toolCall.args.file_path }
    }
} catch {
    $file = ''
}

if ([string]::IsNullOrEmpty($file)) {
    if ($isAntigravity) { [Console]::Out.Write("{}") }
    exit 0
}

function Resolve-CanonicalPath {
    param([string]$RawPath)
    $full = [System.IO.Path]::GetFullPath($RawPath)
    if (Test-Path -LiteralPath $full) {
        try {
            $item = Get-Item -LiteralPath $full -Force -ErrorAction Stop
            if ($null -ne $item.PSObject.Methods['ResolveLinkTarget']) {
                $target = $item.ResolveLinkTarget($true)
                if ($null -ne $target -and -not [string]::IsNullOrWhiteSpace($target.FullName)) {
                    $full = $target.FullName
                }
            }
        } catch {
            # Fall back to GetFullPath result if link resolution fails
        }
    }
    return $full.TrimEnd('\', '/')
}

function Get-SanitizedPathEntries {
    $rawPath = $env:PATH
    if ([string]::IsNullOrWhiteSpace($rawPath)) {
        return @()
    }
    $isWin = ($IsWindows -or $env:OS -eq 'Windows_NT')
    $comparison = if ($isWin) { [System.StringComparison]::OrdinalIgnoreCase } else { [System.StringComparison]::Ordinal }
    $cwdResolved = Resolve-CanonicalPath ((Get-Location).Path)
    $safe = [System.Collections.Generic.List[string]]::new()
    foreach ($entry in ($rawPath -split [System.IO.Path]::PathSeparator)) {
        $stripped = $entry.Trim().Trim('"')
        if ([string]::IsNullOrWhiteSpace($stripped)) { continue }
        if (-not [System.IO.Path]::IsPathFullyQualified($stripped)) { continue }
        try {
            $full = Resolve-CanonicalPath $stripped
            if ([string]::Equals($full, $cwdResolved, $comparison)) {
                continue
            }
            $safe.Add($stripped)
        } catch {
            continue
        }
    }
    return $safe.ToArray()
}

function Resolve-SafeExecutable {
    param([string]$Name)
    $safeDirs = [string[]]@(Get-SanitizedPathEntries)
    if ($safeDirs.Count -eq 0) { return $null }
    $isWin = ($IsWindows -or $env:OS -eq 'Windows_NT')
    if ($isWin) {
        $allowedWinExts = @('.com', '.exe', '.bat', '.cmd')
        $rawPathext = if ([string]::IsNullOrWhiteSpace($env:PATHEXT)) { '.COM;.EXE;.BAT;.CMD' } else { $env:PATHEXT }
        $exts = [System.Collections.Generic.List[string]]::new()
        foreach ($rawExt in ($rawPathext -split [System.IO.Path]::PathSeparator)) {
            $ext = $rawExt.Trim()
            if ([string]::IsNullOrWhiteSpace($ext)) { continue }
            if (-not $ext.StartsWith('.')) { $ext = ".$ext" }
            if ($allowedWinExts -contains $ext.ToLowerInvariant()) {
                $exts.Add($ext)
            }
        }
        if ($exts.Count -eq 0) {
            $exts.AddRange([string[]]@('.exe', '.com', '.cmd', '.bat'))
        }
        $nameExt = [System.IO.Path]::GetExtension($Name).ToLowerInvariant()
        $hasWinExt = (-not [string]::IsNullOrEmpty($nameExt)) -and ($allowedWinExts -contains $nameExt)
        $candidates = if ($hasWinExt) { @($Name) } else { @($exts | ForEach-Object { "$Name$_" }) }
    } else {
        $candidates = @($Name)
    }
    foreach ($dir in $safeDirs) {
        if ([string]::IsNullOrWhiteSpace($dir)) { continue }
        if (-not (Test-Path -LiteralPath $dir -PathType Container)) { continue }
        foreach ($cand in $candidates) {
            $candidatePath = Join-Path $dir $cand
            if (Test-Path -LiteralPath $candidatePath -PathType Leaf) {
                return [System.IO.Path]::GetFullPath($candidatePath)
            }
        }
    }
    return $null
}

function Invoke-Linter {
    param([string]$File)

    $env:NoDefaultCurrentDirectoryInExePath = '1'
    $safeDirs = [string[]]@(Get-SanitizedPathEntries)
    $env:PATH = ($safeDirs -join [System.IO.Path]::PathSeparator)

    $ext = [System.IO.Path]::GetExtension($File).TrimStart('.').ToLowerInvariant()

    # TypeScript / JavaScript
    if ($ext -match '^(ts|tsx|js|jsx|mjs|cjs)$') {
        if (Test-Path 'package.json') {
            $npxBin = Resolve-SafeExecutable 'npx'
            if ($null -ne $npxBin) {
                $pkgContent = Get-Content 'package.json' -Raw -ErrorAction SilentlyContinue
                if ($pkgContent -match '"eslint"') {
                    & $npxBin --no --offline -- eslint $File --max-warnings=0 2>&1 | Out-Host
                    return ($LASTEXITCODE -eq 0)
                }
                if ($pkgContent -match '"biome"') {
                    & $npxBin --no --offline -- biome check $File 2>&1 | Out-Host
                    return ($LASTEXITCODE -eq 0)
                }
            }
        }
        return $true
    }

    # Python
    if ($ext -eq 'py') {
        $ruffBin = Resolve-SafeExecutable 'ruff'
        if ($null -ne $ruffBin) {
            & $ruffBin check $File 2>&1 | Out-Host
            return ($LASTEXITCODE -eq 0)
        }
        $flake8Bin = Resolve-SafeExecutable 'flake8'
        if ($null -ne $flake8Bin) {
            & $flake8Bin $File 2>&1 | Out-Host
            return ($LASTEXITCODE -eq 0)
        }
        return $true
    }

    # Ruby
    if ($ext -eq 'rb') {
        $rubocopBin = Resolve-SafeExecutable 'rubocop'
        if ($null -ne $rubocopBin) {
            & $rubocopBin $File --no-color 2>&1 | Out-Host
            return ($LASTEXITCODE -eq 0)
        }
        return $true
    }

    # Go
    if ($ext -eq 'go') {
        $golangciBin = Resolve-SafeExecutable 'golangci-lint'
        if ($null -ne $golangciBin) {
            & $golangciBin run $File 2>&1 | Out-Host
            return ($LASTEXITCODE -eq 0)
        }
        return $true
    }

    # Rust
    if ($ext -eq 'rs') {
        $cargoBin = Resolve-SafeExecutable 'cargo'
        if ($null -ne $cargoBin) {
            & $cargoBin clippy --quiet 2>&1 | Out-Host
            return ($LASTEXITCODE -eq 0)
        }
        return $true
    }

    # Shell scripts
    if ($ext -match '^(sh|bash)$') {
        $shellcheckBin = Resolve-SafeExecutable 'shellcheck'
        if ($null -ne $shellcheckBin) {
            & $shellcheckBin $File 2>&1 | Out-Host
            return ($LASTEXITCODE -eq 0)
        }
        return $true
    }

    # No linter found for this type
    return $true
}

if (-not (Invoke-Linter -File $file)) {
    [Console]::Error.WriteLine("Lint issues found in $file (advisory -- does not block)")
    if ($isAntigravity) { [Console]::Out.Write("{}") }
    exit 1
}

if ($isAntigravity) { [Console]::Out.Write("{}") }
exit 0
