# Shared settings and helpers for the Windows Phase 1 scripts. Dot-sourced, not run.
# Windows PowerShell 5.1 or later. Paths can be overridden with the F50_* environment variables.

$ErrorActionPreference = 'Stop'

function EnvOr($name, $default) { $v = [Environment]::GetEnvironmentVariable($name); if ($v) { $v } else { $default } }

$Release      = EnvOr 'F50_RELEASE'      (Join-Path $env:USERPROFILE 'Downloads\f50-toolkit-v1')
$MagiskDir    = EnvOr 'F50_MAGISK_DIR'   (Join-Path $env:USERPROFILE 'Downloads\magisk')
$MagiskVer    = EnvOr 'F50_MAGISK_VERSION' '31.1'
$BackupRoot   = EnvOr 'F50_BACKUPS'      (Join-Path $env:USERPROFILE 'f50-backups')
$Spd          = Join-Path $Release 'bin\spd_dump.exe'

# Release v1 of dikeckaan/zte-f50-toolkit
$ZipName       = 'f50-downgrade-unlock-modempatch.zip'
$ZipUrl        = "https://github.com/dikeckaan/zte-f50-toolkit/releases/download/releasev1/$ZipName"
$ZipSha        = '33cfc91eb96f67f49d5b722aaf06c7ccb5ead534f38f896191a72e22c18c1af7'
$TosPatchedSha = '8a39785769e65888ecd854f6691305860fceee39a21bc4ecc337fe7cc2929e96'   # bin\f50b09_t.bin
$TosPatchedLen = 5178856
$MagiskBootSha = '55a70e8950a4ace444ccf403f80f19d6fba638d24ed954ecc6da0faa80cf7ebc'   # bin\magiskf50b09.img

function Say($m)  { Write-Host "==> $m" -ForegroundColor Cyan }
function Warn($m) { Write-Host "warning: $m" -ForegroundColor Yellow }
function Die($m)  { Write-Host "error: $m" -ForegroundColor Red; exit 1 }

function Confirm-Word($word, $prompt) {
  $r = Read-Host "$prompt Type $word to continue"
  if ($r -cne $word) { Die 'cancelled' }
}

function Get-Sha256($path) { (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLower() }

function Test-Sha($path, $expected) {
  if (-not (Test-Path -LiteralPath $path)) { Die "missing $path (run 00-setup.ps1)" }
  if ((Get-Sha256 $path) -ne $expected) { Die "checksum mismatch: $path" }
}

# Run spd_dump in download mode. The F50 has no battery: unplugging powers it off.
# The working directory defaults to bin\ (FDLs and the exec helper live there); the backup runs in its
# output folder so spd_dump's partition_*.xml and pgpt.bin land there, as backup_direct.bat does.
function Invoke-Spd([string[]]$SpdArgs, [string]$Cwd = (Join-Path $Release 'bin')) {
  if (-not (Test-Path -LiteralPath $Spd)) { Die "spd_dump.exe not found (run 00-setup.ps1)" }
  Say "Unplug the F50. When spd_dump prints 'Waiting for ... connection', plug it in."
  Say "'Error writing to serial port' on a cold start is normal: run again and replug."
  Push-Location $Cwd
  try {
    & $Spd --wait 300 --kickto 2 exec @SpdArgs
    if ($LASTEXITCODE -ne 0) { Die "spd_dump failed (exit $LASTEXITCODE)" }
  } finally { Pop-Location }
}

function Test-Adb {
  if (-not (Get-Command adb -ErrorAction SilentlyContinue)) { Die 'adb not found (run 00-setup.ps1, then open a new terminal)' }
  & adb get-state 2>$null | Out-Null; $LASTEXITCODE -eq 0
}
function Get-Prop($name) { (& adb shell getprop $name 2>$null | Out-String).Trim() }

function Wait-Boot($seconds = 300) {
  $t = 0
  while ($t -lt $seconds) {
    if ((Get-Prop 'sys.boot_completed') -eq '1') { return $true }
    Start-Sleep 5; $t += 5
  }
  $false
}

function Get-LatestBackup {
  if (-not (Test-Path $BackupRoot)) { return $null }
  Get-ChildItem -Directory $BackupRoot -Filter 'win_*' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
}

function Write-Sums($dir) {
  Get-ChildItem -File $dir | Where-Object { $_.Name -ne 'SHA256SUMS' } | ForEach-Object {
    "$(Get-Sha256 $_.FullName)  $($_.Name)"
  } | Set-Content -Encoding ascii (Join-Path $dir 'SHA256SUMS')
}

function Get-SumFromFile($dir, $file) {
  $line = Get-Content (Join-Path $dir 'SHA256SUMS') | Where-Object { $_ -match "  $([regex]::Escape($file))$" } | Select-Object -First 1
  if ($line) { ($line -split '\s+')[0] } else { $null }
}

# The F50 web UI answers this without a login (stock Android firmware).
function Get-WebFirmware {
  try {
    (Invoke-WebRequest -UseBasicParsing -TimeoutSec 5 -Headers @{ Referer = 'http://192.168.0.1/index.html' } `
      'http://192.168.0.1/goform/goform_get_cmd_process?isTest=false&cmd=wa_inner_version,usb_port_switch&multi_data=1').Content
  } catch { $null }
}
