# Shared helpers for the Windows Phase 2 scripts. Dot-sourced, not run.
# They talk to OpenWrt on the F50 through adb (mu300-linux gives the installing PC's adb key a root shell).

$ErrorActionPreference = 'Stop'
function Say($m)  { Write-Host "==> $m" -ForegroundColor Cyan }
function Warn($m) { Write-Host "warning: $m" -ForegroundColor Yellow }
function Die($m)  { Write-Host "error: $m" -ForegroundColor Red; exit 1 }

$OwrtRelease = if ($env:F50_OWRT_RELEASE) { $env:F50_OWRT_RELEASE } else { '25.12.6' }
$OwrtArch    = if ($env:F50_OWRT_ARCH) { $env:F50_OWRT_ARCH } else { 'aarch64_generic' }

# Run a shell command on the device as root over adb; throws when the remote command fails (or adb does).
function Invoke-Dev([string]$cmd) {
  $out = & adb shell "( $cmd ); echo __rc=`$?" 2>&1 | ForEach-Object { "$_".TrimEnd("`r") }
  $rc = $null
  foreach ($l in $out) { if ($l -match '^__rc=(\d+)$') { $rc = [int]$Matches[1] } else { $l } }
  if ($rc -ne 0) { throw "device command failed (rc=$rc): $cmd" }
}

function Get-Dev([string]$cmd) { (& adb shell $cmd 2>$null | Out-String).Trim() }

function Assert-OpenWrt {
  if (-not (Get-Command adb -ErrorAction SilentlyContinue)) { Die 'adb not found (winget install Google.PlatformTools)' }
  & adb get-state 2>$null | Out-Null
  if ($LASTEXITCODE -ne 0) { Die 'no adb device (after switching from Android, try: adb kill-server)' }
  if ((Get-Dev 'cat /etc/openwrt_release 2>/dev/null') -notmatch 'OpenWrt') { Die 'the adb device is not running OpenWrt' }
  if ((Get-Dev 'id -u') -ne '0') { Die 'adb shell is not root on the device' }
}

# Write text to a device file through adb push (LF line endings, no BOM).
function Push-Text([string]$text, [string]$remote) {
  $tmp = [IO.Path]::GetTempFileName()
  try {
    [IO.File]::WriteAllText($tmp, ($text -replace "`r`n", "`n"), (New-Object Text.UTF8Encoding $false))
    & adb push $tmp $remote | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "adb push failed" }
  } finally { Remove-Item -Force $tmp }
}
