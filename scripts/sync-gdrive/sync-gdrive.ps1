# PowerShell
<#
.SYNOPSIS
    Syncs sensitive and gitignored project configuration (.env files, databases, assets)
    between the local workspace and Google Drive.

.DESCRIPTION
    Reads sync-manifest.json to mirror files and directories between:
    - Local project: Relative paths inside the repository root.
    - Google Drive:  <DriveLetter>:\My Drive\Projects\<ProjectName>\<RelativePath>
    
    Includes auto-detection for Google Drive mount letters if the configured
    drive letter is not accessible.

.PARAMETER Restore
    Restores files from Google Drive into the local workspace.
    Default is Backup (Local -> Google Drive).

.PARAMETER DryRun
    Previews actions without making changes.

.PARAMETER Force
    Overwrites destination files even if the target is newer.

.PARAMETER DriveBasePath
    Overrides the destination base path declared in sync-manifest.json.

.PARAMETER ManifestPath
    Path to sync-manifest.json (defaults to scripts/sync-gdrive/sync-manifest.json).

.EXAMPLE
    .\sync-gdrive.ps1
    Performs backup from local repository to Google Drive.

.EXAMPLE
    .\sync-gdrive.ps1 -DryRun
    Previews which files would be copied.

.EXAMPLE
    .\sync-gdrive.ps1 -Restore
    Restores files from Google Drive into the local repository.
#>

[CmdletBinding()]
param(
    [switch]$Restore,
    [switch]$DryRun,
    [switch]$Force,
    [string]$DriveBasePath,
    [string]$ManifestPath = (Join-Path $PSScriptRoot "sync-manifest.json")
)

$ErrorActionPreference = "Stop"

# 1. Load manifest
if (-not (Test-Path $ManifestPath)) {
    Write-Error "Manifest file not found: $ManifestPath"
    exit 1
}

$manifest = Get-Content -Path $ManifestPath -Raw | ConvertFrom-Json
$projectName = if ($manifest.projectName) { $manifest.projectName } else { "Project" }
$targetDriveBase = if ($DriveBasePath) { $DriveBasePath } else { $manifest.driveBasePath }

if (-not $targetDriveBase) {
    Write-Error "No driveBasePath found in manifest or parameters."
    exit 1
}

# 2. Locate project root (look for .git)
$projectRoot = $PSScriptRoot
while ($projectRoot -and -not (Test-Path (Join-Path $projectRoot ".git"))) {
    $parent = Split-Path -Path $projectRoot -Parent
    if ($parent -eq $projectRoot) { break }
    $projectRoot = $parent
}
if (-not (Test-Path (Join-Path $projectRoot ".git"))) {
    $projectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
}

# 3. Locate and verify target Google Drive account volume (hardcoded default: finalligence@gmail.com)
$targetAccount = if ($manifest.driveAccount) { $manifest.driveAccount } else { "finalligence@gmail.com" }

# Check mounted drives for the target Google Drive account
$accountDrive = $null
try {
    $accountDrive = [System.IO.DriveInfo]::GetDrives() | Where-Object { 
        $_.IsReady -and ($_.VolumeLabel -match [regex]::Escape($targetAccount)) 
    } | Select-Object -First 1
} catch {
    # Non-fatal if DriveInfo enumeration is restricted
}

if ($accountDrive) {
    $driveLetter = $accountDrive.Name.TrimEnd('\')
    $currentQualifier = Split-Path -Qualifier $targetDriveBase
    if ($currentQualifier -and ($currentQualifier -ne $driveLetter)) {
        $sub = $targetDriveBase.Substring($currentQualifier.Length)
        $rebased = Join-Path $driveLetter $sub
        Write-Host "Auto-rebased drive path to verified '$targetAccount' volume: $rebased" -ForegroundColor Green
        $targetDriveBase = $rebased
    }
} else {
    $driveRoot = Split-Path -Qualifier $targetDriveBase
    # Safety check: if target drive exists, verify it doesn't belong to another account (e.g. secondary account)
    try {
        $otherDrive = [System.IO.DriveInfo]::GetDrives() | Where-Object { 
            $_.IsReady -and ($_.Name.TrimEnd('\') -eq $driveRoot) -and ($_.VolumeLabel -and $_.VolumeLabel -notmatch [regex]::Escape($targetAccount)) 
        } | Select-Object -First 1
        if ($otherDrive) {
            Write-Error "Drive '$driveRoot' is mounted as '$($otherDrive.VolumeLabel)', NOT '$targetAccount'. Aborting to prevent cross-account sync."
            exit 1
        }
    } catch {}

    if ($driveRoot -and -not (Test-Path $driveRoot)) {
        Write-Error "Google Drive root '$driveRoot' (account: $targetAccount) is not accessible. Is Google Drive running and signed in?"
        exit 1
    }
}

$mode = if ($Restore) { "RESTORE (Drive -> Local)" } else { "BACKUP (Local -> Drive)" }
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " Project: $projectName" -ForegroundColor Cyan
Write-Host " Mode:    $mode" -ForegroundColor Cyan
if ($DryRun) { Write-Host " [DRY-RUN ENABLED - No files will be modified]" -ForegroundColor Yellow }
Write-Host " Local:   $projectRoot"
Write-Host " Drive:   $targetDriveBase"
Write-Host "==========================================================" -ForegroundColor Cyan

# 4. Gather candidate relative file paths
$relativeFilesToSync = [System.Collections.Generic.List[string]]::new()
$excludePattern = "\\(\.tmp|\.restore_sandbox|\.verify_sandbox|__pycache__|\.pytest_cache|\.ruff_cache|\.coverage|node_modules|\.venv|\.venv-pdf)\\"

foreach ($entry in $manifest.files) {
    $normEntry = $entry.TrimStart("/\").Replace("/", "\")
    $localTarget = Join-Path $projectRoot $normEntry
    $driveTarget = Join-Path $targetDriveBase $normEntry

    $sourcePath = if ($Restore) { $driveTarget } else { $localTarget }

    if (Test-Path $sourcePath -PathType Container) {
        $foundFiles = Get-ChildItem -Path $sourcePath -Recurse -File | 
            Where-Object { $_.FullName -notmatch $excludePattern }
        foreach ($f in $foundFiles) {
            $baseDir = if ($Restore) { $targetDriveBase } else { $projectRoot }
            $rel = $f.FullName.Substring($baseDir.TrimEnd('\').Length + 1)
            if (-not $relativeFilesToSync.Contains($rel)) {
                $relativeFilesToSync.Add($rel)
            }
        }
    } else {
        if (-not $relativeFilesToSync.Contains($normEntry)) {
            $relativeFilesToSync.Add($normEntry)
        }
    }
}

# 5. Process sync
$results = @()

foreach ($normalizedRel in $relativeFilesToSync) {
    $localFile = Join-Path $projectRoot $normalizedRel
    $driveFile = Join-Path $targetDriveBase $normalizedRel

    $source = if ($Restore) { $driveFile } else { $localFile }
    $dest   = if ($Restore) { $localFile } else { $driveFile }

    $status = ""
    $action = ""

    if (-not (Test-Path $source)) {
        $status = "Missing Source"
        $action = "Skipped"
    } else {
        $destExists = Test-Path $dest
        $needsCopy = $true

        if ($destExists) {
            $srcItem = Get-Item $source
            $destItem = Get-Item $dest

            # Fast check: if file is > 10MB, compare Length and Timestamp to avoid slow SHA256 of huge files/dumps
            if ($srcItem.Length -gt 10MB) {
                if ($srcItem.Length -eq $destItem.Length -and [Math]::Abs(($srcItem.LastWriteTime - $destItem.LastWriteTime).TotalSeconds) -lt 2) {
                    $needsCopy = $false
                    $status = "Identical"
                    $action = "Skipped (Up to date)"
                }
            } else {
                $srcHash  = (Get-FileHash -Path $source -Algorithm SHA256).Hash
                $destHash = (Get-FileHash -Path $dest -Algorithm SHA256).Hash

                if ($srcHash -eq $destHash) {
                    $needsCopy = $false
                    $status = "Identical"
                    $action = "Skipped (Up to date)"
                }
            }

            if ($needsCopy) {
                if ($destItem.LastWriteTime -gt $srcItem.LastWriteTime -and -not $Force) {
                    $status = "Target is Newer"
                    $action = if ($DryRun) { "Would warn (use -Force)" } else { "Skipped (use -Force to overwrite)" }
                    Write-Warning "Target is newer than source for $normalizedRel. Use -Force to overwrite."
                    $needsCopy = $false
                } else {
                    $status = "Modified"
                    $action = if ($Restore) { "Restore update" } else { "Backup update" }
                }
            }
        } else {
            $status = "New"
            $action = if ($Restore) { "Restore new" } else { "Backup new" }
        }

        if ($needsCopy) {
            $destDir = Split-Path -Path $dest -Parent
            if (-not $DryRun) {
                if (-not (Test-Path $destDir)) {
                    New-Item -ItemType Directory -Path $destDir -Force | Out-Null
                }
                Copy-Item -Path $source -Destination $dest -Force
                (Get-Item $dest).LastWriteTime = (Get-Item $source).LastWriteTime
            }
            $action = if ($DryRun) { "Would copy" } else { "Copied" }
        }
    }

    $results += [PSCustomObject]@{
        "File"   = $normalizedRel
        "Status" = $status
        "Action" = $action
    }
}

Write-Host ""
if ($results.Count -gt 50) {
    Write-Host "Processed $($results.Count) files. Showing first 25 and summary:" -ForegroundColor Gray
    $results | Select-Object -First 25 | Format-Table -AutoSize
    $copied = ($results | Where-Object { $_.Action -match "Copied|Would copy" }).Count
    $skipped = ($results | Where-Object { $_.Action -match "Skipped" }).Count
    Write-Host "Summary: $copied to copy/update, $skipped skipped (up to date or missing)" -ForegroundColor Cyan
} else {
    $results | Format-Table -AutoSize
}

Write-Host "Sync operation finished." -ForegroundColor Green
