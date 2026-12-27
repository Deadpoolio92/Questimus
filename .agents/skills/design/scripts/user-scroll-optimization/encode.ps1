# PowerShell 7 (pwsh) — encode a clip for scrubbing, not for playback.
# user-scroll-optimization: sibling of encode.sh — same flags, same rules, same output.
# PowerShell 7 sibling of encode.sh — same flags, same rules, same output.
#
# A normal web encode puts a keyframe every 2-5 seconds. Scrubbing seeks to an
# arbitrary time, and the decoder must walk from the previous keyframe to get
# there, so a sparse-GOP file feels like mud under the wheel while playing back
# perfectly. Dense keyframes cost file size and buy responsiveness. That trade
# is the entire point of this script.
#
#   pwsh ./encode.ps1 in.mp4 out.mp4            desktop master  (1080p, -g 8, crf 20)
#   pwsh ./encode.ps1 in.mp4 out-m.mp4 mobile   phone variant   (720p,  -g 4, crf 24)
#
# CRF override, for the grain-heavy worlds assets.md warns about (marine snow,
# bioluminescence, smoke, film grain). A dense GOP doubles the cost of grain, so
# a world like that wants 22-23 rather than the default 20:
#
#   pwsh ./encode.ps1 in.mp4 out.mp4 desktop 23        fourth positional argument
#   SCROLL_CRF=23 pwsh ./encode.ps1 in.mp4 out.mp4    or the env var
#
# The positional argument wins over the env var; with neither, the defaults
# below are unchanged.
#
# Audio is stripped: these clips are scrubbed, never played, and a muted track
# is dead weight plus an autoplay-policy hazard.
$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $true

# Resolve a FULL ffmpeg build. Several toolchains (Remotion, some Electron apps)
# put a stripped ffmpeg on PATH that carries maybe 50 filters and silently lacks
# scale/fps/tile. It fails with "No option name near ..." on any filter chain,
# which reads like a syntax error in your command rather than a missing filter.
# Count the filters and go looking for a real build if the count is low.
function Pick-Ffmpeg {
  $winGet = "$HOME/AppData/Local/Microsoft/WinGet/Packages/Gyan.FFmpeg_*/ffmpeg-*-full_build/bin/ffmpeg.exe"
  $onPath = (Get-Command ffmpeg -ErrorAction SilentlyContinue).Source
  $cands = @($env:SCROLL_FFMPEG, $onPath, $winGet, "/usr/local/bin/ffmpeg", "/opt/homebrew/bin/ffmpeg", "/usr/bin/ffmpeg", "/snap/bin/ffmpeg") | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
  foreach ($cand in $cands) {
    # $winGet is a glob; expand it, keep the first (newest) hit.
    $paths = @(Get-Item $cand -ErrorAction SilentlyContinue) | Select-Object -First 1
    if (-not $paths) { continue }
    foreach ($p in $paths) {
      if (-not (Test-Path -LiteralPath $p.FullName)) { continue }
      try {
        $lines = @(& $p.FullName -hide_banner -filters 2>$null)
        if ($lines.Count -gt 200) { return $p.FullName }
      } catch { }
    }
  }
  Write-Error "ERROR: no full ffmpeg build found. Set SCROLL_FFMPEG to one."
  exit 1
}
$FFMPEG = Pick-Ffmpeg
$FFPROBE = Join-Path (Split-Path -Parent $FFMPEG) "ffprobe"
if (-not (Test-Path -LiteralPath $FFPROBE)) { $FFPROBE += ".exe" }
if (-not (Test-Path -LiteralPath $FFPROBE)) { $FFPROBE = (Get-Command ffprobe -ErrorAction SilentlyContinue).Source }

if ($args.Count -lt 2) { Write-Error "usage: encode.ps1 <in> <out> [mobile|desktop] [crf]"; exit 1 }
$IN = $args[0]
$OUT = $args[1]
$MODE = if ($args.Count -ge 3) { $args[2] } else { "desktop" }

if ($MODE -eq "mobile") {
  $SCALE = "scale=-2:720"; $GOP = 4; $CRF = 24
} else {
  $SCALE = "scale=-2:1080"; $GOP = 8; $CRF = 20
}

# Positional beats env var beats the mode default.
if ($args.Count -ge 4) { $CRF = $args[3] }
elseif (-not [string]::IsNullOrWhiteSpace($env:SCROLL_CRF)) { $CRF = $env:SCROLL_CRF }
if ($CRF -notmatch "^\d+$") { Write-Error "ERROR: crf must be an integer, got '$CRF'"; exit 1 }

New-Item -ItemType Directory -Force -Path (Split-Path -Parent $OUT) | Out-Null

& $FFMPEG -y -hide_banner -loglevel error -i $IN `
  -an `
  -vf "${SCALE}:flags=lanczos,format=yuv420p" `
  -c:v libx264 -profile:v high -preset slow -crf $CRF `
  -g $GOP -keyint_min $GOP -sc_threshold 0 `
  -movflags +faststart `
  $OUT
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$size = (Get-Item -LiteralPath $OUT).Length
$sizeStr = if ($size -ge 1MB) { "{0:N1}M" -f ($size / 1MB) } else { "{0:N0}K" -f ($size / 1KB) }
$DUR = (& $FFPROBE -v error -show_entries format=duration -of csv=p=0 $OUT).Trim()
Write-Output "$OUT  ${sizeStr}  ${DUR}s  gop=${GOP}  crf=${CRF}"
