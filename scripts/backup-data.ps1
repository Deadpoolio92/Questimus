# Questimus (Plane) data backup
# Dumps the Postgres DB, the MinIO uploads volume, and the app's .env config
# into the private questimus-data-backup repo, then commits and pushes. Safe
# to run while the app is up (pg_dump takes a consistent snapshot). Scheduled
# by the Windows task "Questimus Data Backup" (daily 16:00).
#
# Exit codes: 0 = ok (pushed or nothing changed), 1 = failure (logged).

$ErrorActionPreference = "Stop"

$ts        = Get-Date -Format "yyyyMMdd-HHmmss"
$backupRepo = "C:\Users\Karol\Projects\questimus-data-backup"
$backupDir  = Join-Path $backupRepo "snapshots"
$logFile    = "C:\Users\Karol\Projects\Questimus\backup.log"
$keep       = 14   # snapshots retained (dumps + upload archives)

function Write-Log([string]$msg) {
  $line = "{0} {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg
  Add-Content -Path $logFile -Value $line
  Write-Output $line
}

try {
  New-Item -ItemType Directory -Path $backupDir -Force | Out-Null

  # --- 1. Postgres dump (custom format, compressed) -------------------------
  # Credentials are read inside the container; nothing secret touches this script.
  $dump = Join-Path $backupDir ("plane-db-{0}.dump" -f $ts)
  docker exec plane-db sh -c 'pg_dump -Fc -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /tmp/questimus-backup.dump'
  if ($LASTEXITCODE -ne 0) { throw "pg_dump failed (exit $LASTEXITCODE)" }
  docker cp plane-db:/tmp/questimus-backup.dump $dump
  if ($LASTEXITCODE -ne 0) { throw "docker cp of dump failed" }
  docker exec plane-db rm -f /tmp/questimus-backup.dump
  Write-Log ("DB dump: " + $dump)

  # --- 2. Uploads (MinIO volume) ---------------------------------------------
  $uploads = Join-Path $backupDir ("uploads-{0}.tar.gz" -f $ts)
  docker run --rm -v plane_uploads:/data -v "${backupDir}:/backup" alpine tar czf "/backup/uploads-$ts.tar.gz" -C /data .
  if ($LASTEXITCODE -ne 0) { throw "uploads tar failed (exit $LASTEXITCODE)" }
  Write-Log ("Uploads: " + $uploads)

  # --- 3. Config snapshot (.env files) --------------------------------------
  # The app's .env files (DB password, SECRET_KEY, URLs) are gitignored in the
  # code repo, so they are mirrored here for full disaster recovery. This repo
  # is PRIVATE - these files contain secrets.
  $configDir = Join-Path $backupRepo "config"
  New-Item -ItemType Directory -Path $configDir -Force | Out-Null
  Copy-Item "C:\Users\Karol\Projects\Questimus\.env" (Join-Path $configDir ".env") -Force
  Get-ChildItem "C:\Users\Karol\Projects\Questimus\apps" -Directory | ForEach-Object {
    $src = Join-Path $_.FullName ".env"
    if (Test-Path $src) {
      $dstDir = Join-Path $configDir ("apps\" + $_.Name)
      New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
      Copy-Item $src (Join-Path $dstDir ".env") -Force
    }
  }
  Write-Log "Config snapshot updated"

  # --- 4. Retention (keep newest $keep of each) ------------------------------
  Get-ChildItem $backupDir -Filter "plane-db-*.dump" | Sort-Object Name -Descending | Select-Object -Skip $keep | Remove-Item -Force
  Get-ChildItem $backupDir -Filter "uploads-*.tar.gz" | Sort-Object Name -Descending | Select-Object -Skip $keep | Remove-Item -Force

  # --- 5. Commit + push -------------------------------------------------------
  Push-Location $backupRepo
  try {
    git add -A
    $changed = git status --porcelain
    if ($changed) {
      git -c user.name="questimus-backup" -c user.email="questimus-backup@localhost" commit -m ("backup {0}" -f $ts)
      git push
      if ($LASTEXITCODE -ne 0) { throw "git push failed (exit $LASTEXITCODE)" }
      Write-Log ("Pushed backup " + $ts)
    } else {
      Write-Log "No changes to push"
    }
  } finally {
    Pop-Location
  }
  Write-Log "Backup OK"
  exit 0
} catch {
  Write-Log ("BACKUP FAILED: " + $_.Exception.Message)
  exit 1
}
